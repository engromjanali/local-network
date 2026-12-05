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
import 'shared_file_registry.dart';

/// HTTPS server exposing the shared files (protocol v1, docs/PLAN.md §12).
///
/// Phase 1: no session auth yet. Only files in [registry] are reachable, by
/// opaque ID. PIN/QR sessions arrive in Phase 2.
class LocalServer {
  LocalServer({
    required this.identity,
    required this.registry,
    required this.deviceName,
    required this.os,
    this.appVersion = '0.1.0',
  });

  final DeviceIdentity identity;
  final SharedFileRegistry registry;
  final String deviceName;
  final String os;
  final String appVersion;

  HttpServer? _server;

  bool get isRunning => _server != null;
  int? get port => _server?.port;

  /// Binds on all IPv4 interfaces. Tries [port] first, then any free port.
  Future<int> start({
    int port = Protocol.preferredPort,
    InternetAddress? address,
  }) async {
    if (_server != null) return _server!.port;
    final bindAddress = address ?? InternetAddress.anyIPv4;
    final handler = const Pipeline()
        .addMiddleware(_errorBoundary())
        .addMiddleware(_commonHeaders())
        .addHandler(_router().call);
    final context = identity.serverContext();
    HttpServer server;
    try {
      server = await shelf_io.serve(
        handler,
        bindAddress,
        port,
        securityContext: context,
      );
    } on SocketException {
      server = await shelf_io.serve(
        handler,
        bindAddress,
        0,
        securityContext: context,
      );
    }
    server
      ..autoCompress = false
      ..idleTimeout = const Duration(seconds: 30);
    _server = server;
    return server.port;
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    await server?.close(force: true);
  }

  Router _router() =>
      Router(
          notFoundHandler: (_) =>
              _error(404, ErrorCodes.badRequest, 'Unknown endpoint.'),
        )
        ..get(Protocol.pathInfo, _info)
        ..get(Protocol.pathFiles, _list)
        ..get('${Protocol.pathFiles}/<id>', _download)
        ..get('${Protocol.pathFiles}/<id>/hash', _hash);

  Response _info(Request request) => _json(
    200,
    DeviceInfo(
      deviceId: identity.deviceId,
      name: deviceName,
      os: os,
      appVersion: appVersion,
      fingerprint: identity.fingerprint,
      sharing: !registry.isEmpty,
    ).toJson(),
  );

  Future<Response> _list(Request request) async {
    final files = await registry.refreshAll();
    return _json(200, {
      'files': [for (final f in files) f.toEntry().toJson()],
    });
  }

  Future<Response> _download(Request request, String id) async {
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

    final source = File(file.path);
    if (range == null) {
      return Response.ok(
        request.method == 'HEAD' ? null : source.openRead(),
        headers: {...headers, HttpHeaders.contentLengthHeader: '${file.size}'},
      );
    }
    return Response(
      206,
      body: request.method == 'HEAD'
          ? null
          : source.openRead(range.start, range.end + 1),
      headers: {
        ...headers,
        HttpHeaders.contentLengthHeader: '${range.length}',
        HttpHeaders.contentRangeHeader:
            'bytes ${range.start}-${range.end}/${file.size}',
      },
    );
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
  }) => _json(status, ErrorBody(code, message).toJson(), headers: headers);
}
