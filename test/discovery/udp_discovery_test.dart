import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/features/discovery/advert.dart';
import 'package:lan_share/features/discovery/discovered_peer.dart';
import 'package:lan_share/features/discovery/udp_discovery.dart';

/// Two UdpDiscovery instances talking over 127.0.0.1.
void main() {
  final loopback = InternetAddress.loopbackIPv4;
  late UdpDiscovery host;
  late UdpDiscovery receiver;

  const advert = AdvertInfo(
    deviceId: 'host-1',
    name: 'Host phone',
    os: 'android',
    port: 47213,
    fingerprintPrefix: 'abcdefghijklmnopqrstuv',
  );

  setUp(() async {
    host = UdpDiscovery(
      ownDeviceId: 'host-1',
      bindPort: 0,
      bindAddress: loopback,
    );
    await host.start();
    receiver = UdpDiscovery(
      ownDeviceId: 'recv-1',
      port: host.boundPort!,
      bindPort: 0,
      bindAddress: loopback,
    );
    await receiver.start();
  });

  tearDown(() async {
    await host.dispose();
    await receiver.dispose();
  });

  Future<List<DiscoveredPeer>> collect(Future<void> Function() action) async {
    final seen = <DiscoveredPeer>[];
    final sub = receiver.sightings.listen(seen.add);
    await action();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await sub.cancel();
    return seen;
  }

  test('discover gets an announce back, once per burst', () async {
    host.advert = advert;
    final seen = await collect(
      () =>
          receiver.discover([loopback], gap: const Duration(milliseconds: 20)),
    );
    expect(seen, hasLength(1));
    final p = seen.single;
    expect(p.deviceId, 'host-1');
    expect(p.name, 'Host phone');
    expect(p.addresses, ['127.0.0.1']);
    expect(p.port, 47213);
    expect(p.fingerprintPrefix, advert.fingerprintPrefix);
    expect(p.lastSeen.keys, [DiscoverySource.udp]);
  });

  test('a host that is not sharing stays quiet', () async {
    final seen = await collect(() => receiver.discover([loopback], repeats: 1));
    expect(seen, isEmpty);
  });

  test('ignores announces it did not ask for and garbage', () async {
    final raw = await RawDatagramSocket.bind(loopback, 0);
    final port = receiver.boundPort!;
    final seen = await collect(() async {
      raw
        ..send(
          utf8.encode(
            jsonEncode({
              't': 'announce',
              'v': 1,
              'id': 'spoof',
              'port': 1,
              'fp': 'x',
              'nonce': 'not-ours',
            }),
          ),
          loopback,
          port,
        )
        ..send(utf8.encode('not json'), loopback, port)
        ..send(List<int>.filled(2000, 65), loopback, port);
    });
    raw.close();
    expect(seen, isEmpty);
  });

  test('rate limits replies to one sender', () async {
    host.advert = advert;
    final raw = await RawDatagramSocket.bind(loopback, 0);
    var replies = 0;
    raw.listen((e) {
      if (e == RawSocketEvent.read && raw.receive() != null) replies++;
    });
    for (var i = 0; i < 20; i++) {
      raw.send(
        utf8.encode(
          jsonEncode({'t': 'discover', 'v': 1, 'id': 'flood', 'nonce': 'n$i'}),
        ),
        loopback,
        host.boundPort!,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
    raw.close();
    expect(replies, 5);
  });
}
