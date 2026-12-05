import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/features/discovery/advert.dart';
import 'package:lan_share/features/discovery/discovered_peer.dart';
import 'package:lan_share/features/discovery/peer_registry.dart';
import 'package:lan_share/features/discovery/qr_payload.dart';
import 'package:lan_share/features/discovery/reachability.dart';

DiscoveredPeer peer(
  String id, {
  String name = 'Phone',
  List<String> addresses = const ['192.168.1.20'],
  bool sharing = true,
  DiscoverySource source = DiscoverySource.mdns,
  DateTime? at,
  String? fp,
}) => DiscoveredPeer(
  deviceId: id,
  name: name,
  os: 'android',
  addresses: addresses,
  port: 47213,
  fingerprintPrefix: fp,
  sharing: sharing,
  lastSeen: {source: at ?? DateTime(2026, 1, 1, 12)},
);

void main() {
  group('AdvertInfo', () {
    test('TXT round trip', () {
      const a = AdvertInfo(
        deviceId: 'dev-1',
        name: 'Pixel',
        os: 'android',
        port: 47213,
        fingerprintPrefix: 'abcdefghijklmnopqrstuv',
        needsPin: false,
      );
      final b = AdvertInfo.fromTxt(a.toTxt(), name: 'Pixel', port: 47213)!;
      expect(b.deviceId, 'dev-1');
      expect(b.fingerprintPrefix, a.fingerprintPrefix);
      expect(b.sharing, isTrue);
      expect(b.needsPin, isFalse);
    });

    test('rejects broken records', () {
      expect(
        AdvertInfo.fromTxt({'fp': 'x', 'v': '1'}, name: 'n', port: 1),
        isNull,
      );
      expect(
        AdvertInfo.fromTxt(
          {'id': 'a', 'fp': 'x', 'v': '1'},
          name: 'n',
          port: 0,
        ),
        isNull,
      );
      expect(
        AdvertInfo.fromTxt(
          {'id': 'a' * 65, 'fp': 'x', 'v': '1'},
          name: 'n',
          port: 1,
        ),
        isNull,
      );
    });

    test('prefixOf', () {
      expect(AdvertInfo.prefixOf('a' * 43).length, AdvertInfo.prefixLength);
      expect(AdvertInfo.prefixOf('short'), 'short');
    });
  });

  group('QrPayload', () {
    final fp = 'F' * 43;
    final token = 'T' * 22;

    test('round trip', () {
      final q = QrPayload(
        hosts: const ['192.168.1.10', '10.0.0.5'],
        port: 47213,
        fingerprint: fp,
        token: token,
        name: 'Pixel 8',
      );
      final back = QrPayload.tryParse(q.encode())!;
      expect(back.hosts, q.hosts);
      expect(back.port, 47213);
      expect(back.fingerprint, fp);
      expect(back.token, token);
      expect(back.name, 'Pixel 8');
    });

    test('rejects other codes and bad values', () {
      expect(QrPayload.tryParse('https://example.com'), isNull);
      expect(QrPayload.tryParse('hello'), isNull);
      expect(
        QrPayload.tryParse(
          'lanshare://c?v=1&h=192.168.1.10&p=0&fp=$fp&t=$token',
        ),
        isNull,
      );
      expect(
        QrPayload.tryParse('lanshare://c?v=1&h=evil.com&p=1&fp=$fp&t=$token'),
        isNull,
      );
      expect(
        QrPayload.tryParse(
          'lanshare://c?v=1&h=192.168.1.10&p=1&fp=short&t=$token',
        ),
        isNull,
      );
    });

    test('drops non-IPv4 hosts but keeps the rest', () {
      final q = QrPayload.tryParse(
        'lanshare://c?v=1&h=evil.com,192.168.1.10&p=47213&fp=$fp&t=$token',
      )!;
      expect(q.hosts, ['192.168.1.10']);
    });
  });

  group('PeerRegistry', () {
    late DateTime now;
    late PeerRegistry reg;

    setUp(() {
      now = DateTime(2026, 1, 1, 12);
      reg = PeerRegistry(ownDeviceId: 'me', clock: () => now);
    });

    test('ignores itself and merges by device ID', () {
      reg
        ..add(peer('me'))
        ..add(peer('a', fp: 'pre'))
        ..add(peer('a', addresses: ['10.0.0.2'], source: DiscoverySource.udp));
      expect(reg.peers, hasLength(1));
      final a = reg['a']!;
      expect(a.addresses, ['10.0.0.2', '192.168.1.20']);
      expect(a.fingerprintPrefix, 'pre');
      expect(a.lastSeen.keys, containsAll(DiscoverySource.values.take(2)));
    });

    test('sorts sharing first, then by name', () {
      reg
        ..add(peer('1', name: 'zed'))
        ..add(peer('2', name: 'Bob', sharing: false))
        ..add(peer('3', name: 'amy'));
      expect(reg.peers.map((p) => p.name), ['amy', 'zed', 'Bob']);
    });

    test('lost removes only when no source is left', () {
      reg
        ..add(peer('a'))
        ..add(peer('a', source: DiscoverySource.udp));
      reg.lost('a', DiscoverySource.mdns);
      expect(reg['a'], isNotNull);
      reg.lost('a', DiscoverySource.udp);
      expect(reg['a'], isNull);
    });

    test('prune drops stale peers but keeps pinned ones', () {
      reg
        ..add(peer('a'))
        ..add(peer('b'))
        ..pin('b');
      now = now.add(const Duration(seconds: 31));
      reg.prune();
      expect(reg.peers.map((p) => p.deviceId), ['b']);
      reg
        ..unpin('b')
        ..prune();
      expect(reg.peers, isEmpty);
    });

    test('emits changes', () async {
      final events = <int>[];
      final sub = reg.changes.listen((l) => events.add(l.length));
      reg
        ..add(peer('a'))
        ..clear();
      await Future<void>.delayed(Duration.zero);
      expect(events, [1, 0]);
      await sub.cancel();
    });
  });

  group('Reachability', () {
    test('sameSubnet', () {
      expect(Reachability.sameSubnet('192.168.1.5', '192.168.1.9'), isTrue);
      expect(Reachability.sameSubnet('192.168.1.5', '192.168.2.9'), isFalse);
      expect(Reachability.sameSubnet('10.0.3.5', '10.0.9.9'), isTrue);
      expect(Reachability.sameSubnet('10.1.3.5', '10.0.9.9'), isFalse);
      expect(Reachability.sameSubnet('bad', '10.0.9.9'), isFalse);
    });

    NetworkVerdict v(String target, ConnectOutcome o, {bool found = false}) =>
        Reachability.verdict(
          ownAddresses: const ['192.168.1.5'],
          target: target,
          outcome: o,
          wasDiscovered: found,
        );

    test('verdicts', () {
      expect(v('192.168.1.9', ConnectOutcome.ok), NetworkVerdict.ok);
      expect(
        v('192.168.1.9', ConnectOutcome.refused),
        NetworkVerdict.notListening,
      );
      expect(
        v('192.168.1.9', ConnectOutcome.timeout),
        NetworkVerdict.isolationLikely,
      );
      expect(
        v('10.0.0.9', ConnectOutcome.timeout),
        NetworkVerdict.differentNetwork,
      );
      expect(
        v('10.0.0.9', ConnectOutcome.timeout, found: true),
        NetworkVerdict.isolationLikely,
      );
      expect(
        Reachability.verdict(
          ownAddresses: const [],
          target: '192.168.1.9',
          outcome: ConnectOutcome.timeout,
        ),
        NetworkVerdict.noLocalNetwork,
      );
      expect(Reachability.explain(NetworkVerdict.ok), isNull);
      final codes = {
        for (final v in NetworkVerdict.values.skip(1))
          Reachability.explain(v)!.code,
      };
      expect(codes, hasLength(NetworkVerdict.values.length - 1));
    });

    test('broadcastFor', () {
      expect(Reachability.broadcastFor('192.168.43.7'), '192.168.43.255');
      expect(Reachability.broadcastFor('10.42.0.3'), '10.42.255.255');
    });
  });

  group('ConnectOutcome.classify', () {
    SocketException err(int code, [String msg = '']) =>
        SocketException('x', osError: OSError(msg, code));

    test('errno codes', () {
      expect(ConnectOutcome.classify(err(111)), ConnectOutcome.refused);
      expect(ConnectOutcome.classify(err(61)), ConnectOutcome.refused);
      expect(ConnectOutcome.classify(err(10061)), ConnectOutcome.refused);
      expect(ConnectOutcome.classify(err(110)), ConnectOutcome.timeout);
      expect(ConnectOutcome.classify(err(60)), ConnectOutcome.timeout);
      expect(ConnectOutcome.classify(err(113)), ConnectOutcome.timeout);
      expect(ConnectOutcome.classify(err(5)), ConnectOutcome.otherError);
      expect(
        ConnectOutcome.classify(StateError('x')),
        ConnectOutcome.otherError,
      );
    });

    test('falls back to message text', () {
      expect(
        ConnectOutcome.classify(err(0, 'Connection refused')),
        ConnectOutcome.refused,
      );
    });

    test('a real refused connection', () async {
      final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = s.port;
      await s.close();
      try {
        await Socket.connect(InternetAddress.loopbackIPv4, port);
        fail('should not connect');
      } on SocketException catch (e) {
        expect(ConnectOutcome.classify(e), ConnectOutcome.refused);
      }
    });
  });
}
