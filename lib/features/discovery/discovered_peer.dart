/// Where a device was seen.
enum DiscoverySource { mdns, udp, qr, manual }

/// A nearby device, merged from every source that saw it (docs/PLAN.md §10.5).
class DiscoveredPeer {
  const DiscoveredPeer({
    required this.deviceId,
    required this.name,
    required this.os,
    required this.addresses,
    required this.port,
    required this.lastSeen,
    this.fingerprintPrefix,
    this.fingerprint,
    this.sharing = true,
    this.needsPin = true,
  });

  final String deviceId;
  final String name;
  final String os;

  /// Every address it was seen on, most recent first.
  final List<String> addresses;
  final int port;

  /// From mDNS / UDP: lets us pin before connecting.
  final String? fingerprintPrefix;

  /// From a QR code: the full fingerprint.
  final String? fingerprint;
  final bool sharing;
  final bool needsPin;

  /// Last time each source saw it.
  final Map<DiscoverySource, DateTime> lastSeen;

  DateTime get lastSeenAny =>
      lastSeen.values.reduce((a, b) => a.isAfter(b) ? a : b);

  DiscoveredPeer merge(DiscoveredPeer newer) => DiscoveredPeer(
    deviceId: deviceId,
    name: newer.name,
    os: newer.os,
    addresses: [
      ...newer.addresses,
      for (final a in addresses)
        if (!newer.addresses.contains(a)) a,
    ],
    port: newer.port,
    fingerprintPrefix: newer.fingerprintPrefix ?? fingerprintPrefix,
    fingerprint: newer.fingerprint ?? fingerprint,
    sharing: newer.sharing,
    needsPin: newer.needsPin,
    lastSeen: {...lastSeen, ...newer.lastSeen},
  );
}
