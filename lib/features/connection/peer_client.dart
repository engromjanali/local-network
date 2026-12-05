import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../core/errors/app_exception.dart';
import '../../core/network/connect_outcome.dart';
import '../../core/security/fingerprint.dart';
import '../../protocol/constants.dart';
import '../../protocol/dto/device_info.dart';
import '../../protocol/dto/error_body.dart';
import '../../protocol/dto/file_entry.dart';
import '../../protocol/dto/session_dto.dart';

/// Talks to one remote device over HTTPS, pinned to its certificate
/// fingerprint (docs/PLAN.md §11.2). Certificate checks are never disabled
/// globally: only this client accepts only that certificate.
///
/// With no [expectedFingerprint] (manual IP), the first certificate seen is
/// pinned ("trust on first use"); the UI shows its short code so the user can
/// compare it with the code on the sender's screen.
class PeerClient {
  PeerClient({
    required this.host,
    required this.port,
    required this.localDeviceId,
    String? expectedFingerprint,
    this.expectedFingerprintPrefix,
    this.connectTimeout = const Duration(seconds: 5),
  }) : _pinned = expectedFingerprint {
    _http = HttpClient(context: SecurityContext(withTrustedRoots: false))
      ..connectionTimeout = connectTimeout
      ..idleTimeout = const Duration(seconds: 15)
      ..badCertificateCallback = _checkCertificate;
  }

  final String host;
  final int port;
  final String localDeviceId;
  final Duration connectTimeout;

  /// From an mDNS / UDP advert: the first certificate seen must start with
  /// this, then it is pinned.
  final String? expectedFingerprintPrefix;

  late final HttpClient _http;
  String? _pinned;
  String? _rejected;
  String? _token;

  /// True once a PIN or QR token was accepted.
  bool get hasSession => _token != null;

  /// Codes meaning "ask for the PIN again".
  static const sessionErrors = {
    ErrorCodes.unauthorized,
    ErrorCodes.tokenExpired,
  };

  /// Fingerprint this client is pinned to, once known.
  String? get fingerprint => _pinned;

  bool _checkCertificate(X509Certificate cert, String host, int port) {
    final seen = Fingerprint.ofDer(cert.der);
    final pinned = _pinned;
    if (pinned == null) {
      final prefix = expectedFingerprintPrefix;
      if (prefix != null && !seen.startsWith(prefix)) {
        _rejected = seen;
        return false;
      }
      _pinned = seen;
      return true;
    }
    if (Fingerprint.equals(pinned, seen)) return true;
    _rejected = seen;
    return false;
  }

  Uri _uri(String path) =>
      Uri(scheme: 'https', host: host, port: port, path: path);

  Future<DeviceInfo> info() async {
    final json = await _getJson(Protocol.pathInfo);
    final info = DeviceInfo.fromJson(json);
    if (!info.isCompatible) {
      throw AppException(
        AppException.versionUnsupported,
        '${info.name} uses a different LanShare version. Update both apps.',
      );
    }
    final pinned = _pinned;
    if (pinned == null || !Fingerprint.equals(pinned, info.fingerprint)) {
      throw const AppException(
        AppException.fingerprintMismatch,
        "This device's security code doesn't match. Don't connect unless you trust the network.",
      );
    }
    return info;
  }

  /// Exchanges a PIN or QR token for a session token.
  Future<SessionGrant> openSession(SessionRequest request) async {
    final body = utf8.encode(jsonEncode(request.toJson()));
    final response = await _send('POST', Protocol.pathSession, (r) {
      r.headers
        ..contentType = ContentType.json
        ..contentLength = body.length;
      r.add(body);
    });
    final json = await _readJson(response);
    if (response.statusCode >= 400) {
      throw errorFromResponse(response.statusCode, json);
    }
    if (json is! Map) {
      throw const AppException(
        AppException.badResponse,
        'The sender sent an unexpected reply.',
      );
    }
    final grant = SessionGrant.fromJson(json.cast());
    _token = grant.token;
    return grant;
  }

