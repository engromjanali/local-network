import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../../protocol/constants.dart';
import 'advert.dart';
import 'discovered_peer.dart';

/// UDP fallback discovery for networks where mDNS fails (docs/PLAN.md §10.2).
/// Not used on iOS: raw broadcast needs an Apple-approved entitlement.
///
/// Receivers send `discover` to the subnet broadcast address; sharing devices
/// answer with a unicast `announce`. Announcements are only hints: trust comes
/// from the TLS fingerprint when connecting.
class UdpDiscovery {
  UdpDiscovery({
    required this.ownDeviceId,
    this.port = Protocol.udpDiscoveryPort,
    int? bindPort,
    this.bindAddress,
    Random? random,
  }) : bindPort = bindPort ?? port,
       _random = random ?? Random.secure();

  final String ownDeviceId;

  /// Port `discover` requests are sent to (where sharing devices listen).
  final int port;

  /// Port this device listens on; the well-known [port] by default.
  final int bindPort;

  /// Defaults to any IPv4 address.
  final InternetAddress? bindAddress;
  final Random _random;

  RawDatagramSocket? _socket;
  AdvertInfo? _advert;
  final _sightings = StreamController<DiscoveredPeer>.broadcast();
  final _replies = <String, List<DateTime>>{};
  final _seenNonces = <String>{};
  String? _lastNonce;

  static const _maxPacket = 1024;

  /// Peers that answered our `discover`.
  Stream<DiscoveredPeer> get sightings => _sightings.stream;

  bool get isRunning => _socket != null;

  /// The port actually bound (useful when [bindPort] is 0).
  int? get boundPort => _socket?.port;

  Future<void> start() async {
    if (_socket != null) return;
    final socket = await RawDatagramSocket.bind(
      bindAddress ?? InternetAddress.anyIPv4,
      bindPort,
      reuseAddress: true,
      reusePort: !Platform.isWindows && !Platform.isAndroid,
    );
    socket.broadcastEnabled = true;
    socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final datagram = socket.receive();
      if (datagram != null) _handle(datagram);
    });
    _socket = socket;
  }

  /// Answer `discover` requests with this advert (null: stay quiet).
  set advert(AdvertInfo? info) => _advert = info;

  /// Sends a `discover` burst to [targets] (broadcast addresses).
  Future<void> discover(
    List<InternetAddress> targets, {
    int repeats = 3,
    Duration gap = const Duration(milliseconds: 500),
  }) async {
    final socket = _socket;
    if (socket == null) return;
    final nonce = base64Url.encode(
      List<int>.generate(8, (_) => _random.nextInt(256)),
    );
    _lastNonce = nonce;
    final packet = utf8.encode(
      jsonEncode({
        't': 'discover',
        'v': Protocol.version,
        'id': ownDeviceId,
        'nonce': nonce,
      }),
    );
    for (var i = 0; i < repeats; i++) {
      for (final target in targets) {
        try {
          socket.send(packet, target, port);
        } on SocketException {
          // Unreachable broadcast address on this network: skip it.
        }
      }
      if (i < repeats - 1) await Future<void>.delayed(gap);
    }
  }

  void _handle(Datagram d) {
    if (d.data.length > _maxPacket) return;
    Map<String, Object?> msg;
    try {
      final json = jsonDecode(utf8.decode(d.data));
      if (json is! Map) return;
      msg = json.cast();
    } on FormatException {
      return;
    }
    if (msg['id'] == ownDeviceId || msg['v'] != Protocol.version) return;
    switch (msg['t']) {
      case 'discover':
        _answer(d.address, d.port, msg['nonce']);
      case 'announce':
        _onAnnounce(d.address, msg);
    }
  }

  /// Replies to the sender's own port, so it works whatever port it used.
  void _answer(InternetAddress from, int fromPort, Object? nonce) {
    final advert = _advert;
    final socket = _socket;
    if (advert == null ||
        socket == null ||
        nonce is! String ||
        nonce.length > 32) {
      return;
    }
    // At most 5 replies per second per sender.
    final now = DateTime.now();
    final recent = (_replies[from.address] ??= [])
      ..removeWhere((t) => now.difference(t) > const Duration(seconds: 1));
    if (recent.length >= 5) return;
    recent.add(now);
    final reply = jsonEncode({
      't': 'announce',
      'v': Protocol.version,
      'id': advert.deviceId,
      'name': advert.name,
      'port': advert.port,
      'fp': advert.fingerprintPrefix,
      'os': advert.os,
      's': advert.sharing ? 1 : 0,
      'pin': advert.needsPin ? 1 : 0,
      'nonce': nonce,
    });
    socket.send(utf8.encode(reply), from, fromPort);
  }

  void _onAnnounce(InternetAddress from, Map<String, Object?> msg) {
    final id = msg['id'];
    final nonce = msg['nonce'];
    final port = msg['port'];
    final fp = msg['fp'];
    if (id is! String || id.isEmpty || id.length > 64) return;
    if (port is! int || port <= 0 || port > 65535 || fp is! String) return;
    if (nonce != _lastNonce) return; // only answers to our own request
    if (!_seenNonces.add('$id/$nonce/${from.address}')) return; // duplicate
    if (_seenNonces.length > 500) _seenNonces.clear();
    final name = msg['name'];
    _sightings.add(
      DiscoveredPeer(
        deviceId: id,
        name: name is String && name.trim().isNotEmpty
            ? (name.length > 40 ? name.substring(0, 40) : name)
            : 'Unknown device',
        os: msg['os'] is String ? msg['os'] as String : 'unknown',
        addresses: [from.address],
        port: port,
        fingerprintPrefix: fp,
        sharing: msg['s'] != 0,
        needsPin: msg['pin'] != 0,
        lastSeen: {DiscoverySource.udp: DateTime.now()},
      ),
    );
  }

  void stop() {
    _socket?.close();
    _socket = null;
  }

  Future<void> dispose() async {
    stop();
    await _sightings.close();
  }
}
