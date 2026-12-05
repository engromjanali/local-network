import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/errors/app_exception.dart';
import '../../core/network/interface_selector.dart';
import '../../core/security/fingerprint.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets/network_chip.dart';
import '../connection/receive_cubit.dart';
import '../discovery/reachability.dart';

/// Network diagnostics (docs/PLAN.md §23): what this device sees and a
/// connection test.
class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  final _target = TextEditingController();
  List<NetworkInterface> _all = const [];
  String? _result;
  bool _resultOk = false;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await widget.services.network.check();
    List<NetworkInterface> all;
    try {
      all = await NetworkInterface.list(type: InternetAddressType.IPv4);
    } on Object {
      all = const [];
    }
    if (mounted) setState(() => _all = all);
  }

  Future<void> _test() async {
    final l = context.l10n;
    final address = ReceiveCubit.parseAddress(_target.text);
    if (address == null) {
      setState(() {
        _result = l.errInvalidAddress;
        _resultOk = false;
      });
      return;
    }
    setState(() {
      _testing = true;
      _result = null;
    });
    final watch = Stopwatch()..start();
    final services = widget.services;
    try {
      final conn = await services.connector.connect(
        hosts: [address.$1],
        port: address.$2,
      );
      conn.client.close();
      _resultOk = true;
      _result = l.diagOk(
        watch.elapsedMilliseconds,
        conn.info.name,
        Fingerprint.shortCode(conn.info.fingerprint),
        conn.info.sharing ? l.diagSharing : l.diagNotSharing,
      );
    } on AppException catch (e) {
      _resultOk = false;
      final outcome = e.outcome;
      final advice = outcome == null
          ? null
          : Reachability.explain(
              Reachability.verdict(
                ownAddresses: [
                  for (final a in services.network.current.addresses) a.address,
                ],
                target: address.$1,
                outcome: outcome,
              ),
            );
      _result = [
        l.diagFailed(watch.elapsedMilliseconds, outcome?.name ?? e.code),
        l.describe(e),
        if (advice != null) l.describe(advice),
      ].join('\n');
    }
    if (mounted) setState(() => _testing = false);
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    final discovery = services.discovery;
    final usable = services.network.current.addresses;
    final theme = Theme.of(context);
    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(text, style: theme.textTheme.titleSmall),
    );
    final l = context.l10n;
    String yesNo(bool v) => v ? l.yes : l.no;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.diagnostics),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: l.refresh,
            onPressed: _load,
          ),
        ],
      ),
      body: ListView(
        children: [
          header(l.diagInterfaces),
          if (_all.isEmpty) ListTile(title: Text(l.diagNoInterfaces)),
          for (final i in _all)
            for (final a in i.addresses)
              ListTile(
                dense: true,
                title: Text('${i.name} · ${a.address}'),
                subtitle: Text(_why(l, a.address, usable)),
                trailing: usable.any((u) => u.address == a.address)
                    ? const Icon(Icons.check_circle_outline)
                    : null,
              ),
          header(l.diagDiscovery),
          ListTile(
            dense: true,
            title: Text(l.diagMdns),
            trailing: Text(yesNo(discovery.mdnsAvailable)),
          ),
          ListTile(
            dense: true,
            title: Text(l.diagBrowsing),
            trailing: Text(yesNo(discovery.isBrowsing)),
          ),
          ListTile(
            dense: true,
            title: Text(l.diagAdvertising),
            trailing: Text(yesNo(discovery.isAdvertising)),
          ),
          ListTile(
            dense: true,
            title: Text(l.diagUdp),
            trailing: Text(
              discovery.udp == null
                  ? l.diagUdpNa
                  : yesNo(discovery.udp!.isRunning),
            ),
          ),
          ListTile(
            dense: true,
            title: Text(l.diagSeen),
            trailing: Text('${discovery.registry.peers.length}'),
          ),
          header(l.diagTest),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _target,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: l.address,
                hintText: l.addressHint,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _test(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: _testing ? null : _test,
              icon: const Icon(Icons.network_ping),
              label: Text(_testing ? l.diagTesting : l.diagTestButton),
            ),
          ),
          if (_result != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Text(
                _result!,
                style: TextStyle(
                  color: _resultOk
                      ? theme.colorScheme.primary
                      : theme.colorScheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Why an interface is used for sharing or not.
  static String _why(
    AppLocalizations l,
    String address,
    List<LanAddress> usable,
  ) {
    final used = usable.where((u) => u.address == address).firstOrNull;
    if (used != null) {
      return l.diagUsed(NetworkChip.describe(l, used.kind).$2);
    }
    if (!InterfaceSelector.isPrivateIPv4(address)) return l.diagNotPrivate;
    return l.diagExcluded;
  }
}
