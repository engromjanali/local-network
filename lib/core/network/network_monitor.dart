import 'dart:async';

import 'interface_selector.dart';

/// The device's usable local-network addresses at a moment.
class NetworkSnapshot {
  const NetworkSnapshot(this.addresses);

  final List<LanAddress> addresses;

  bool get hasLan => addresses.isNotEmpty;

  LanAddress? get primary => addresses.isEmpty ? null : addresses.first;

  String get key =>
      addresses.map((a) => '${a.interfaceName}/${a.address}').join(',');
}

/// Watches for network changes (docs/PLAN.md §9.2): re-reads the interfaces
/// every [interval] and whenever [triggers] fires (e.g. connectivity_plus
/// events), and emits only when the usable addresses changed.
class NetworkMonitor {
  NetworkMonitor({
    Future<List<LanAddress>> Function()? readAddresses,
    this.triggers,
    this.interval = const Duration(seconds: 5),
  }) : _read = readAddresses ?? InterfaceSelector.current;

  final Future<List<LanAddress>> Function() _read;

  /// Extra "check now" signals, e.g. connectivity change events.
  final Stream<Object?>? triggers;
  final Duration interval;

  final _changes = StreamController<NetworkSnapshot>.broadcast();
  NetworkSnapshot _current = const NetworkSnapshot([]);
  Timer? _timer;
  StreamSubscription<Object?>? _triggerSub;
  bool _checking = false;

  NetworkSnapshot get current => _current;

  Stream<NetworkSnapshot> get changes => _changes.stream;

  Future<void> start() async {
    if (_timer != null) return;
    await check();
    _timer = Timer.periodic(interval, (_) => check());
    _triggerSub = triggers?.listen((_) => check());
  }

  /// Re-reads interfaces now; emits if anything changed.
  Future<void> check() async {
    if (_checking) return;
    _checking = true;
    try {
      final snapshot = NetworkSnapshot(await _read());
      if (snapshot.key != _current.key) {
        _current = snapshot;
        if (!_changes.isClosed) _changes.add(snapshot);
      }
    } finally {
      _checking = false;
    }
  }

  Future<void> dispose() async {
    _timer?.cancel();
    _timer = null;
    await _triggerSub?.cancel();
    await _changes.close();
  }
}
