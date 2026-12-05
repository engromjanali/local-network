import 'package:material_ui/material_ui.dart';

import '../../core/network/interface_selector.dart';
import '../../core/network/network_monitor.dart';
import '../../l10n/l10n.dart';

/// "Wi-Fi · 192.168.1.5" / "No local network", kept up to date
/// (docs/PLAN.md §18.1).
class NetworkChip extends StatelessWidget {
  const NetworkChip({super.key, required this.monitor});

  final NetworkMonitor monitor;

  static (IconData, String) describe(AppLocalizations l, LanKind kind) =>
      switch (kind) {
        LanKind.wifi => (Icons.wifi, l.netWifi),
        LanKind.hotspot => (Icons.wifi_tethering, l.netHotspot),
        LanKind.ethernet => (Icons.settings_ethernet, l.netEthernet),
        LanKind.other => (Icons.lan, l.netOther),
      };

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<NetworkSnapshot>(
      stream: monitor.changes,
      initialData: monitor.current,
      builder: (context, snap) {
        final l = context.l10n;
        final primary = snap.requireData.primary;
        if (primary == null) {
          return Chip(
            avatar: Icon(
              Icons.wifi_off,
              size: 18,
              color: Theme.of(context).colorScheme.error,
            ),
            label: Text(l.noLocalNetwork),
          );
        }
        final (icon, kind) = describe(l, primary.kind);
        return Chip(
          avatar: Icon(icon, size: 18),
          label: Text(l.netChip(kind, primary.address)),
        );
      },
    );
  }
}
