import 'dart:async';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../shared/widgets/network_chip.dart';
import '../connection/device_files_screen.dart';
import '../connection/manual_connect_sheet.dart';
import '../connection/pin_sheet.dart';
import '../connection/receive_cubit.dart';
import '../connection/scan_page.dart';
import 'discovered_peer.dart';
import '../../l10n/l10n.dart';

/// Nearby tab (docs/PLAN.md §6.4): devices found on the network, QR scan,
/// address entry, and help when nothing shows up. Drives the connect flow:
/// PIN sheet, then the device's files.
class NearbyScreen extends StatefulWidget {
  const NearbyScreen({super.key, required this.services});

  final AppServices services;

  /// Platforms mobile_scanner supports.
  static bool get canScan =>
      Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends State<NearbyScreen> {
  Timer? _helpTimer;
  bool _showHelp = false;

  @override
  void initState() {
    super.initState();
    _helpTimer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _showHelp = true);
    });
  }

  @override
  void dispose() {
    _helpTimer?.cancel();
    super.dispose();
  }

  Future<void> _scan() async {
    final cubit = context.read<ReceiveCubit>();
    final raw = await ScanPage.open(context);
    if (raw != null) await cubit.connectQr(raw);
  }

  void _openFiles() => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const DeviceFilesScreen()));

  /// New connection: PIN first (unless a QR code unlocked it), then files.
  Future<void> _onConnected(ReceiveState s) async {
    if (s.connected) {
      _openFiles();
      return;
    }
    final ok = await PinSheet.show(context);
    if (!mounted) return;
    if (ok ?? false) {
      _openFiles();
    } else if (!context.read<ReceiveCubit>().state.connected) {
      // Sheet dismissed without a PIN: drop the half-open connection.
      await context.read<ReceiveCubit>().disconnect();
    }
  }

  Future<void> _refresh() async {
    await widget.services.network.check();
    await widget.services.discovery.burst();
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    final registry = services.discovery.registry;
    final theme = Theme.of(context);
    final l = context.l10n;
    return BlocConsumer<ReceiveCubit, ReceiveState>(
      listenWhen: (a, b) => a.peer == null && b.peer != null,
      listener: (context, s) => _onConnected(s),
      builder: (context, state) {
        final cubit = context.read<ReceiveCubit>();
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: NetworkChip(monitor: services.network),
              ),
              if (state.connecting && state.peer == null)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: LinearProgressIndicator(),
                ),
              if (state.error != null && state.peer == null)
                Card(
                  color: theme.colorScheme.errorContainer,
                  margin: const EdgeInsets.only(top: 8),
                  child: ListTile(
                    leading: Icon(
                      Icons.error_outline,
                      color: theme.colorScheme.onErrorContainer,
                    ),
                    title: Text(
                      l.describe(state.error!),
                      style: TextStyle(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: l.dismiss,
                      onPressed: cubit.clearError,
                    ),
                  ),
                ),
              if (state.connected)
                Card(
                  margin: const EdgeInsets.only(top: 8),
                  color: theme.colorScheme.primaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.link),
                    title: Text(l.connectedTo(state.peer!.name)),
                    subtitle: Text(l.filesShared(state.files.length)),
                    onTap: _openFiles,
                    trailing: IconButton(
                      icon: const Icon(Icons.link_off),
                      tooltip: l.disconnect,
                      onPressed: cubit.disconnect,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.nearbyTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: l.lookAgain,
                    onPressed: _refresh,
                  ),
                ],
              ),
              StreamBuilder<List<DiscoveredPeer>>(
                stream: registry.changes,
                initialData: registry.peers,
                builder: (context, snap) {
                  final peers = snap.requireData;
                  if (peers.isEmpty) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListTile(
                          leading: const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          title: Text(l.looking),
                        ),
                        if (_showHelp) _HelpCard(canScan: NearbyScreen.canScan),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      for (final p in peers)
                        _PeerCard(
                          peer: p,
                          enabled:
                              p.sharing &&
                              !state.connecting &&
                              state.peer?.deviceId != p.deviceId,
                          onTap: () => cubit.connectPeer(p),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (NearbyScreen.canScan)
                    FilledButton.tonalIcon(
                      onPressed: state.connecting ? null : _scan,
                      icon: const Icon(Icons.qr_code_scanner),
                      label: Text(l.scanQr),
                    ),
                  OutlinedButton.icon(
                    onPressed: state.connecting
                        ? null
                        : () => ManualConnectSheet.show(context),
                    icon: const Icon(Icons.dialpad),
                    label: Text(l.enterAddress),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PeerCard extends StatelessWidget {
  const _PeerCard({
    required this.peer,
    required this.enabled,
    required this.onTap,
  });

  final DiscoveredPeer peer;
  final bool enabled;
  final VoidCallback onTap;

  static IconData osIcon(String os) => switch (os) {
    'android' || 'ios' => Icons.smartphone,
    'macos' || 'windows' || 'linux' => Icons.laptop,
    _ => Icons.devices_other,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    return Card(
      child: ListTile(
        enabled: enabled,
        leading: CircleAvatar(child: Icon(osIcon(peer.os))),
        title: Text(peer.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          peer.sharing
              ? l.peerSharingAt(peer.addresses.first)
              : l.peerNotSharing,
        ),
        trailing: peer.sharing
            ? Icon(Icons.chevron_right, color: theme.colorScheme.primary)
            : null,
        onTap: onTap,
      ),
    );
  }
}

/// Shown when nothing was found after a while (docs/PLAN.md §9.3).
class _HelpCard extends StatelessWidget {
  const _HelpCard({required this.canScan});

  final bool canScan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.helpTitle, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(l.helpSharing),
            Text(l.helpSameNetwork),
            if (canScan) Text(l.helpScan),
            Text(l.helpAddress),
            Text(l.helpIsolation),
          ],
        ),
      ),
    );
  }
}
