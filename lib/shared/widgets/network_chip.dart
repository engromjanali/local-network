import 'package:material_ui/material_ui.dart';

import '../../core/network/interface_selector.dart';
import '../../core/network/network_monitor.dart';

/// "Wi-Fi · 192.168.1.5" / "No local network", kept up to date
/// (docs/PLAN.md §18.1).
class NetworkChip extends StatelessWidget {
  const NetworkChip({super.key, required this.monitor});

  final NetworkMonitor monitor;

  static (IconData, String) describe(LanKind kind) => switch (kind) {
    LanKind.wifi => (Icons.wifi, 'Wi-Fi'),
    LanKind.hotspot => (Icons.wifi_tethering, 'Hotspot'),
    LanKind.ethernet => (Icons.settings_ethernet, 'Ethernet'),
    LanKind.other => (Icons.lan, 'Network'),
  };

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<NetworkSnapshot>(
      stream: monitor.changes,
      initialData: monitor.current,
      builder: (context, snap) {
        final primary = snap.requireData.primary;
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
        final (icon, kind) = describe(primary.kind);
        return Chip(
          avatar: Icon(icon, size: 18),
          label: Text('$kind · ${primary.address}'),
        );
      },
    );
  }
}
