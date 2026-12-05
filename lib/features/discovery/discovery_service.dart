import 'dart:async';
import 'dart:io';

import '../../core/network/network_monitor.dart';
import 'advert.dart';
import 'discovered_peer.dart';
import 'mdns.dart';
import 'peer_registry.dart';
import 'reachability.dart';
import 'udp_discovery.dart';

/// Ties discovery together (docs/PLAN.md §10): mDNS + UDP browsing into one
/// [PeerRegistry], advertising while sharing, and restarting both when the
/// network changes. Failures of one mechanism never stop the others.
class DiscoveryService {
  DiscoveryService({
    required this.ownDeviceId,
    required this.monitor,
    required this.browser,
    required this.advertiser,
    this.udp,
    PeerRegistry? registry,
    this.burstPeriod = const Duration(seconds: 10),
    this.burstWindow = const Duration(minutes: 1),
  }) : registry = registry ?? PeerRegistry(ownDeviceId: ownDeviceId);

  final String ownDeviceId;
  final NetworkMonitor monitor;
  final MdnsBrowser browser;
  final MdnsAdvertiser advertiser;

  /// Null on iOS (no broadcast without Apple's multicast entitlement).
  final UdpDiscovery? udp;
  final PeerRegistry registry;
  final Duration burstPeriod;
  final Duration burstWindow;

  bool _browsing = false;
  AdvertInfo? _advert;
  bool mdnsAvailable = true;
  DateTime? _browseStarted;
  Timer? _burstTimer;
  Timer? _pruneTimer;
  final _subs = <StreamSubscription<Object?>>[];
  bool _wired = false;

  bool get isBrowsing => _browsing;
  bool get isAdvertising => _advert != null;

  void _wire() {
    if (_wired) return;
    _wired = true;
    _subs
      ..add(browser.sightings.listen(registry.add))
      ..add(
        browser.losses.listen((id) => registry.lost(id, DiscoverySource.mdns)),
      )
      ..add(monitor.changes.listen(_onNetworkChange));
    final udp = this.udp;
    if (udp != null) _subs.add(udp.sightings.listen(registry.add));
  }

  Future<void> startBrowsing() async {
    _wire();
    if (_browsing) return;
    _browsing = true;
    _browseStarted = DateTime.now();
    await _startMdns();
    await _ensureUdp();
    await burst();
    _burstTimer = Timer.periodic(burstPeriod, (_) {
      final started = _browseStarted;
      if (started != null && DateTime.now().difference(started) < burstWindow) {
        burst();
      }
    });
    _pruneTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => registry.prune(),
    );
  }

  Future<void> stopBrowsing() async {
    if (!_browsing) return;
    _browsing = false;
    _burstTimer?.cancel();
    _pruneTimer?.cancel();
    await _safe(browser.stop);
    if (_advert == null) udp?.stop();
  }

  /// Sends a UDP discover burst to each local network's broadcast address
  /// (also used by pull-to-refresh).
  Future<void> burst() async {
    final udp = this.udp;
    if (udp == null || !udp.isRunning) return;
    final targets = {
      for (final a in monitor.current.addresses)
        Reachability.broadcastFor(a.address),
      '255.255.255.255',
    }.map(InternetAddress.new).toList();
    await _safe(() => udp.discover(targets));
  }

  Future<void> advertise(AdvertInfo info) async {
    _wire();
    _advert = info;
    await _ensureUdp();
    udp?.advert = info;
    await _safe(
      () => advertiser.advertise(info),
      onFail: () => mdnsAvailable = false,
    );
  }

  Future<void> withdraw() async {
    _advert = null;
    udp?.advert = null;
    await _safe(advertiser.withdraw);
    if (!_browsing) udp?.stop();
  }

  Future<void> _onNetworkChange(NetworkSnapshot snapshot) async {
    if (_browsing) {
      registry.clear();
      await _safe(browser.stop);
      if (snapshot.hasLan) {
        await _startMdns();
        _browseStarted = DateTime.now();
        await burst();
      }
    }
    final advert = _advert;
    if (advert != null && snapshot.hasLan) {
      await _safe(() => advertiser.advertise(advert));
    }
  }

  Future<void> _startMdns() =>
      _safe(browser.start, onFail: () => mdnsAvailable = false);

  Future<void> _ensureUdp() async {
    final udp = this.udp;
    if (udp == null || udp.isRunning) return;
    await _safe(udp.start);
  }

  static Future<void> _safe(
    Future<void> Function() action, {
    void Function()? onFail,
  }) async {
    try {
      await action();
    } on Object {
      onFail?.call();
    }
  }

  Future<void> dispose() async {
    await stopBrowsing();
    await withdraw();
    for (final s in _subs) {
      await s.cancel();
    }
    await udp?.dispose();
    await registry.dispose();
  }
}
