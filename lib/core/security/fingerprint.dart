import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Certificate fingerprints: base64url (no padding) SHA-256 of the DER bytes.
abstract final class Fingerprint {
  static String ofDer(List<int> der) =>
      base64Url.encode(sha256.convert(der).bytes).replaceAll('=', '');

  /// Short code people compare by eye, e.g. `4FA2-9C1E`.
  static String shortCode(String fingerprint) {
    final bytes = _decode(fingerprint);
    if (bytes.length < 4) return '----';
    final hex = bytes
        .take(4)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
    return '${hex.substring(0, 4)}-${hex.substring(4)}';
  }

  /// Constant-time comparison.
  static bool equals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  static Uint8List _decode(String fingerprint) {
    try {
      return base64Url.decode(base64Url.normalize(fingerprint));
    } on FormatException {
      return Uint8List(0);
    }
  }
}
