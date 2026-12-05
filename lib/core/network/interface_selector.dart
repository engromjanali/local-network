import 'dart:io';

/// Kind of local network an address belongs to, best first.
enum LanKind { wifi, hotspot, ethernet, other }

class LanAddress {
  const LanAddress(this.interfaceName, this.address, this.kind);

  final String interfaceName;
  final String address;
  final LanKind kind;

  @override
  String toString() => '$address ($interfaceName, ${kind.name})';
}

/// Picks the addresses other devices on the LAN can reach
/// (docs/PLAN.md §9.1). Never hard-code an IP.
abstract final class InterfaceSelector {
  static final _excluded = RegExp(
    r'^(lo|tun|tap|ppp|utun|ipsec|rmnet|ccmni|pdp|clat|v4-rmnet|dummy|llw|awdl|anpi|gif|stf|docker|veth|br-)',
    caseSensitive: false,
  );
  static final _hotspot = RegExp(
    r'^(ap\d|swlan|softap|bridge\d)',
    caseSensitive: false,
  );
  static final _wifi = RegExp(r'^(wlan|wlp|wifi|en0$)', caseSensitive: false);
  static final _ethernet = RegExp(r'^(eth|enp|eno|en\d)', caseSensitive: false);

  /// Reads the OS interfaces and returns eligible addresses, best first.
  static Future<List<LanAddress>> current() async {
    final interfaces = await NetworkInterface.list(
      includeLinkLocal: false,
      type: InternetAddressType.IPv4,
    );
    return select([
      for (final i in interfaces)
        for (final a in i.addresses) (i.name, a.address),
    ]);
  }

  /// Pure selection logic, unit-tested with fixtures from real devices.
  static List<LanAddress> select(List<(String, String)> candidates) {
    final result = <LanAddress>[];
    for (final (name, address) in candidates) {
      if (_excluded.hasMatch(name) || !isPrivateIPv4(address)) continue;
      result.add(LanAddress(name, address, _kindOf(name)));
    }
    result.sort((a, b) => a.kind.index.compareTo(b.kind.index));
    return result;
  }

  static LanKind _kindOf(String name) {
    if (_hotspot.hasMatch(name)) return LanKind.hotspot;
    if (_wifi.hasMatch(name)) return LanKind.wifi;
    if (_ethernet.hasMatch(name)) return LanKind.ethernet;
    return LanKind.other;
  }

  /// RFC 1918 ranges: 10/8, 172.16/12, 192.168/16.
  static bool isPrivateIPv4(String address) {
    final parts = address.split('.');
    if (parts.length != 4) return false;
    final o = parts.map(int.tryParse).toList();
    if (o.any((x) => x == null || x < 0 || x > 255)) return false;
    final a = o[0]!, b = o[1]!;
    return a == 10 ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168);
  }
}
