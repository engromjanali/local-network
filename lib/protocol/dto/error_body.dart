/// Error codes shared by host and client (docs/PLAN.md §12.4).
abstract final class ErrorCodes {
  static const badRequest = 'BAD_REQUEST';
  static const unauthorized = 'UNAUTHORIZED';
  static const tokenExpired = 'TOKEN_EXPIRED';
  static const pinInvalid = 'PIN_INVALID';
  static const qrTokenInvalid = 'QR_TOKEN_INVALID';
  static const tooManyAttempts = 'TOO_MANY_ATTEMPTS';
  static const kicked = 'KICKED';
  static const serverBusy = 'SERVER_BUSY';
  static const requestTooLarge = 'REQUEST_TOO_LARGE';
  static const notSharing = 'NOT_SHARING';
  static const fileNotFound = 'FILE_NOT_FOUND';
  static const fileGone = 'FILE_GONE';
  static const rangeInvalid = 'RANGE_INVALID';
  static const versionUnsupported = 'VERSION_UNSUPPORTED';
  static const internal = 'INTERNAL';
}

/// `{"error": {"code": "...", "message": "..."}}`. [message] is English;
/// clients translate known codes and fall back to it.
class ErrorBody {
  const ErrorBody(this.code, this.message, {this.retryAfter, this.triesLeft});

  final String code;
  final String message;
  final int? retryAfter;

  /// `PIN_INVALID`: wrong PINs left before the lockout (optional, v1.0+).
  final int? triesLeft;

  Map<String, Object?> toJson() => {
    'error': {
      'code': code,
      'message': message,
      'retryAfter': retryAfter,
      if (triesLeft != null) 'triesLeft': triesLeft,
    },
  };

  static ErrorBody? tryParse(Object? json) {
    if (json is! Map) return null;
    final error = json['error'];
    if (error is! Map) return null;
    final code = error['code'];
    final message = error['message'];
    if (code is! String || message is! String) return null;
    return ErrorBody(
      code,
      message,
      retryAfter: (error['retryAfter'] as num?)?.toInt(),
      triesLeft: (error['triesLeft'] as num?)?.toInt(),
    );
  }
}
