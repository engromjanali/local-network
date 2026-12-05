import '../../protocol/constants.dart';

/// What a sharing device announces about itself (mDNS TXT record / UDP
/// announce). Identity comes from [deviceId] and [fingerprintPrefix], never
/// from the display name (docs/PLAN.md §10.1).
class AdvertInfo {
  const AdvertInfo({
    required this.deviceId,
    required this.name,
    required this.os,
    required this.port,
    required this.fingerprintPrefix,
    this.sharing = true,
    this.needsPin = true,
    this.version = Protocol.version,
  });

  /// Length of the fingerprint prefix carried in adverts.
  static const prefixLength = 22;

  final String deviceId;
  final String name;
  final String os;
  final int port;

  /// First [prefixLength] characters of the base64url certificate fingerprint.
  final String fingerprintPrefix;
  final bool sharing;
  final bool needsPin;
  final int version;

  static String prefixOf(String fingerprint) =>
      fingerprint.length <= prefixLength
      ? fingerprint
      : fingerprint.substring(0, prefixLength);

  Map<String, String> toTxt() => {
    'v': '$version',
    'id': deviceId,
    'fp': fingerprintPrefix,
    'os': os,
    's': sharing ? '1' : '0',
    'pin': needsPin ? '1' : '0',
  };

  /// Reads a TXT record; null if it isn't a usable LanShare advert.
  static AdvertInfo? fromTxt(
    Map<String, String> txt, {
    required String name,
    required int port,
  }) {
    final id = txt['id'];
    final fp = txt['fp'];
    final version = int.tryParse(txt['v'] ?? '');
    if (id == null ||
        id.isEmpty ||
        id.length > 64 ||
        fp == null ||
        version == null) {
      return null;
    }
    if (port <= 0 || port > 65535) return null;
    return AdvertInfo(
      deviceId: id,
      name: name,
      os: txt['os'] ?? 'unknown',
      port: port,
      fingerprintPrefix: fp,
      sharing: txt['s'] != '0',
      needsPin: txt['pin'] != '0',
      version: version,
    );
  }
}
