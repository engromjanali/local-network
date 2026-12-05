import 'dart:async';

import 'discovered_peer.dart';

/// Merges sightings from all discovery sources by device ID and drops peers
/// nobody has seen for [staleAfter].
class PeerRegistry {
  PeerRegistry({
    required this.ownDeviceId,
    this.staleAfter = const Duration(seconds: 30),
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final String ownDeviceId;
  final Duration staleAfter;
  final DateTime Function() _now;
  final _peers = <String, DiscoveredPeer>{};
  final _pinned = <String>{};
  final _changes = StreamController<List<DiscoveredPeer>>.broadcast();

  Stream<List<DiscoveredPeer>> get changes => _changes.stream;

  /// Sharing devices first, then by name.
  List<DiscoveredPeer> get peers => _peers.values.toList()
    ..sort((a, b) {
      if (a.sharing != b.sharing) return a.sharing ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  DiscoveredPeer? operator [](String deviceId) => _peers[deviceId];

  void add(DiscoveredPeer sighting) {
    if (sighting.deviceId == ownDeviceId) return;
    final existing = _peers[sighting.deviceId];
    _peers[sighting.deviceId] = existing == null
        ? sighting
        : existing.merge(sighting);
    _emit();
  }

  /// mDNS said the service went away.
  void lost(String deviceId, DiscoverySource source) {
    final p = _peers[deviceId];
    if (p == null) return;
    final remaining = {...p.lastSeen}..remove(source);
    if (remaining.isEmpty && !_pinned.contains(deviceId)) {
      _peers.remove(deviceId);
    } else if (remaining.isNotEmpty) {
      _peers[deviceId] = DiscoveredPeer(
        deviceId: p.deviceId,
        name: p.name,
        os: p.os,
        addresses: p.addresses,
        port: p.port,
        fingerprintPrefix: p.fingerprintPrefix,
        fingerprint: p.fingerprint,
        sharing: p.sharing,
        needsPin: p.needsPin,
        lastSeen: remaining,
      );
    }
    _emit();
  }

  /// Keep a peer while it has an active connection, even if not seen.
  void pin(String deviceId) => _pinned.add(deviceId);

  void unpin(String deviceId) => _pinned.remove(deviceId);

  /// Removes stale peers; call periodically.
  void prune() {
    final cutoff = _now().subtract(staleAfter);
    final before = _peers.length;
    _peers.removeWhere(
      (id, p) => !_pinned.contains(id) && p.lastSeenAny.isBefore(cutoff),
    );
    if (_peers.length != before) _emit();
  }

  void clear() {
    _peers.removeWhere((id, _) => !_pinned.contains(id));
    _emit();
  }

  Future<void> dispose() => _changes.close();

  void _emit() {
    if (!_changes.isClosed) _changes.add(peers);
  }
}
