import 'dart:async';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/network/interface_selector.dart';
import '../../core/network/network_monitor.dart';
import '../discovery/discovered_peer.dart';
import 'receive_cubit.dart';
import 'scan_page.dart';

/// Ways to find a sender: nearby list, QR scan, and help when nothing
/// shows up (docs/PLAN.md §10).
class NearbySection extends StatefulWidget {
  const NearbySection({super.key, required this.services});

  final AppServices services;

  /// Platforms mobile_scanner supports.
  static bool get canScan =>
      Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  @override
  State<NearbySection> createState() => _NearbySectionState();
}

class _NearbySectionState extends State<NearbySection> {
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

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    final registry = services.discovery.registry;
    final theme = Theme.of(context);
    final cubit = context.read<ReceiveCubit>();
    final connecting = context.select<ReceiveCubit, bool>(
      (c) => c.state.connecting,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StreamBuilder<NetworkSnapshot>(
          stream: services.network.changes,
          initialData: services.network.current,
          builder: (context, snap) => Align(
            alignment: Alignment.centerLeft,
            child: _NetworkChip(snapshot: snap.requireData),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: Text('Nearby', style: theme.textTheme.titleMedium)),
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Look again',
              onPressed: services.discovery.burst,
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
                  const ListTile(
                    leading: SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    title: Text('Looking for devices that are sharing…'),
                  ),
                  if (_showHelp) _HelpCard(canScan: NearbySection.canScan),
                ],
              );
            }
            return Column(
              children: [
                for (final p in peers)
                  ListTile(
                    leading: Icon(_osIcon(p.os)),
                    title: Text(p.name),
                    subtitle: Text(
                      p.sharing
                          ? 'Sharing · ${p.addresses.first}'
                          : 'Not sharing',
                    ),
                    enabled: p.sharing && !connecting,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => cubit.connectPeer(p),
                  ),
              ],
            );
          },
        ),
        if (NearbySection.canScan) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: connecting ? null : _scan,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scan QR code'),
          ),
        ],
      ],
    );
  }

  static IconData _osIcon(String os) => switch (os) {
    'android' || 'ios' => Icons.smartphone,
    'macos' || 'windows' || 'linux' => Icons.laptop,
    _ => Icons.devices_other,
  };
}

class _NetworkChip extends StatelessWidget {
  const _NetworkChip({required this.snapshot});

  final NetworkSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final primary = snapshot.primary;
    if (primary == null) {
      return Chip(
        avatar: Icon(
          Icons.wifi_off,
          size: 18,
          color: Theme.of(context).colorScheme.error,
        ),
        label: const Text('No local network'),
      );
    }
    final (icon, kind) = switch (primary.kind) {
      LanKind.wifi => (Icons.wifi, 'Wi-Fi'),
      LanKind.hotspot => (Icons.wifi_tethering, 'Hotspot'),
      LanKind.ethernet => (Icons.settings_ethernet, 'Ethernet'),
      LanKind.other => (Icons.lan, 'Network'),
    };
    return Chip(
      avatar: Icon(icon, size: 18),
      label: Text('$kind · ${primary.address}'),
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Can't find it?", style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            const Text('• Make sure the other device tapped Start sharing.'),
            const Text('• Both devices must be on the same Wi-Fi or hotspot.'),
            if (canScan)
              const Text('• Scan the QR code on the sender instead.'),
            const Text("• Or type the address shown on the sender's screen."),
            const Text(
              '• Campus, hotel and public Wi-Fi often block devices from '
              'seeing each other: use a phone hotspot instead.',
            ),
          ],
        ),
      ),
    );
  }
}
