import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/core/errors/app_exception.dart';
import 'package:lan_share/core/network/connect_outcome.dart';
import 'package:lan_share/core/security/device_identity.dart';
import 'package:lan_share/features/connection/peer_connector.dart';
import 'package:lan_share/features/discovery/advert.dart';
import 'package:lan_share/features/hosting/local_server.dart';
import 'package:lan_share/features/hosting/shared_file_registry.dart';

void main() {
  late DeviceIdentity identity;
  late LocalServer server;
  late int port;
  late int closedPort;
  const connector = PeerConnector(
    localDeviceId: 'client-1',
    timeout: Duration(seconds: 2),
  );

  setUpAll(() async {
    identity = DeviceIdentity.generate();
    final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    closedPort = s.port;
    await s.close();
  });

  setUp(() async {
    server = LocalServer(
      identity: identity,
      registry: SharedFileRegistry(),
      deviceName: 'Host',
      os: 'test',
    );
    port = await server.start(port: 0, address: InternetAddress.loopbackIPv4);
  });

  tearDown(() => server.stop());

  test('picks the address that answers', () async {
    // 127.0.0.2 is loopback too, but nothing listens there.
    final conn = await connector.connect(
      hosts: ['127.0.0.2', '127.0.0.1'],
      port: port,
      fingerprintPrefix: AdvertInfo.prefixOf(identity.fingerprint),
      expectedDeviceId: identity.deviceId,
    );
    expect(conn.host, '127.0.0.1');
    expect(conn.info.deviceId, identity.deviceId);
    expect(conn.client.fingerprint, identity.fingerprint);
    conn.client.close();
  });

  test('wrong fingerprint prefix is a security error', () async {
    await expectLater(
      connector.connect(
        hosts: ['127.0.0.1'],
        port: port,
        fingerprintPrefix: 'A' * AdvertInfo.prefixLength,
      ),
      throwsA(
        isA<AppException>().having(
          (e) => e.code,
          'code',
          AppException.fingerprintMismatch,
        ),
      ),
    );
  });

  test('another device on the same address is rejected', () async {
    await expectLater(
      connector.connect(
        hosts: ['127.0.0.1'],
        port: port,
        fingerprint: identity.fingerprint,
        expectedDeviceId: 'someone-else',
      ),
      throwsA(isA<AppException>()),
    );
  });

  test('nothing listening reports refused', () async {
    await expectLater(
      connector.connect(hosts: ['127.0.0.1'], port: closedPort),
      throwsA(
        isA<AppException>()
            .having((e) => e.code, 'code', AppException.peerUnreachable)
            .having((e) => e.outcome, 'outcome', ConnectOutcome.refused),
      ),
    );
  });

  test('no addresses', () async {
    await expectLater(
      connector.connect(hosts: const [], port: port),
      throwsA(isA<AppException>()),
    );
  });
}
