import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';

import '../../core/security/device_identity.dart';
import '../../core/utils/byte_range.dart';
import '../../protocol/constants.dart';
import '../../protocol/dto/device_info.dart';
import '../../protocol/dto/error_body.dart';
import '../../protocol/dto/session_dto.dart';
import 'session/session_manager.dart';
import 'shared_file_registry.dart';
import 'transfer_slots.dart';

/// HTTPS server exposing the shared files (protocol v1, docs/PLAN.md §12).
///
/// Every route except `GET /v1/info` and `POST /v1/session` needs a session
/// token from the PIN or QR code. Only files in [registry] are reachable, by
/// opaque ID. Server limits follow docs/PLAN.md §11.5.
class LocalServer {
  LocalServer({
    required this.identity,
    required this.registry,
    required this.deviceName,
    required this.os,
    SessionManager? sessions,
    TransferSlots? slots,
    this.appVersion = '0.5.0',
    this.maxConnections = 16,
  }) : sessions = sessions ?? SessionManager(),
       slots = slots ?? TransferSlots();

  final DeviceIdentity identity;
  final SharedFileRegistry registry;

  /// Shown in `/v1/info`; can change while sharing.
  String deviceName;
  final String os;
  final String appVersion;
  final SessionManager sessions;
  final TransferSlots slots;
  final int maxConnections;

  HttpServer? _server;

  bool get isRunning => _server != null;
  int? get port => _server?.port;

  /// Starts a share session and binds on all IPv4 interfaces. Tries [port]
  /// first, then any free port.
  Future<int> start({
    int port = Protocol.preferredPort,
    InternetAddress? address,
  }) async {
    if (_server != null) return _server!.port;
    final bindAddress = address ?? InternetAddress.anyIPv4;
    final handler = const Pipeline()
        .addMiddleware(_errorBoundary())
        .addMiddleware(_commonHeaders())
        .addMiddleware(_connectionLimit())
        .addMiddleware(_bodyLimit())
        .addHandler(_router().call);
    final context = identity.serverContext();
    HttpServer server;
    try {
      server = await _serveGuarded(handler, bindAddress, port, context);
    } on SocketException {
      server = await _serveGuarded(handler, bindAddress, 0, context);
    }
    server
      ..autoCompress = false
      ..idleTimeout = const Duration(seconds: 30);
    _server = server;
    sessions.startShare();
    return server.port;
  }

  /// Serves in its own error zone: a receiver disconnecting or being cut off
  /// mid-download raises asynchronous errors that must never crash the app or
  /// surface as unhandled. They are expected and ignored here.
  static Future<HttpServer> _serveGuarded(
    Handler handler,
    InternetAddress address,
    int port,
    SecurityContext context,
  ) {
    final result = Completer<HttpServer>();
    runZonedGuarded(
      () => shelf_io
          .serve(handler, address, port, securityContext: context)
          .then(result.complete, onError: result.completeError),
      (error, stack) {
        if (!result.isCompleted) result.completeError(error, stack);
      },
    );
    return result.future;
  }

  /// Ends the share: sessions die, active downloads are cut off.
  Future<void> stop() async {
    final server = _server;
    _server = null;
    sessions.endShare();
    await server?.close(force: true);
  }

  Router _router() =>
      Router(
          notFoundHandler: (_) =>
              _error(404, ErrorCodes.badRequest, 'Unknown endpoint.'),
        )
        ..get(Protocol.pathInfo, _info)
        ..post(Protocol.pathSession, _openSession)
        ..delete(
          Protocol.pathSession,
          _authed((request, session) {
            sessions.close(session);
            return Response(204);
          }),
        )
        ..get(Protocol.pathFiles, _authed(_list))
        ..get(
          '${Protocol.pathFiles}/<id>',
          (Request r, String id) => _authed((r, s) => _download(r, s, id))(r),
        )
        ..get(
          '${Protocol.pathFiles}/<id>/hash',
          (Request r, String id) => _authed((r, s) => _hash(r, id))(r),
        );

