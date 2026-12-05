import 'dart:async';
import 'dart:io';

/// TCP proxy between a client and the HTTPS server that can break
/// connections. TLS passes through untouched.
class FaultProxy {
  FaultProxy._(this._server, this.targetPort) {
    _server.listen(_handle);
  }

  /// Socket errors are reported in the zone the sockets were made in; broken
  /// pipes on cut connections are expected, so that zone ignores them.
  static Future<FaultProxy> start(int targetPort) {
    final result = Completer<FaultProxy>();
    runZonedGuarded(() async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      result.complete(FaultProxy._(server, targetPort));
    }, (_, _) {});
    return result.future;
  }

  final ServerSocket _server;
  final int targetPort;

  /// Cut a connection once this many bytes went server -> client (null: never).
  int? cutAfterBytes;

  /// Only cut the first N connections that reach [cutAfterBytes] (null: all).
  int? cutCount;

  /// Refuse every new connection (simulates the sender leaving the network).
  bool refuse = false;

  int bytesToClient = 0;
  int cuts = 0;
  final _open = <Socket>{};

  int get port => _server.port;

  Future<void> _handle(Socket client) async {
    if (refuse) {
      client.destroy();
      return;
    }
    final Socket upstream;
    try {
      upstream = await Socket.connect(InternetAddress.loopbackIPv4, targetPort);
    } on SocketException {
      client.destroy();
      return;
    }
    _open
      ..add(client)
      ..add(upstream);
    var sent = 0;
    var cut = false;
    void close() {
      client.destroy();
      upstream.destroy();
      _open
        ..remove(client)
        ..remove(upstream);
    }

    client.listen(
      upstream.add,
      onDone: close,
      onError: (_) => close(),
      cancelOnError: true,
    );
    upstream.listen(
      (data) {
        if (cut) return;
        final limit = cutAfterBytes;
        if (limit != null &&
            sent + data.length > limit &&
            (cutCount == null || cuts < cutCount!)) {
          cut = true;
          cuts++;
          final allowed = limit - sent;
          if (allowed > 0) _write(client, data.sublist(0, allowed));
          bytesToClient += allowed > 0 ? allowed : 0;
          close();
          return;
        }
        sent += data.length;
        bytesToClient += data.length;
        _write(client, data);
      },
      onDone: close,
      onError: (_) => close(),
      cancelOnError: true,
    );
  }

  static void _write(Socket socket, List<int> data) {
    try {
      socket.add(data);
    } on Object {
      socket.destroy(); // other side already gone
    }
  }

  Future<void> close() async {
    for (final s in _open.toList()) {
      s.destroy();
    }
    await _server.close();
  }
}
