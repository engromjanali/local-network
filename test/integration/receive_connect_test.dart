import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/core/security/device_identity.dart';
import 'package:lan_share/features/discovery/advert.dart';
import 'package:lan_share/features/discovery/discovered_peer.dart';
import 'package:lan_share/features/discovery/qr_payload.dart';
import 'package:lan_share/features/discovery/reachability.dart';
import 'package:lan_share/features/hosting/local_server.dart';
import 'package:lan_share/features/hosting/shared_file_registry.dart';
import 'package:lan_share/features/connection/receive_cubit.dart';
import 'package:path/path.dart' as p;

import '../support/test_services.dart';

/// ReceiveCubit against a real host over 127.0.0.1.
void main() {
  late DeviceIdentity hostIdentity;
  late LocalServer server;
  late int port;
  late TestServices t;
  late ReceiveCubit cubit;

  setUpAll(() => hostIdentity = DeviceIdentity.generate());

  setUp(() async {
    t = TestServices.create();
    await t.services.network.check();
    final file = File(p.join(t.tmp.path, 'src', 'notes.txt'));
    await file.create(recursive: true);
    await file.writeAsString('hello');
    final registry = SharedFileRegistry();
    await registry.add(file);
    server = LocalServer(
      identity: hostIdentity,
      registry: registry,
      deviceName: 'Host',
      os: 'test',
    );
    port = await server.start(port: 0, address: InternetAddress.loopbackIPv4);
    cubit = ReceiveCubit(t.services);
  });

  tearDown(() async {
    await cubit.close();
    await server.stop();
  });

  test('QR code connects and unlocks without a PIN', () async {
    final qr = QrPayload(
      hosts: const ['127.0.0.1'],
      port: port,
      fingerprint: hostIdentity.fingerprint,
      token: server.sessions.qrToken!,
      name: 'Host',
    );
    await cubit.connectQr(qr.encode());
    expect(cubit.state.error, isNull);
    expect(cubit.state.needsPin, isFalse);
    expect(cubit.state.files.single.name, 'notes.txt');
    expect(server.sessions.sessions, hasLength(1));
  });

  test('QR code with a wrong token asks for the PIN instead', () async {
    final qr = QrPayload(
      hosts: const ['127.0.0.1'],
      port: port,
      fingerprint: hostIdentity.fingerprint,
      token: 'x' * 32,
      name: 'Host',
    );
    await cubit.connectQr(qr.encode());
    expect(cubit.state.peer, isNotNull);
    expect(cubit.state.needsPin, isTrue);
    expect(cubit.state.error, isNotNull);
  });

  test('nearby peer connects pinned, then PIN unlocks', () async {
    await cubit.connectPeer(
      DiscoveredPeer(
        deviceId: hostIdentity.deviceId,
        name: 'Host',
        os: 'test',
        addresses: const ['127.0.0.1'],
        port: port,
        fingerprintPrefix: AdvertInfo.prefixOf(hostIdentity.fingerprint),
        lastSeen: {DiscoverySource.mdns: DateTime.now()},
      ),
    );
    expect(cubit.state.needsPin, isTrue);
    await cubit.submitPin(server.sessions.pin!);
    expect(cubit.state.files, hasLength(1));
    await cubit.disconnect();
    expect(cubit.state.peer, isNull);
  });

  test(
    'a sender that is not listening gets advice, not an error code',
    () async {
      final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final closed = s.port;
      await s.close();
      await cubit.connect('127.0.0.1:$closed');
      expect(
        cubit.state.error,
        Reachability.message(NetworkVerdict.notListening),
      );
    },
  );
}
