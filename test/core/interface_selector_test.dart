import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/core/network/interface_selector.dart';

void main() {
  test(
    'keeps private LAN addresses and drops VPN, mobile data and loopback',
    () {
      final result = InterfaceSelector.select([
        ('lo', '127.0.0.1'),
        ('rmnet_data0', '10.120.3.4'),
        ('tun0', '10.8.0.2'),
        ('wlan0', '192.168.1.10'),
        ('ap0', '192.168.43.1'),
        ('eth0', '172.20.0.5'),
        ('wlan0', '100.70.1.1'), // carrier-grade NAT: not RFC 1918
      ]);
      expect(result.map((a) => a.address), [
        '192.168.1.10',
        '192.168.43.1',
        '172.20.0.5',
      ]);
      expect(result.map((a) => a.kind), [
        LanKind.wifi,
        LanKind.hotspot,
        LanKind.ethernet,
      ]);
    },
  );

  test('recognises iOS / macOS interface names', () {
    final result = InterfaceSelector.select([
      ('utun3', '10.0.0.7'),
      ('bridge100', '172.20.10.1'),
      ('en0', '192.168.0.20'),
    ]);
    expect(result.first.address, '192.168.0.20');
    expect(result.first.kind, LanKind.wifi);
    expect(result.last.kind, LanKind.hotspot);
  });

  test('private range boundaries', () {
    expect(InterfaceSelector.isPrivateIPv4('172.15.0.1'), isFalse);
    expect(InterfaceSelector.isPrivateIPv4('172.16.0.1'), isTrue);
    expect(InterfaceSelector.isPrivateIPv4('172.31.255.255'), isTrue);
    expect(InterfaceSelector.isPrivateIPv4('172.32.0.1'), isFalse);
    expect(InterfaceSelector.isPrivateIPv4('192.169.0.1'), isFalse);
    expect(InterfaceSelector.isPrivateIPv4('300.1.1.1'), isFalse);
  });
}
