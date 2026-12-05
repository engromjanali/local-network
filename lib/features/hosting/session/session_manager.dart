import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../../../core/security/fingerprint.dart';
import '../../../protocol/dto/error_body.dart';

/// A receiver that unlocked the share with the PIN or QR token.
class ClientSession {
  ClientSession({
    required this.id,
    required this.deviceId,
    required this.name,
    required this.os,
    required this.address,
    required this.createdAt,
    required this.expiresAt,
  });

  final String id;
  final String deviceId;
  final String name;
  final String os;
  final String address;
  final DateTime createdAt;
  final DateTime expiresAt;

  /// Names of files this receiver is downloading right now.
  final Set<String> activeDownloads = {};
}

/// Why a request was refused. [code] and [message] go to the client as-is.
class SessionError implements Exception {
  const SessionError(
    this.status,
    this.code,
    this.message, {
    this.retryAfter,
    this.triesLeft,
  });

  final int status;
  final String code;
  final String message;
  final int? retryAfter;
  final int? triesLeft;

  @override
  String toString() => 'SessionError($code)';
}

/// PIN / QR access to one share session (docs/PLAN.md §11.3, §11.5).
///
/// Only hashes of the PIN, QR token and session tokens are kept. Failed PIN
/// attempts are limited per client IP (5 per minute, then a 60 s lockout)
/// and per share (20, then the host must make a new PIN).
class SessionManager {
  SessionManager({
    DateTime Function()? clock,
    Random? random,
    this.tokenLifetime = const Duration(hours: 12),
    this.maxFailuresPerMinute = 5,
    this.lockout = const Duration(seconds: 60),
    this.maxFailuresPerShare = 20,
  }) : _now = clock ?? DateTime.now,
       _random = random ?? Random.secure();

  final DateTime Function() _now;
  final Random _random;
  final Duration tokenLifetime;
  final int maxFailuresPerMinute;
  final Duration lockout;
  final int maxFailuresPerShare;

  String? _shareId;
  String? _pin;
  List<int>? _pinHash;
  String? _qrToken;
  List<int>? _qrHash;
  int _shareFailures = 0;

  final _sessionsByToken = <String, ClientSession>{};
  final _revokedTokens = <String>{};
  final _failures = <String, List<DateTime>>{};
  final _lockedUntil = <String, DateTime>{};
  final _changes = StreamController<void>.broadcast();

  bool get isSharing => _shareId != null;
  String? get shareId => _shareId;

  /// The current PIN, shown on the host's screen only.
  String? get pin => _pin;

  /// Multi-use token for the QR code; valid while this share lasts.
  String? get qrToken => _qrToken;

  /// True when too many wrong PINs were entered for this share.
  bool get pinLocked => _shareFailures >= maxFailuresPerShare;

  List<ClientSession> get sessions =>
      _sessionsByToken.values.toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  /// Fires when sessions, downloads or the PIN change (for the host UI).
  Stream<void> get changes => _changes.stream;

  void startShare() {
    _shareId = 's_${_randomToken(9)}';
    _qrToken = _randomToken(24);
    _qrHash = _hash(_qrToken!);
    _resetSessions();
    newPin();
  }

  void endShare() {
    _shareId = null;
    _pin = null;
    _pinHash = null;
    _qrToken = null;
    _qrHash = null;
    _resetSessions();
    _notify();
  }

  /// Makes a new PIN and clears the per-share failure count. Existing
  /// sessions stay valid.
  void newPin() {
    _pin = List.generate(6, (_) => _random.nextInt(10)).join();
    _pinHash = _hash(_pin!);
    _shareFailures = 0;
    _failures.clear();
    _lockedUntil.clear();
    _notify();
  }

