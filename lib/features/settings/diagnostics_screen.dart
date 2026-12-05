import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/errors/app_exception.dart';
import '../../core/network/interface_selector.dart';
import '../../core/security/fingerprint.dart';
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
    final address = ReceiveCubit.parseAddress(_target.text);
    if (address == null) {
      setState(() {
        _result = 'Enter an address like 192.168.1.10:47213.';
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
      _result =
          'OK in ${watch.elapsedMilliseconds} ms: ${conn.info.name}, '
          'security code ${Fingerprint.shortCode(conn.info.fingerprint)}, '
          '${conn.info.sharing ? 'sharing' : 'not sharing'}.';
    } on AppException catch (e) {
      _resultOk = false;
      final outcome = e.outcome;
      final verdict = outcome == null
          ? NetworkVerdict.ok
          : Reachability.verdict(
              ownAddresses: [
                for (final a in services.network.current.addresses) a.address,
              ],
              target: address.$1,
              outcome: outcome,
            );
      _result = [
        'Failed after ${watch.elapsedMilliseconds} ms'
            '${outcome == null ? '' : ' (${outcome.name})'}.',
        e.message,
        if (verdict != NetworkVerdict.ok) Reachability.message(verdict),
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
    String yesNo(bool v) => v ? 'Yes' : 'No';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Network diagnostics'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _load,
          ),
        ],
      ),
      body: ListView(
        children: [
          header('Interfaces'),
          if (_all.isEmpty) const ListTile(title: Text('No IPv4 interfaces.')),
          for (final i in _all)
            for (final a in i.addresses)
              ListTile(
                dense: true,
                title: Text('${i.name} · ${a.address}'),
                subtitle: Text(_why(i.name, a.address, usable)),
                trailing: usable.any((u) => u.address == a.address)
                    ? const Icon(Icons.check_circle_outline)
                    : null,
              ),
          header('Discovery'),
          ListTile(
            dense: true,
            title: const Text('mDNS works on this device'),
            trailing: Text(yesNo(discovery.mdnsAvailable)),
          ),
          ListTile(
            dense: true,
            title: const Text('Looking for devices'),
            trailing: Text(yesNo(discovery.isBrowsing)),
          ),
          ListTile(
            dense: true,
            title: const Text('Announcing this device'),
            trailing: Text(yesNo(discovery.isAdvertising)),
          ),
          ListTile(
            dense: true,
            title: const Text('UDP fallback'),
            trailing: Text(
              discovery.udp == null
                  ? 'Not on this platform'
                  : yesNo(discovery.udp!.isRunning),
            ),
          ),
          ListTile(
            dense: true,
            title: const Text('Devices seen'),
            trailing: Text('${discovery.registry.peers.length}'),
          ),
          header('Test a connection'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _target,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Address',
                hintText: '192.168.1.10:47213',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _test(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: _testing ? null : _test,
              icon: const Icon(Icons.network_ping),
              label: Text(_testing ? 'Testing…' : 'Test'),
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
  static String _why(String name, String address, List<LanAddress> usable) {
    final used = usable.where((u) => u.address == address).firstOrNull;
    if (used != null) return 'Used for sharing (${used.kind.name})';
    if (!InterfaceSelector.isPrivateIPv4(address)) {
      return 'Not used: not a local-network address';
    }
    return 'Not used: VPN, mobile data or virtual interface';
  }
}
