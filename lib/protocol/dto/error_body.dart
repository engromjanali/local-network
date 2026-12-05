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

/// `{"error": {"code": "...", "message": "..."}}`
class ErrorBody {
  const ErrorBody(this.code, this.message, {this.retryAfter});

  final String code;
  final String message;
  final int? retryAfter;

  Map<String, Object?> toJson() => {
    'error': {'code': code, 'message': message, 'retryAfter': retryAfter},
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
    );
  }
}