  Response _info(Request request) => _json(
    200,
    DeviceInfo(
      deviceId: identity.deviceId,
      name: deviceName,
      os: os,
      appVersion: appVersion,
      fingerprint: identity.fingerprint,
      sharing: sessions.isSharing && !registry.isEmpty,
      needsPin: true,
      capabilities: const ['download', 'range', 'hash', 'pin', 'qr'],
    ).toJson(),
  );

  Future<Response> _openSession(Request request) async {
    Object? json;
    try {
      json = jsonDecode(await request.readAsString());
    } on FormatException {
      json = null;
    }
    final body = SessionRequest.tryParse(json);
    if (body == null) {
      return _error(
        400,
        ErrorCodes.badRequest,
        'The request was not understood.',
      );
    }
    if (request.headers[Protocol.headerDevice] != body.client.deviceId) {
      return _error(
        400,
        ErrorCodes.badRequest,
        'Device ID header and body do not match.',
      );
    }
    try {
      final token = sessions.openSession(
        method: body.method,
        secret: body.secret,
        deviceId: body.client.deviceId,
        name: body.client.name,
        os: body.client.os,
        clientIp: _clientIp(request),
      );
      final session = sessions.authenticate(
        'Bearer $token',
        body.client.deviceId,
      );
      return _json(
        201,
        SessionGrant(
          token: token,
          expiresAt: session.expiresAt,
          permissions: const ['list', 'download'],
        ).toJson(),
      );
    } on SessionError catch (e) {
      return _sessionError(e);
    }
  }

  Handler _authed(FutureOr<Response> Function(Request, ClientSession) inner) =>
      (request) {
        try {
          final session = sessions.authenticate(
            request.headers[HttpHeaders.authorizationHeader],
            request.headers[Protocol.headerDevice],
          );
          return inner(request, session);
        } on SessionError catch (e) {
          return _sessionError(e);
        }
      };

  Future<Response> _list(Request request, ClientSession session) async {
    final files = await registry.refreshAll();
    return _json(200, {
      'shareId': sessions.shareId,
      'files': [for (final f in files) f.toEntry().toJson()],
    });
  }

  Future<Response> _download(
    Request request,
    ClientSession session,
    String id,
  ) async {
    final SharedFile? file;
    try {
      file = await registry.resolve(id);
    } on FileSystemException {
      return _error(410, ErrorCodes.fileGone, 'The sender removed this file.');
    }
    if (file == null) {
      return _error(404, ErrorCodes.fileNotFound, 'This file is not shared.');
    }

    final headers = <String, String>{
      HttpHeaders.contentTypeHeader: file.mimeType,
      HttpHeaders.acceptRangesHeader: 'bytes',
      HttpHeaders.etagHeader: file.etag,
      'content-disposition':
          "attachment; filename*=UTF-8''${Uri.encodeComponent(file.name)}",
    };

    // If-Range: only honour Range when the client still has this version.
    final ifRange = request.headers[HttpHeaders.ifRangeHeader];
    final rangeHeader = (ifRange == null || ifRange == file.etag)
        ? request.headers[HttpHeaders.rangeHeader]
        : null;

    ByteRange? range;
    try {
      range = ByteRange.parse(rangeHeader, file.size);
    } on RangeNotSatisfiable {
      return _error(
        416,
        ErrorCodes.rangeInvalid,
        'Requested range is outside the file.',
        headers: {HttpHeaders.contentRangeHeader: 'bytes */${file.size}'},
      );
    }
    final status = range == null ? 200 : 206;
    final start = range?.start ?? 0;
    final length = range?.length ?? file.size;
    headers[HttpHeaders.contentLengthHeader] = '$length';
    if (range != null) {
      headers[HttpHeaders.contentRangeHeader] =
          'bytes ${range.start}-${range.end}/${file.size}';
    }
    if (request.method == 'HEAD') return Response(status, headers: headers);

    try {
      await slots.acquire();
    } on SlotsFull {
      return _error(
        503,
        ErrorCodes.serverBusy,
        'The sender is busy. Waiting for a free slot…',
        headers: {HttpHeaders.retryAfterHeader: '5'},
        retryAfter: 5,
      );
    } on TimeoutException {
      return _error(
        503,
        ErrorCodes.serverBusy,
        'The sender is busy. Waiting for a free slot…',
        headers: {HttpHeaders.retryAfterHeader: '5'},
        retryAfter: 5,
      );
    }
    if (!sessions.isActive(session)) {
      slots.release(); // kicked or sharing stopped while queued
      return _error(401, ErrorCodes.kicked, 'The sender disconnected you.');
    }

    sessions.downloadStarted(session, file.name);
    final source = File(file.path).openRead(start, start + length);
    final name = file.name;
    return Response(
      status,
      body: _guarded(source, session, () {
        slots.release();
        sessions.downloadEnded(session, name);
      }),
      headers: headers,
    );
  }

