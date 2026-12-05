import 'dart:convert';
import 'dart:io';

import 'package:basic_utils/basic_utils.dart';
import 'package:uuid/uuid.dart';

import 'fingerprint.dart';

/// This install's identity: a random device ID plus a self-signed TLS
/// certificate. Peers pin the certificate's [fingerprint].
class DeviceIdentity {
  DeviceIdentity({
    required this.deviceId,
    required this.certificatePem,
    required this.privateKeyPem,
  }) : fingerprint = Fingerprint.ofDer(
         CryptoUtils.getBytesFromPEMString(certificatePem),
       );

  final String deviceId;
  final String certificatePem;
  final String privateKeyPem;
  final String fingerprint;

  String get shortCode => Fingerprint.shortCode(fingerprint);

  /// Generates a new EC P-256 key and a 10-year self-signed certificate.
  factory DeviceIdentity.generate({String? deviceId}) {
    final id = deviceId ?? const Uuid().v4();
    final pair = CryptoUtils.generateEcKeyPair();
    final privateKey = pair.privateKey as ECPrivateKey;
    final publicKey = pair.publicKey as ECPublicKey;
    final csr = X509Utils.generateEccCsrPem(
      {'CN': 'lanshare-$id'},
      privateKey,
      publicKey,
    );
    final cert = X509Utils.generateSelfSignedCertificate(
      privateKey,
      csr,
      3650,
      serialNumber: DateTime.now().microsecondsSinceEpoch.toString(),
    );
    return DeviceIdentity(
      deviceId: id,
      certificatePem: cert,
      privateKeyPem: CryptoUtils.encodeEcPrivateKeyToPem(privateKey),
    );
  }

  /// TLS server context presenting this identity's certificate.
  SecurityContext serverContext() => SecurityContext(withTrustedRoots: false)
    ..useCertificateChainBytes(utf8.encode(certificatePem))
    ..usePrivateKeyBytes(utf8.encode(privateKeyPem));

  Map<String, String> toJson() => {
    'deviceId': deviceId,
    'certificatePem': certificatePem,
    'privateKeyPem': privateKeyPem,
  };

  factory DeviceIdentity.fromJson(Map<String, Object?> json) => DeviceIdentity(
    deviceId: json['deviceId'] as String,
    certificatePem: json['certificatePem'] as String,
    privateKeyPem: json['privateKeyPem'] as String,
  );
}
