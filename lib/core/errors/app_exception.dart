import '../network/connect_outcome.dart';

/// Errors and notices shown to the user. The UI translates [code] (with
/// [args]) via `describe` in lib/l10n (docs/PLAN.md §19); [message] is the
/// English fallback for codes it doesn't know (e.g. from a newer sender).
class AppException implements Exception {
  const AppException(
    this.code,
    this.message, {
    this.outcome,
    this.retryAfter,
    this.args = const {},
  });

  final String code;
  final String message;

  /// For connection failures: timeout vs refused, used to explain
  /// network problems (docs/PLAN.md §9.3).
  final ConnectOutcome? outcome;

  /// Seconds to wait before trying again (e.g. PIN lockout).
  final int? retryAfter;

  /// Values for the translated message, e.g. `{'name': 'Pixel 8'}`.
  final Map<String, Object> args;

  static const peerUnreachable = 'PEER_UNREACHABLE';
  static const fingerprintMismatch = 'FINGERPRINT_MISMATCH';
  static const versionUnsupported = 'VERSION_UNSUPPORTED';
  static const fileChanged = 'FILE_CHANGED';
  static const verifyFailed = 'VERIFY_FAILED';
  static const insufficientStorage = 'INSUFFICIENT_STORAGE';
  static const interrupted = 'INTERRUPTED';
  static const cancelled = 'CANCELLED';
  static const badResponse = 'BAD_RESPONSE';

  // Local, user-facing codes (never sent over the network).
  static const invalidAddress = 'INVALID_ADDRESS';
  static const notQrCode = 'NOT_QR_CODE';
  static const peerNotSharing = 'PEER_NOT_SHARING'; // args: name
  static const pinFormat = 'PIN_FORMAT';
  static const noLocalNetwork = 'NO_LAN';
  static const isolationSuspected = 'ISOLATION_SUSPECTED';
  static const differentNetwork = 'DIFFERENT_NETWORK';
  static const peerNotListening = 'PEER_NOT_LISTENING';
  static const noFilesToShare = 'NO_FILES_TO_SHARE';
  static const addFilesFailed = 'ADD_FILES_FAILED';
  static const startSharingFailed = 'START_SHARING_FAILED';
  static const sharingAutoStopped = 'SHARING_AUTO_STOPPED'; // args: minutes

  @override
  String toString() => 'AppException($code): $message';
}