  /// Exchanges a PIN (`method: pin`) or QR token (`method: qr`) for a
  /// session token. Throws [SessionError].
  String openSession({
    required String method,
    required String? secret,
    required String deviceId,
    required String name,
    required String os,
    required String clientIp,
  }) {
    if (!isSharing) {
      throw const SessionError(
        409,
        ErrorCodes.notSharing,
        "This device isn't sharing right now.",
      );
    }
    if (deviceId.isEmpty || deviceId.length > 64) {
      throw const SessionError(
        400,
        ErrorCodes.badRequest,
        'Missing or invalid device ID.',
      );
    }
    final now = _now();
    final locked = _lockedUntil[clientIp];
    if (locked != null && now.isBefore(locked)) {
      final seconds = locked.difference(now).inSeconds + 1;
      throw SessionError(
        429,
        ErrorCodes.tooManyAttempts,
        'Too many tries. Try again in $seconds s.',
        retryAfter: seconds,
      );
    }

    final bool ok;
    switch (method) {
      case 'pin':
        if (pinLocked) {
          throw const SessionError(
            429,
            ErrorCodes.tooManyAttempts,
            'Too many wrong PINs. Ask the sender to make a new PIN.',
          );
        }
        ok = secret != null && _matches(_pinHash, secret);
        if (!ok) {
          final left = _recordFailure(clientIp, now);
          throw SessionError(
            401,
            ErrorCodes.pinInvalid,
            left > 0
                ? 'Wrong PIN. $left ${left == 1 ? 'try' : 'tries'} left.'
                : 'Wrong PIN. Try again in ${lockout.inSeconds} s.',
            retryAfter: left > 0 ? null : lockout.inSeconds,
            triesLeft: left > 0 ? left : null,
          );
        }
      case 'qr':
        ok = secret != null && _matches(_qrHash, secret);
        if (!ok) {
          _recordFailure(clientIp, now);
          throw const SessionError(
            401,
            ErrorCodes.qrTokenInvalid,
            'This QR code is no longer valid. Scan the code on the sender again.',
          );
        }
      default:
        throw const SessionError(
          400,
          ErrorCodes.badRequest,
          'Unknown session method.',
        );
    }

    _failures.remove(clientIp);
    final token = _randomToken(32);
    _sessionsByToken[_hashKey(token)] = ClientSession(
      id: 'c_${_randomToken(9)}',
      deviceId: deviceId,
      name: _cleanName(name),
      os: os.length > 16 ? os.substring(0, 16) : os,
      address: clientIp,
      createdAt: now,
      expiresAt: now.add(tokenLifetime),
    );
    _notify();
    return token;
  }

  /// Checks a bearer token from the `Authorization` header. Throws [SessionError].
  ClientSession authenticate(String? authorization, String? deviceId) {
    if (!isSharing) {
      throw const SessionError(
        409,
        ErrorCodes.notSharing,
        "This device isn't sharing right now.",
      );
    }
    final match = RegExp(r'^Bearer ([A-Za-z0-9_-]{16,128})$')
        .firstMatch(authorization ?? '');
    if (match == null) {
      throw const SessionError(
        401,
        ErrorCodes.unauthorized,
        'Enter the PIN to see these files.',
      );
    }
    final key = _hashKey(match.group(1)!);
    if (_revokedTokens.contains(key)) {
      throw const SessionError(
        401,
        ErrorCodes.kicked,
        'The sender disconnected you.',
      );
    }
    final session = _sessionsByToken[key];
    if (session == null || session.deviceId != deviceId) {
      throw const SessionError(
        401,
        ErrorCodes.unauthorized,
        'Enter the PIN to see these files.',
      );
    }
    if (!_now().isBefore(session.expiresAt)) {
      _sessionsByToken.remove(key);
      _notify();
      throw const SessionError(
        401,
        ErrorCodes.tokenExpired,
        'Session ended. Enter the PIN again.',
      );
    }
    return session;
  }

  /// Ends a session; its next request is refused with `KICKED`.
  void revoke(String sessionId) {
    final entry = _sessionsByToken.entries
        .where((e) => e.value.id == sessionId)
        .firstOrNull;
    if (entry == null) return;
    _sessionsByToken.remove(entry.key);
    _revokedTokens.add(entry.key);
    _notify();
  }

  /// The client ending its own session.
  void close(ClientSession session) {
    _sessionsByToken.removeWhere((_, s) => identical(s, session));
    _notify();
  }

  bool isActive(ClientSession session) =>
      _sessionsByToken.containsValue(session);

  void downloadStarted(ClientSession session, String fileName) {
    session.activeDownloads.add(fileName);
    _notify();
  }

  void downloadEnded(ClientSession session, String fileName) {
    session.activeDownloads.remove(fileName);
    _notify();
  }

  Future<void> dispose() => _changes.close();

  // Returns how many tries are left before the lockout.
  int _recordFailure(String ip, DateTime now) {
    _shareFailures++;
    final window = now.subtract(const Duration(minutes: 1));
    final list = (_failures[ip] ??= [])..removeWhere((t) => t.isBefore(window));
    list.add(now);
    final left = maxFailuresPerMinute - list.length;
    if (left <= 0) {
      _lockedUntil[ip] = now.add(lockout);
      list.clear();
    }
    _notify();
    return left < 0 ? 0 : left;
  }

  void _resetSessions() {
    _sessionsByToken.clear();
    _revokedTokens.clear();
    _failures.clear();
    _lockedUntil.clear();
    _shareFailures = 0;
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  static String _cleanName(String name) {
    final clean = name.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
    if (clean.isEmpty) return 'Unknown device';
    return clean.length > 40 ? clean.substring(0, 40) : clean;
  }

  String _randomToken(int bytes) => base64Url
      .encode(List<int>.generate(bytes, (_) => _random.nextInt(256)))
      .replaceAll('=', '');

  static List<int> _hash(String value) =>
      sha256.convert(utf8.encode(value)).bytes;

  static String _hashKey(String token) => base64Url.encode(_hash(token));

  static bool _matches(List<int>? expected, String secret) {
    if (expected == null) return false;
    return Fingerprint.equals(
      base64Url.encode(expected),
      base64Url.encode(_hash(secret)),
    );
  }
}
