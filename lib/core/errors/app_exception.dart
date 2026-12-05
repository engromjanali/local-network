/// Errors shown to the user. [code] maps to a message in the UI
/// (docs/PLAN.md §19); [message] is already readable on its own.
class AppException implements Exception {
  const AppException(this.code, this.message);

  final String code;
  final String message;

  static const peerUnreachable = 'PEER_UNREACHABLE';
  static const fingerprintMismatch = 'FINGERPRINT_MISMATCH';
  static const versionUnsupported = 'VERSION_UNSUPPORTED';
  static const fileChanged = 'FILE_CHANGED';
  static const verifyFailed = 'VERIFY_FAILED';
  static const insufficientStorage = 'INSUFFICIENT_STORAGE';
  static const interrupted = 'INTERRUPTED';
  static const cancelled = 'CANCELLED';
  static const badResponse = 'BAD_RESPONSE';

  @override
  String toString() => 'AppException($code): $message';
}
