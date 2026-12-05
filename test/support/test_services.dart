import 'dart:io';

import 'package:drift/native.dart';
import 'package:lan_share/app/app_services.dart';
import 'package:lan_share/core/network/interface_selector.dart';
import 'package:lan_share/core/network/network_monitor.dart';
import 'package:lan_share/core/security/device_identity.dart';
import 'package:lan_share/core/storage/app_database.dart';
import 'package:lan_share/features/discovery/discovery_service.dart';
import 'package:lan_share/features/settings/settings_cubit.dart';
import 'package:lan_share/features/settings/settings_store.dart';
import 'package:lan_share/features/transfer/downloader.dart';
import 'package:lan_share/features/transfer/transfer_manager.dart';
import 'package:path/path.dart' as p;

import 'fake_discovery.dart';

/// AppServices with an in-memory database, fake mDNS and no UDP.
class TestServices {
  TestServices._(
    this.services,
    this.browser,
    this.advertiser,
    this.store,
    this.tmp,
    this.shareIntake,
  );

  final AppServices services;
  final FakeBrowser browser;
  final FakeAdvertiser advertiser;
  final MemorySettingsStore store;
  final Directory tmp;
  final FakeShareIntake shareIntake;

  static TestServices create({
    List<LanAddress> addresses = const [
      LanAddress('wlan0', '127.0.0.1', LanKind.wifi),
    ],
    bool onboarded = true,
  }) {
    final tmp = Directory.systemTemp.createTempSync('lanshare_ui');
    final identity = DeviceIdentity.generate();
    final monitor = NetworkMonitor(
      readAddresses: () async => addresses,
      interval: const Duration(days: 1),
    );
    final browser = FakeBrowser();
    final advertiser = FakeAdvertiser();
    final store = MemorySettingsStore();
    final shareIntake = FakeShareIntake();
    if (onboarded) store.values['onboarded'] = '1';
    final services = AppServices(
      identity: identity,
      settings: SettingsCubit(store, defaultName: 'Test phone'),
      os: 'test',
      downloadsDir: Directory(p.join(tmp.path, 'downloads')),
      partialsDir: Directory(p.join(tmp.path, 'partials')),
      pickedFilesDir: Directory(p.join(tmp.path, 'picked')),
      transfers: TransferManager(
        db: AppDatabase(NativeDatabase.memory()),
        downloader: Downloader(
          downloadsDir: Directory(p.join(tmp.path, 'downloads')),
          partialsDir: Directory(p.join(tmp.path, 'partials')),
        ),
      ),
      network: monitor,
      discovery: DiscoveryService(
        ownDeviceId: identity.deviceId,
        monitor: monitor,
        browser: browser,
        advertiser: advertiser,
      ),
      shareIntake: shareIntake,
    );
    return TestServices._(
      services,
      browser,
      advertiser,
      store,
      tmp,
      shareIntake,
    );
  }
}
