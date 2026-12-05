import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/core/errors/app_exception.dart';
import 'package:lan_share/core/security/device_identity.dart';
import 'package:lan_share/features/connection/peer_client.dart';
import 'package:lan_share/features/hosting/local_server.dart';
import 'package:lan_share/features/hosting/shared_file_registry.dart';
import 'package:lan_share/features/transfer/downloader.dart';
import 'package:lan_share/protocol/dto/file_entry.dart';
import 'package:lan_share/protocol/dto/session_dto.dart';
import 'package:path/path.dart' as p;

/// Real TLS over 127.0.0.1: one host, one client, temp files.
void main() {
  late Directory tmp;
  late DeviceIdentity hostIdentity;
  late SharedFileRegistry registry;
  late LocalServer server;
  late int port;
  late File bigFile;
  late SharedFile shared;

  setUpAll(() => hostIdentity = DeviceIdentity.generate());

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('lanshare_test');
    bigFile = File(p.join(tmp.path, 'src', 'video.mp4'));
    await bigFile.create(recursive: true);
    final rnd = Random(42);
    await bigFile.writeAsBytes(
      List<int>.generate(3 * 1024 * 1024 + 17, (_) => rnd.nextInt(256)),
    );
    registry = SharedFileRegistry();
    shared = await registry.add(bigFile);
    server = LocalServer(
      identity: hostIdentity,
      registry: registry,
      deviceName: 'Host',
      os: 'test',
    );
    port = await server.start(port: 0, address: InternetAddress.loopbackIPv4);
  });

  tearDown(() async {
    await server.stop();
    await tmp.delete(recursive: true);
  });

  PeerClient client({String? fingerprint}) => PeerClient(
    host: '127.0.0.1',
    port: port,
    localDeviceId: 'client-1',
    expectedFingerprint: fingerprint,
  );

  /// Client with a session opened using the host's current PIN.
  Future<PeerClient> authed() async {
    final c = client(fingerprint: hostIdentity.fingerprint);
    await c.openSession(
      SessionRequest.pin(
        server.sessions.pin!,
        client: const ClientInfo(
          deviceId: 'client-1',
          name: 'Client',
          os: 'test',
        ),
      ),
    );
    return c;
  }

  Downloader downloader() => Downloader(
    downloadsDir: Directory(p.join(tmp.path, 'downloads')),
    partialsDir: Directory(p.join(tmp.path, 'partials')),
  );

  String sha(File f) => sha256.convert(f.readAsBytesSync()).toString();

  test('info works with a pinned fingerprint', () async {
    final c = client(fingerprint: hostIdentity.fingerprint);
    final info = await c.info();
    expect(info.deviceId, hostIdentity.deviceId);
    expect(info.sharing, isTrue);
    c.close();
  });

  test('trust on first use pins the first certificate seen', () async {
    final c = client();
    await c.info();
    expect(c.fingerprint, hostIdentity.fingerprint);
    c.close();
  });

  test('a different certificate is rejected', () async {
    final other = DeviceIdentity.generate();
    final c = client(fingerprint: other.fingerprint);
    await expectLater(
      c.info(),
      throwsA(
        isA<AppException>().having(
          (e) => e.code,
          'code',
          AppException.fingerprintMismatch,
        ),
      ),
    );
    c.close();
  });

  test('lists files without exposing paths', () async {
    final c = await authed();
    final files = await c.listFiles();
    expect(files.single.name, 'video.mp4');
    expect(files.single.size, await bigFile.length());
    expect(files.single.mimeType, 'video/mp4');
    final raw = jsonEncode([for (final f in files) f.toJson()]);
    expect(raw.contains(tmp.path), isFalse);
    c.close();
  });

  test('downloads and verifies a file', () async {
    final c = await authed();
    final entry = (await c.listFiles()).single;
    final progress = <double>[];
    final result = await downloader().download(
      c,
      entry,
      onProgress: (p) => progress.add(p.fraction),
    );
    expect(result.verified, isTrue);
    expect(sha(result.file), sha(bigFile));
    expect(progress.last, 1.0);
    c.close();
  });

  test('resumes from a partial file with Range', () async {
    final c = await authed();
    final entry = (await c.listFiles()).single;
    final d = downloader();
    // Simulate an interrupted transfer: first 1 MB already on disk.
    final partials = Directory(p.join(tmp.path, 'partials'))
      ..createSync(recursive: true);
    final partial = File(p.join(partials.path, '${entry.id}.partial'));
    partial.writeAsBytesSync(bigFile.readAsBytesSync().sublist(0, 1024 * 1024));
    File('${partial.path}.etag').writeAsStringSync(entry.etag);

    int? firstReported;
    final result = await d.download(
      c,
      entry,
      onProgress: (p) => firstReported ??= p.received,
    );
    expect(sha(result.file), sha(bigFile));
    expect(firstReported, greaterThanOrEqualTo(1024 * 1024));
    c.close();
  });

  test(
    'a changed file restarts from zero instead of mixing versions',
    () async {
      final c = await authed();
      final oldEntry = (await c.listFiles()).single;
      final partials = Directory(p.join(tmp.path, 'partials'))
        ..createSync(recursive: true);
      final partial = File(p.join(partials.path, '${oldEntry.id}.partial'));
      partial.writeAsBytesSync(List<int>.filled(1000, 7)); // stale bytes
      File('${partial.path}.etag').writeAsStringSync(oldEntry.etag);

      // Sender edits the file.
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await bigFile.writeAsString('new content', mode: FileMode.append);

      final newEntry = (await c.listFiles()).single;
      expect(newEntry.etag, isNot(oldEntry.etag));
      final result = await downloader().download(c, newEntry);
      expect(sha(result.file), sha(bigFile));
      c.close();
    },
  );

  test('server answers a Range request with 206 and Content-Range', () async {
    final c = await authed();
    final response = await c.openDownload(
      shared.id,
      from: 100,
      etag: shared.etag,
    );
    expect(response.statusCode, 206);
    final size = await bigFile.length();
    expect(
      response.headers.value(HttpHeaders.contentRangeHeader),
      'bytes 100-${size - 1}/$size',
    );
    final bytes = await response.fold<int>(0, (n, chunk) => n + chunk.length);
    expect(bytes, size - 100);
    c.close();
  });

  test('unknown file id is a readable 404', () async {
    final c = await authed();
    final entry = FileEntry(
      id: 'f_nope',
      name: 'x',
      size: 1,
      mimeType: 'x',
      modifiedAt: DateTime.now(),
      etag: '"x"',
    );
    await expectLater(
      downloader().download(c, entry),
      throwsA(
        isA<AppException>().having((e) => e.code, 'code', 'FILE_NOT_FOUND'),
      ),
    );
    c.close();
  });

  test('file deleted by the sender is a 410', () async {
    final c = await authed();
    final entry = (await c.listFiles()).single;
    await bigFile.delete();
    await expectLater(
      downloader().download(c, entry),
      throwsA(isA<AppException>().having((e) => e.code, 'code', 'FILE_GONE')),
    );
    c.close();
  });

  test('duplicate names get numbered and unsafe names are cleaned', () async {
    final evil = File(p.join(tmp.path, 'src', 'evil.txt'))
      ..writeAsStringSync('hi');
    await registry.add(evil, displayName: '../../evil.txt');
    final c = await authed();
    final entry = (await c.listFiles()).firstWhere(
      (f) => f.name.contains('evil'),
    );
    final d = downloader();
    final first = await d.download(c, entry);
    final second = await d.download(c, entry);
    expect(p.basename(first.file.path), 'evil.txt');
    expect(p.basename(second.file.path), 'evil (1).txt');
    expect(p.dirname(first.file.path), p.join(tmp.path, 'downloads'));
    c.close();
  });

  test('zero-byte file', () async {
    final empty = File(p.join(tmp.path, 'src', 'empty.bin'))
      ..writeAsBytesSync([]);
    await registry.add(empty);
    final c = await authed();
    final entry = (await c.listFiles()).firstWhere(
      (f) => f.name == 'empty.bin',
    );
    final result = await downloader().download(c, entry);
    expect(result.file.lengthSync(), 0);
    expect(result.verified, isTrue);
    c.close();
  });

  test('unreachable host gives a readable error', () async {
    await server.stop();
    final c = client(fingerprint: hostIdentity.fingerprint);
    await expectLater(
      c.info(),
      throwsA(
        isA<AppException>().having(
          (e) => e.code,
          'code',
          AppException.peerUnreachable,
        ),
      ),
    );
    c.close();
  });
}
