import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/security/device_identity.dart';
import '../core/security/identity_store.dart';

/// Everything the app needs at startup. A proper DI container comes with the
/// full app (docs/PLAN.md §8.5); Phase 1 passes this object down.
class AppServices {
  AppServices({
    required this.identity,
    required this.deviceName,
    required this.os,
    required this.downloadsDir,
    required this.partialsDir,
    required this.pickedFilesDir,
  });

  final DeviceIdentity identity;
  final String deviceName;
  final String os;

  /// Where finished downloads go.
  final Directory downloadsDir;

  /// Incomplete downloads (`*.partial`), kept for resume.
  final Directory partialsDir;

  /// Copies of picked files that had no file path (Android content URIs).
  final Directory pickedFilesDir;

  static Future<AppServices> load() async {
    final support = await getApplicationSupportDirectory();
    final identity = await IdentityStore(support).loadOrCreate();
    return AppServices(
      identity: identity,
      deviceName: await _deviceName(),
      os: Platform.operatingSystem,
      downloadsDir: await _downloadsDir(),
      partialsDir: Directory(p.join(support.path, 'partials')),
      pickedFilesDir: Directory(
        p.join((await getTemporaryDirectory()).path, 'picked'),
      ),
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
