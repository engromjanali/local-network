import '../constants.dart';

/// Response body of `GET /v1/info`.
class DeviceInfo {
  const DeviceInfo({
    required this.deviceId,
    required this.name,
    required this.os,
    required this.appVersion,
    required this.fingerprint,
    required this.sharing,
    this.protocol = Protocol.name,
    this.version = Protocol.version,
    this.minVersion = Protocol.minVersion,
    this.needsPin = false,
    this.capabilities = const ['download', 'range', 'hash'],
  });

  final String protocol;
  final int version;
  final int minVersion;
  final String deviceId;
  final String name;
  final String os;
  final String appVersion;

  /// Base64url SHA-256 of the device's TLS certificate (DER).
  final String fingerprint;
  final bool sharing;
  final bool needsPin;
  final List<String> capabilities;

  bool get isCompatible =>
      protocol == Protocol.name &&
      minVersion <= Protocol.version &&
      Protocol.version <= version;

  Map<String, Object?> toJson() => {
    'protocol': protocol,
    'version': version,
    'minVersion': minVersion,
    'deviceId': deviceId,
    'name': name,
    'os': os,
    'appVersion': appVersion,
    'fingerprint': fingerprint,
    'sharing': sharing,
    'needsPin': needsPin,
    'capabilities': capabilities,
  };

  factory DeviceInfo.fromJson(Map<String, Object?> json) => DeviceInfo(
    protocol: json['protocol'] as String? ?? '',
    version: (json['version'] as num?)?.toInt() ?? 0,
    minVersion: (json['minVersion'] as num?)?.toInt() ?? 0,
    deviceId: json['deviceId'] as String? ?? '',
    name: json['name'] as String? ?? 'Unknown device',
    os: json['os'] as String? ?? 'unknown',
    appVersion: json['appVersion'] as String? ?? '',
    fingerprint: json['fingerprint'] as String? ?? '',
    sharing: json['sharing'] as bool? ?? false,
    needsPin: json['needsPin'] as bool? ?? false,
    capabilities:
        (json['capabilities'] as List?)?.whereType<String>().toList() ??
        const [],
  );
}
