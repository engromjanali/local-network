import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/network/network_monitor.dart';
import '../core/platform/share_intake.dart';
import '../core/security/device_identity.dart';
import '../core/security/identity_store.dart';
import '../core/storage/app_database.dart';
import '../features/connection/peer_connector.dart';
import '../features/discovery/discovery_service.dart';
import '../features/discovery/mdns.dart';
import '../features/discovery/udp_discovery.dart';
import '../features/settings/settings_cubit.dart';
import '../features/settings/settings_store.dart';
import '../features/transfer/downloader.dart';
import '../features/transfer/transfer_manager.dart';

/// Everything the app needs at startup, passed down from the root
/// (docs/PLAN.md §8.5).
class AppServices {
  AppServices({
    required this.identity,
    required this.settings,
    required this.os,
    required this.downloadsDir,
    required this.partialsDir,
    required this.pickedFilesDir,
    required this.transfers,
    required this.network,
    required this.discovery,
    this.shareIntake = const NoShareIntake(),
  });

  final DeviceIdentity identity;

  /// User settings; [deviceName] comes from here.
  final SettingsCubit settings;

  String get deviceName => settings.state.deviceName;
  final String os;

  /// Where finished downloads go.
  final Directory downloadsDir;

  /// Incomplete downloads (`*.partial`), kept for resume.
  final Directory partialsDir;

  /// Copies of picked files that had no file path (Android content URIs).
  final Directory pickedFilesDir;

  /// Download queue, retries and history.
  final TransferManager transfers;

  /// Current local addresses; emits when the network changes.
  final NetworkMonitor network;

  /// Nearby devices (mDNS + UDP) and our own advert while sharing.
  final DiscoveryService discovery;

  /// Files shared into the app from other apps.
  final ShareIntake shareIntake;

  /// Connects to a peer, trying all its addresses at once.
  PeerConnector get connector =>
      PeerConnector(localDeviceId: identity.deviceId);

  static Future<AppServices> load() async {
    final support = await getApplicationSupportDirectory();
    final identity = await IdentityStore(support).loadOrCreate();
    final settings = SettingsCubit(
      await PrefsSettingsStore.open(),
      defaultName: await _deviceName(),
    );
    final downloadsDir = await _downloadsDir();
    final partialsDir = Directory(p.join(support.path, 'partials'));
    final transfers = TransferManager(
      db: AppDatabase.open(),
      downloader: Downloader(
        downloadsDir: downloadsDir,
        partialsDir: partialsDir,
        conflictPolicy: settings.state.conflictPolicy,
      ),
    );
    settings.stream.listen(
      (s) => transfers.downloader.conflictPolicy = s.conflictPolicy,
    );
    await transfers.init();
    final network = NetworkMonitor(
      triggers: Connectivity().onConnectivityChanged,
    );
    await network.start();
    final discovery = DiscoveryService(
      ownDeviceId: identity.deviceId,
      monitor: network,
      browser: BonsoirBrowser(),
      advertiser: BonsoirAdvertiser(),
      // iOS needs Apple's multicast entitlement for broadcast: mDNS only.
      udp: Platform.isIOS ? null : UdpDiscovery(ownDeviceId: identity.deviceId),
    );
    return AppServices(
      identity: identity,
      settings: settings,
      os: Platform.operatingSystem,
      downloadsDir: downloadsDir,
      partialsDir: partialsDir,
      pickedFilesDir: Directory(
        p.join((await getTemporaryDirectory()).path, 'picked'),
      ),
      transfers: transfers,
      network: network,
      discovery: discovery,
      shareIntake: Platform.isAndroid
          ? PluginShareIntake()
          : const NoShareIntake(),
    );
  }

  static Future<Directory> _downloadsDir() async {
    Directory base;
    if (Platform.isAndroid) {
      // App-specific external storage: no permission needed. MediaStore
      // Downloads comes in Phase 6 (docs/PLAN.md §14.2).
      base =
          await getExternalStorageDirectory() ??
          await getApplicationDocumentsDirectory();
    } else if (Platform.isIOS) {
      // Visible in the Files app (UIFileSharingEnabled).
      base = await getApplicationDocumentsDirectory();
    } else {
      base =
          await getDownloadsDirectory() ??
          await getApplicationDocumentsDirectory();
    }
    return Directory(p.join(base.path, 'LanShare'));
  }

  static Future<String> _deviceName() async {
    final info = DeviceInfoPlugin();
    try {
      if (Platform.isAndroid) {
        final a = await info.androidInfo;
        return '${a.manufacturer} ${a.model}'.trim();
      }
      if (Platform.isIOS) return (await info.iosInfo).name;
      if (Platform.isMacOS) return (await info.macOsInfo).computerName;
    } on Object {
      // Fall through to a generic name.
    }
    return 'My device';
  }
}