  /// Streams [source], stopping early if the session is revoked or the share
  /// ends; [onEnd] runs exactly once however the stream finishes.
  Stream<List<int>> _guarded(
    Stream<List<int>> source,
    ClientSession session,
    void Function() onEnd,
  ) async* {
    try {
      await for (final chunk in source) {
        if (!sessions.isActive(session)) return;
        yield chunk;
      }
    } finally {
      onEnd();
    }
  }

  Future<Response> _hash(Request request, String id) async {
    final SharedFile? file;
    try {
      file = await registry.resolve(id);
    } on FileSystemException {
      return _error(410, ErrorCodes.fileGone, 'The sender removed this file.');
    }
    if (file == null) {
      return _error(404, ErrorCodes.fileNotFound, 'This file is not shared.');
    }
    final etag = file.etag;
    final hash = await registry.hashOf(file);
    return _json(200, {'id': id, 'etag': etag, 'sha256': hash});
  }

  static String _clientIp(Request request) {
    final info = request.context['shelf.io.connection_info'];
    return info is HttpConnectionInfo ? info.remoteAddress.address : 'unknown';
  }

  Middleware _connectionLimit() =>
      (inner) => (request) {
        final total = _server?.connectionsInfo().total ?? 0;
        if (total > maxConnections) {
          return _error(
            503,
            ErrorCodes.serverBusy,
            'The sender is busy. Try again in a moment.',
            headers: {HttpHeaders.retryAfterHeader: '5'},
            retryAfter: 5,
          );
        }
        return inner(request);
      };

  static Middleware _bodyLimit() =>
      (inner) => (request) {
        final length = request.contentLength;
        if (length != null && length > Protocol.maxJsonBody) {
          return _error(
            413,
            ErrorCodes.requestTooLarge,
            'The request is too large.',
          );
        }
        if (length == null && request.method == 'POST') {
          return _error(
            411,
            ErrorCodes.badRequest,
            'The request needs a Content-Length.',
          );
        }
        return inner(request);
      };

  static Middleware _commonHeaders() =>
      (inner) => (request) async {
        final response = await inner(request);
        return response.change(
          headers: {
            Protocol.headerVersion: '${Protocol.version}',
            'cache-control': 'no-store',
          },
        );
      };

  /// Unexpected errors become a JSON 500 without internals (§19).
  static Middleware _errorBoundary() =>
      (inner) => (request) async {
        try {
          return await inner(request);
        } on HijackException {
          rethrow;
        } catch (_) {
          return _error(
            500,
            ErrorCodes.internal,
            'Something went wrong on the sender.',
          );
        }
      };

  static Response _sessionError(SessionError e) => _error(
    e.status,
    e.code,
    e.message,
    retryAfter: e.retryAfter,
    triesLeft: e.triesLeft,
    headers: e.retryAfter != null
        ? {HttpHeaders.retryAfterHeader: '${e.retryAfter}'}
        : null,
  );

  static Response _json(
    int status,
    Object body, {
    Map<String, String>? headers,
  }) => Response(
    status,
    body: jsonEncode(body),
    headers: {
      HttpHeaders.contentTypeHeader: 'application/json; charset=utf-8',
      ...?headers,
    },
  );

  static Response _error(
    int status,
    String code,
    String message, {
    Map<String, String>? headers,
    int? retryAfter,
    int? triesLeft,
  }) => _json(
    status,
    ErrorBody(
      code,
      message,
      retryAfter: retryAfter,
      triesLeft: triesLeft,
    ).toJson(),
    headers: headers,
  );
}