  /// Ends the session on the host (best effort) and forgets the token.
  Future<void> closeSession() async {
    if (_token == null) return;
    try {
      final response = await _send('DELETE', Protocol.pathSession);
      await response.drain<void>();
    } on AppException {
      // Host already gone: nothing to end.
    }
    _token = null;
  }

  Future<List<FileEntry>> listFiles() async {
    final json = await _getJson(Protocol.pathFiles);
    final files = json['files'];
    if (files is! List) {
      throw const AppException(
        AppException.badResponse,
        'The sender sent an unexpected reply.',
      );
    }
    return [for (final f in files) FileEntry.fromJson((f as Map).cast())];
  }

  Future<String> fileHash(String fileId) async {
    final json = await _getJson(
      '${Protocol.pathFiles}/${Uri.encodeComponent(fileId)}/hash',
    );
    final hash = json['sha256'];
    if (hash is! String) {
      throw const AppException(
        AppException.badResponse,
        'The sender sent an unexpected reply.',
      );
    }
    return hash;
  }

  /// Opens a download. With [from] > 0 asks for the rest of the file and sends
  /// `If-Range: etag`, so a changed file comes back whole (status 200).
  Future<HttpClientResponse> openDownload(
    String fileId, {
    int from = 0,
    String? etag,
  }) => _send('GET', '${Protocol.pathFiles}/${Uri.encodeComponent(fileId)}', (
    request,
  ) {
    if (from > 0) {
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=$from-');
      if (etag != null) request.headers.set(HttpHeaders.ifRangeHeader, etag);
    }
  });

  void close() => _http.close(force: true);

  Future<Map<String, Object?>> _getJson(String path) async {
    final response = await _send('GET', path);
    final json = await _readJson(response);
    if (response.statusCode >= 400) {
      throw errorFromResponse(response.statusCode, json);
    }
    if (json is! Map) {
      throw const AppException(
        AppException.badResponse,
        'The sender sent an unexpected reply.',
      );
    }
    return json.cast();
  }

  static Future<Object?> _readJson(HttpClientResponse response) async {
    final body = await utf8.decodeStream(response);
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }

  Future<HttpClientResponse> _send(
    String method,
    String path, [
    void Function(HttpClientRequest)? configure,
  ]) async {
    try {
      final request = await _http.openUrl(method, _uri(path));
      request.headers
        ..set(Protocol.headerVersion, '${Protocol.version}')
        ..set(Protocol.headerDevice, localDeviceId);
      final token = _token;
      if (token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      configure?.call(request);
      return await request.close();
    } on HandshakeException {
      throw _connectionError(ConnectOutcome.otherError);
    } on SocketException catch (e) {
      throw _connectionError(ConnectOutcome.classify(e));
    } on TimeoutException {
      throw _connectionError(ConnectOutcome.timeout);
    } on HttpException {
      throw _connectionError(ConnectOutcome.otherError);
    }
  }

  AppException _connectionError(ConnectOutcome outcome) {
    if (_rejected != null) {
      return const AppException(
        AppException.fingerprintMismatch,
        "This device's security code changed. Don't connect unless you reset LanShare on it.",
      );
    }
    return AppException(
      AppException.peerUnreachable,
      "Can't reach $host:$port. Make sure both devices are on the same Wi-Fi or hotspot.",
      outcome: outcome,
      args: {'address': '$host:$port'},
    );
  }

  /// Turns a protocol error body into an [AppException] with the host's message.
  static AppException errorFromResponse(int status, Object? json) {
    final error = ErrorBody.tryParse(json);
    if (error != null) {
      return AppException(
        error.code,
        error.message,
        retryAfter: error.retryAfter,
        args: {if (error.triesLeft != null) 'triesLeft': error.triesLeft!},
      );
    }
    return AppException(
      AppException.badResponse,
      'The sender replied with error $status.',
    );
  }
}
