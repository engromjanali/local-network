import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

/// SHA-256 of a whole file, computed off the UI isolate.
abstract final class FileHasher {
  static Future<String> sha256OfFile(String path) =>
      Isolate.run(() => _hash(path));

  static Future<String> _hash(String path) async {
    final digest = await sha256.bind(File(path).openRead()).first;
    return digest.toString();
  }
}
