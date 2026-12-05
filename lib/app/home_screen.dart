import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../features/discovery/nearby_screen.dart';
import '../features/hosting/host_cubit.dart';
import '../features/hosting/share_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/transfer/transfers_cubit.dart';
import '../features/transfer/transfers_screen.dart';
import 'app_services.dart';

/// Home with bottom navigation (docs/PLAN.md §6.1).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.services});

  final AppServices services;

  static const nearby = 0, share = 1, transfers = 2, settings = 3;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final AppLifecycleListener _lifecycle;
  int _tab = HomeScreen.nearby;
  bool _foreground = true;

  AppServices get services => widget.services;

  static const _titles = ['Nearby', 'Share', 'Transfers', 'Settings'];

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onShow: () => _setForeground(true),
      onHide: () => _setForeground(false),
    );
    _syncBrowsing();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    services.discovery.stopBrowsing();
    super.dispose();
  }

  void _setForeground(bool value) {
    _foreground = value;
    _syncBrowsing();
  }

  /// Look for devices only while the Nearby tab is on screen: saves battery
  /// and multicast traffic (docs/PLAN.md §6.4).
  void _syncBrowsing() {
    if (_foreground && _tab == HomeScreen.nearby) {
      services.discovery.startBrowsing();
    } else {
      services.discovery.stopBrowsing();
    }
  }

  void _select(int tab) {
    setState(() => _tab = tab);
    _syncBrowsing();
  }

  @override
  Widget build(BuildContext context) {
    final sharing = context.select<HostCubit, bool>((c) => c.state.sharing);
    final pin = context.select<HostCubit, String?>((c) => c.state.pin);
    final active = context.select<TransfersCubit, int>(
      (c) => c.state.active.length,
    );
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_tab])),
      body: Column(
        children: [
          if (sharing && _tab != HomeScreen.share)
            Material(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.wifi_tethering),
                title: Text(
                  pin == null
                      ? 'Sharing'
                      : 'Sharing · PIN ${pin.substring(0, 3)} ${pin.substring(3)}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _select(HomeScreen.share),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                NearbyScreen(services: services),
                ShareScreen(services: services),
                const TransfersScreen(),
                SettingsScreen(services: services),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _select,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.radar_outlined),
            selectedIcon: Icon(Icons.radar),
            label: 'Nearby',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: sharing,
              smallSize: 8,
              child: const Icon(Icons.upload_outlined),
            ),
            selectedIcon: const Icon(Icons.upload),
            label: 'Share',
          ),
          NavigationDestination(
            icon: Badge.count(
              count: active,
              isLabelVisible: active > 0,
              child: const Icon(Icons.swap_vert),
            ),
            label: 'Transfers',
          ),
          const NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
