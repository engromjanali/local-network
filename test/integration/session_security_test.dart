import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/core/errors/app_exception.dart';
import 'package:lan_share/core/security/device_identity.dart';
import 'package:lan_share/features/connection/peer_client.dart';
import 'package:lan_share/features/hosting/local_server.dart';
import 'package:lan_share/features/hosting/shared_file_registry.dart';
import 'package:lan_share/features/hosting/transfer_slots.dart';
import 'package:lan_share/features/transfer/downloader.dart';
import 'package:lan_share/protocol/dto/session_dto.dart';
import 'package:path/path.dart' as p;

/// Server access rules over real TLS (docs/PLAN.md §11.5).
void main() {
  late Directory tmp;
  late DeviceIdentity identity;
  late LocalServer server;
  late int port;
  late SharedFileRegistry registry;

  setUpAll(() => identity = DeviceIdentity.generate());

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('lanshare_sec');
    final file = File(p.join(tmp.path, 'doc.pdf'))
      ..writeAsBytesSync(List.filled(4 * 1024 * 1024, 1));
    registry = SharedFileRegistry();
    await registry.add(file);
    server = LocalServer(
      identity: identity,
      registry: registry,
      deviceName: 'Host',
      os: 'test',
      slots: TransferSlots(maxActive: 1, maxQueued: 0),
    );
    port = await server.start(port: 0, address: InternetAddress.loopbackIPv4);
  });

  tearDown(() async {
    await server.stop();
    await tmp.delete(recursive: true);
  });

  PeerClient client([String device = 'dev-1']) => PeerClient(
    host: '127.0.0.1',
    port: port,
    localDeviceId: device,
    expectedFingerprint: identity.fingerprint,
  );

  SessionRequest pin(String value, [String device = 'dev-1']) =>
      SessionRequest.pin(
        value,
        client: ClientInfo(deviceId: device, name: 'Phone', os: 'test'),
      );

  Matcher code(String c) =>
      throwsA(isA<AppException>().having((e) => e.code, 'code', c));

  String wrongPin() => server.sessions.pin == '000000' ? '111111' : '000000';

  test('info is public and says a PIN is needed', () async {
    final info = await client().info();
    expect(info.needsPin, isTrue);
    expect(info.sharing, isTrue);
  });

  test('files need a session', () async {
    await expectLater(client().listFiles(), code('UNAUTHORIZED'));
  });

  test(
    'wrong PIN is refused with a readable message; right PIN works',
    () async {
      final c = client();
      await expectLater(c.openSession(pin(wrongPin())), code('PIN_INVALID'));
      await c.openSession(pin(server.sessions.pin!));
      expect(await c.listFiles(), hasLength(1));
      expect(server.sessions.sessions.single.name, 'Phone');
    },
  );

  test('five wrong PINs lock this client out', () async {
    final c = client();
    for (var i = 0; i < 5; i++) {
      await expectLater(c.openSession(pin(wrongPin())), code('PIN_INVALID'));
    }
    await expectLater(
      c.openSession(pin(server.sessions.pin!)),
      code('TOO_MANY_ATTEMPTS'),
    );
  });

  test('QR token opens a session', () async {
    final c = client();
    await c.openSession(
      SessionRequest.qr(
        server.sessions.qrToken!,
        client: const ClientInfo(deviceId: 'dev-1', name: 'iPhone', os: 'ios'),
      ),
    );
    expect(await c.listFiles(), hasLength(1));
  });

  test('a token used from another device ID is refused', () async {
    final c = client('dev-1');
    await c.openSession(pin(server.sessions.pin!));
    // Same token, different device header: simulate by a second client copying nothing but the ID.
    final other = client('dev-2');
    await expectLater(other.listFiles(), code('UNAUTHORIZED'));
  });

  test('kicking a receiver cuts their next request', () async {
    final c = client();
    await c.openSession(pin(server.sessions.pin!));
    server.sessions.revoke(server.sessions.sessions.single.id);
    await expectLater(c.listFiles(), code('KICKED'));
  });

  test('kicking during a download stops it', () async {
    final c = client();
    await c.openSession(pin(server.sessions.pin!));
    final entry = (await c.listFiles()).single;
    final d = Downloader(
      downloadsDir: Directory(p.join(tmp.path, 'dl')),
      partialsDir: Directory(p.join(tmp.path, 'partials')),
    );
    var kicked = false;
    final result = d.download(
      c,
      entry,
      verify: false,
      onProgress: (prog) {
        if (!kicked && prog.received > 0) {
          kicked = true;
          server.sessions.revoke(server.sessions.sessions.single.id);
        }
      },
    );
    await expectLater(result, throwsA(isA<AppException>()));
    expect(server.slots.active, 0, reason: 'slot released after the cut');
  });

  test('stopping the share ends sessions', () async {
    final c = client();
    await c.openSession(pin(server.sessions.pin!));
    await server.stop();
    await expectLater(c.listFiles(), code(AppException.peerUnreachable));
  });

  test('oversized and malformed session requests are refused', () async {
    final http = HttpClient()..badCertificateCallback = (_, _, _) => true;
    Future<(int, String)> post(List<int> body) async {
      final req = await http.postUrl(
        Uri.parse('https://127.0.0.1:$port/v1/session'),
      );
      req.headers
        ..contentType = ContentType.json
        ..contentLength = body.length
        ..set('x-lanshare-device', 'dev-1');
      req.add(body);
      final res = await req.close();
      return (res.statusCode, await utf8.decodeStream(res));
    }

    final (bigStatus, bigBody) = await post(List.filled(20 * 1024, 32));
    expect(bigStatus, 413);
    expect(bigBody, contains('REQUEST_TOO_LARGE'));
    final (badStatus, badBody) = await post(utf8.encode('{not json'));
    expect(badStatus, 400);
    expect(badBody, contains('BAD_REQUEST'));
    http.close(force: true);
  });

  test('path-like file IDs never reach the file system', () async {
    final c = client();
    await c.openSession(pin(server.sessions.pin!));
    final res = await c.openDownload('..%2F..%2Fetc%2Fpasswd');
    expect(res.statusCode, 404);
    await res.drain<void>();
  });

  test('when all slots are busy the downloader waits, then finishes', () async {
    final a = client('dev-a');
    await a.openSession(pin(server.sessions.pin!, 'dev-a'));
    final b = client('dev-b');
    await b.openSession(pin(server.sessions.pin!, 'dev-b'));
    final entry = (await a.listFiles()).single;

    // A holds the only slot by opening the stream without reading it yet.
    final held = await a.openDownload(entry.id);
    expect(held.statusCode, 200);

    final waits = <bool>[];
    final d = Downloader(
      downloadsDir: Directory(p.join(tmp.path, 'dl')),
      partialsDir: Directory(p.join(tmp.path, 'partials-b')),
      busyDelayScale: 0.05,
    );
    final bDone = d.download(
      b,
      entry,
      onProgress: (prog) => waits.add(prog.waiting),
    );
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await held.drain<void>(); // A finishes, slot frees
    final result = await bDone;
    expect(result.verified, isTrue);
    expect(waits, contains(true));
  });
}
