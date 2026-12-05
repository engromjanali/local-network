import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'device_identity.dart';

/// Loads the device identity, creating it on first run.
///
/// Phase 1 keeps it in the app-support directory. Phase 2 moves the private
/// key to Keychain / Android Keystore (docs/PLAN.md §11.1).
class IdentityStore {
  IdentityStore(this.directory);

  final Directory directory;

  File get _file => File(p.join(directory.path, 'identity.json'));

  Future<DeviceIdentity> loadOrCreate() async {
    final file = _file;
    if (await file.exists()) {
      try {
        final json = jsonDecode(await file.readAsString());
        return DeviceIdentity.fromJson((json as Map).cast());
      } on Object {
        // Corrupt file: fall through and regenerate.
      }
    }
    final identity = DeviceIdentity.generate();
    await directory.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(identity.toJson()), flush: true);
    await tmp.rename(file.path);
    return identity;
  }
}
