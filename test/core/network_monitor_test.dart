import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/core/network/interface_selector.dart';
import 'package:lan_share/core/network/network_monitor.dart';

void main() {
  test('emits only when addresses change', () async {
    var addresses = [const LanAddress('wlan0', '192.168.1.5', LanKind.wifi)];
    final monitor = NetworkMonitor(
      readAddresses: () async => addresses,
      interval: const Duration(hours: 1),
    );
    final seen = <String>[];
    final sub = monitor.changes.listen((s) => seen.add(s.key));
    await monitor.start();
    await monitor.check();
    addresses = [];
    await monitor.check();
    await Future<void>.delayed(Duration.zero);
    expect(seen, ['wlan0/192.168.1.5', '']);
    expect(monitor.current.hasLan, isFalse);
    expect(monitor.current.primary, isNull);
    await sub.cancel();
    await monitor.dispose();
  });

  test('triggers cause a check', () async {
    var addresses = <LanAddress>[];
    final trigger = Stream<Object?>.periodic(const Duration(milliseconds: 10))
        .take(3);
    final monitor = NetworkMonitor(
      readAddresses: () async => addresses,
      triggers: trigger,
      interval: const Duration(hours: 1),
    );
    await monitor.start();
    addresses = [const LanAddress('eth0', '10.0.0.4', LanKind.ethernet)];
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(monitor.current.primary?.address, '10.0.0.4');
    await monitor.dispose();
  });
}
