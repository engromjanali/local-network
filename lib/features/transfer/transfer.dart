import 'package:drift/drift.dart' show Value;

import '../../core/storage/app_database.dart';

/// Download lifecycle (docs/PLAN.md §7.3).
enum TransferStatus {
  queued,
  transferring,

  /// The sender is busy; waiting for a free slot.
  waiting,
  verifying,

  /// Stopped part-way; data kept for resume.
  interrupted,
  completed,
  cancelled,
  failed,
  verifyFailed,

  /// Interrupted too long ago; partial data deleted.
  expired;

  bool get isFinal =>
      this == completed ||
      this == cancelled ||
      this == failed ||
      this == verifyFailed ||
      this == expired;

  bool get isRunning =>
      this == transferring || this == waiting || this == verifying;

  static TransferStatus parse(String name) => values.firstWhere(
    (s) => s.name == name,
    orElse: () => TransferStatus.failed,
  );
}

/// The remote device a transfer belongs to.
class PeerRef {
  const PeerRef({
    required this.deviceId,
    required this.name,
    required this.host,
    required this.port,
    required this.fingerprint,
  });

  final String deviceId;
  final String name;
  final String host;
  final int port;
  final String fingerprint;
}

/// One download as the UI sees it.
class Transfer {
  const Transfer({
    required this.id,
    required this.peer,
    required this.fileId,
    required this.fileName,
    required this.mimeType,
    required this.totalBytes,
    required this.etag,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.transferredBytes = 0,
    this.bytesPerSecond = 0,
    this.expectedSha256,
    this.finalPath,
    this.verified = false,
    this.attempts = 0,
    this.errorCode,
    this.errorMessage,
    this.completedAt,
  });

  final String id;
  final PeerRef peer;
  final String fileId;
  final String fileName;
  final String mimeType;
  final int totalBytes;
  final int transferredBytes;

  /// Live only; not stored.
  final double bytesPerSecond;
  final String etag;
  final String? expectedSha256;
  final TransferStatus status;
  final String? finalPath;
  final bool verified;

  /// Automatic retries used for the current run.
  final int attempts;
  final String? errorCode;
  final String? errorMessage;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? completedAt;

  double get fraction => totalBytes == 0
      ? (status == TransferStatus.completed ? 1 : 0)
      : transferredBytes / totalBytes;

  /// Seconds left, or null when unknown.
  int? get secondsLeft {
    if (bytesPerSecond < 10 * 1024 || !status.isRunning) return null;
    return ((totalBytes - transferredBytes) / bytesPerSecond).ceil();
  }

  Transfer copyWith({
    int? transferredBytes,
    double? bytesPerSecond,
    TransferStatus? status,
    String? Function()? finalPath,
    bool? verified,
    int? attempts,
    String? Function()? errorCode,
    String? Function()? errorMessage,
    DateTime? updatedAt,
    DateTime? Function()? completedAt,
  }) => Transfer(
    id: id,
    peer: peer,
    fileId: fileId,
    fileName: fileName,
    mimeType: mimeType,
    totalBytes: totalBytes,
    etag: etag,
    expectedSha256: expectedSha256,
    createdAt: createdAt,
    transferredBytes: transferredBytes ?? this.transferredBytes,
    bytesPerSecond: bytesPerSecond ?? this.bytesPerSecond,
    status: status ?? this.status,
    finalPath: finalPath != null ? finalPath() : this.finalPath,
    verified: verified ?? this.verified,
    attempts: attempts ?? this.attempts,
    errorCode: errorCode != null ? errorCode() : this.errorCode,
    errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
    updatedAt: updatedAt ?? this.updatedAt,
    completedAt: completedAt != null ? completedAt() : this.completedAt,
  );

  factory Transfer.fromRow(TransferRow r) => Transfer(
    id: r.id,
    peer: PeerRef(
      deviceId: r.peerId,
      name: r.peerName,
      host: r.peerHost,
      port: r.peerPort,
      fingerprint: r.peerFingerprint,
    ),
    fileId: r.fileId,
    fileName: r.fileName,
    mimeType: r.mimeType,
    totalBytes: r.totalBytes,
    transferredBytes: r.transferredBytes,
    etag: r.etag,
    expectedSha256: r.expectedSha256,
    status: TransferStatus.parse(r.status),
    finalPath: r.finalPath,
    verified: r.verified,
    attempts: r.attempts,
    errorCode: r.errorCode,
    errorMessage: r.errorMessage,
    createdAt: r.createdAt,
    updatedAt: r.updatedAt,
    completedAt: r.completedAt,
  );

  TransfersCompanion toCompanion() => TransfersCompanion(
    id: Value(id),
    direction: const Value('download'),
    peerId: Value(peer.deviceId),
    peerName: Value(peer.name),
    peerHost: Value(peer.host),
    peerPort: Value(peer.port),
    peerFingerprint: Value(peer.fingerprint),
    fileId: Value(fileId),
    fileName: Value(fileName),
    mimeType: Value(mimeType),
    totalBytes: Value(totalBytes),
    transferredBytes: Value(transferredBytes),
    status: Value(status.name),
    errorCode: Value(errorCode),
    errorMessage: Value(errorMessage),
    etag: Value(etag),
    expectedSha256: Value(expectedSha256),
    finalPath: Value(finalPath),
    verified: Value(verified),
    attempts: Value(attempts),
    createdAt: Value(createdAt),
    updatedAt: Value(updatedAt),
    completedAt: Value(completedAt),
  );
}
