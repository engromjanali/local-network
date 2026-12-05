import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;

import 'device_identity.dart';

/// Loads the device identity, creating it on first run (docs/PLAN.md §11.1).
///
/// The identity (with its private key) lives in Keychain / Android
/// Keystore-backed storage. If that storage is unavailable (for example an
/// unsigned macOS debug build without keychain access), it falls back to a
/// file in the app-support directory, which is private to the app.
class IdentityStore {
  IdentityStore(this.directory, {FlutterSecureStorage? secureStorage})
    : _secure = secureStorage ?? const FlutterSecureStorage();

  static const _key = 'lanshare.identity.v1';

  final Directory directory;
  final FlutterSecureStorage _secure;

  File get _file => File(p.join(directory.path, 'identity.json'));

  Future<DeviceIdentity> loadOrCreate() async {
    final fromSecure = await _readSecure();
    if (fromSecure != null) {
      await _deleteFile(); // migrated earlier; drop any leftover copy
      return fromSecure;
    }
    // Phase 1 stored the identity in a file: keep it so peers' pins stay valid.
    final identity = await _readFile() ?? DeviceIdentity.generate();
    if (await _writeSecure(identity)) {
      await _deleteFile();
    } else {
      await _writeFile(identity);
    }
    return identity;
  }

  Future<DeviceIdentity?> _readSecure() async {
    try {
      final raw = await _secure.read(key: _key);
      return raw == null ? null : _parse(raw);
    } on Object {
      return null;
    }
  }

  Future<bool> _writeSecure(DeviceIdentity identity) async {
    try {
      await _secure.write(key: _key, value: jsonEncode(identity.toJson()));
      return await _readSecure() != null;
    } on Object {
      return false;
    }
  }

  Future<DeviceIdentity?> _readFile() async {
    final file = _file;
    if (!await file.exists()) return null;
    try {
      return _parse(await file.readAsString());
    } on Object {
      return null;
    }
  }

  Future<void> _writeFile(DeviceIdentity identity) async {
    await directory.create(recursive: true);
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(jsonEncode(identity.toJson()), flush: true);
    await tmp.rename(_file.path);
  }

  Future<void> _deleteFile() async {
    if (await _file.exists()) await _file.delete();
  }

  static DeviceIdentity? _parse(String raw) {
    try {
      return DeviceIdentity.fromJson((jsonDecode(raw) as Map).cast());
    } on Object {
      return null;
    }
  }
}
