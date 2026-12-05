import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/core/network/interface_selector.dart';
import 'package:lan_share/core/network/network_monitor.dart';
import 'package:lan_share/features/discovery/advert.dart';
import 'package:lan_share/features/discovery/discovered_peer.dart';
import 'package:lan_share/features/discovery/discovery_service.dart';

import '../support/fake_discovery.dart';

DiscoveredPeer sighting(String id) => DiscoveredPeer(
  deviceId: id,
  name: id,
  os: 'android',
  addresses: const ['192.168.1.9'],
  port: 47213,
  lastSeen: {DiscoverySource.mdns: DateTime.now()},
);

void main() {
  late List<LanAddress> addresses;
  late NetworkMonitor monitor;
  late FakeBrowser browser;
  late FakeAdvertiser advertiser;
  late DiscoveryService service;

  const advert = AdvertInfo(
    deviceId: 'me',
    name: 'Me',
    os: 'test',
    port: 47213,
    fingerprintPrefix: 'abcdefghijklmnopqrstuv',
  );

  setUp(() async {
    addresses = [const LanAddress('wlan0', '192.168.1.5', LanKind.wifi)];
    monitor = NetworkMonitor(
      readAddresses: () async => addresses,
      interval: const Duration(hours: 1),
    );
    await monitor.start();
    browser = FakeBrowser();
    advertiser = FakeAdvertiser();
    service = DiscoveryService(
      ownDeviceId: 'me',
      monitor: monitor,
      browser: browser,
      advertiser: advertiser,
    );
  });

  tearDown(() async {
    await service.dispose();
    await monitor.dispose();
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('mDNS sightings and losses reach the registry', () async {
    await service.startBrowsing();
    browser.sightingsCtl
      ..add(sighting('a'))
      ..add(sighting('me'));
    await settle();
    expect(service.registry.peers.map((p) => p.deviceId), ['a']);
    browser.lossesCtl.add('a');
    await settle();
    expect(service.registry.peers, isEmpty);
  });

  test(
    'network change clears peers, restarts mDNS and re-advertises',
    () async {
      await service.startBrowsing();
      await service.advertise(advert);
      browser.sightingsCtl.add(sighting('a'));
      await settle();
      expect(service.registry.peers, hasLength(1));

      addresses = [const LanAddress('ap0', '192.168.43.1', LanKind.hotspot)];
      await monitor.check();
      await settle();
      await settle();

      expect(service.registry.peers, isEmpty);
      expect(browser.starts, 2);
      expect(browser.stops, 1);
      expect(advertiser.adverts, hasLength(2));
    },
  );

  test('losing the network does not restart mDNS', () async {
    await service.startBrowsing();
    addresses = [];
    await monitor.check();
    await settle();
    expect(browser.starts, 1);
  });

  test('mDNS failures are contained', () async {
    browser.fail = true;
    advertiser.fail = true;
    await service.startBrowsing();
    await service.advertise(advert);
    expect(service.mdnsAvailable, isFalse);
    expect(service.isBrowsing, isTrue);
    expect(service.isAdvertising, isTrue);
  });

  test('withdraw and stop', () async {
    await service.advertise(advert);
    await service.withdraw();
    expect(service.isAdvertising, isFalse);
    expect(advertiser.withdrawals, 1);
    await service.startBrowsing();
    await service.stopBrowsing();
    expect(service.isBrowsing, isFalse);
    expect(browser.stops, 1);
  });
}
