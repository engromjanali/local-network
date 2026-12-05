import 'dart:async';

import 'package:lan_share/features/discovery/advert.dart';
import 'package:lan_share/features/discovery/discovered_peer.dart';
import 'package:lan_share/features/discovery/mdns.dart';

class FakeBrowser implements MdnsBrowser {
  final sightingsCtl = StreamController<DiscoveredPeer>.broadcast();
  final lossesCtl = StreamController<String>.broadcast();
  int starts = 0, stops = 0;
  bool fail = false;

  @override
  Stream<DiscoveredPeer> get sightings => sightingsCtl.stream;
  @override
  Stream<String> get losses => lossesCtl.stream;
  @override
  Future<void> start() async {
    starts++;
    if (fail) throw StateError('no mDNS here');
  }

  @override
  Future<void> stop() async => stops++;
}

class FakeAdvertiser implements MdnsAdvertiser {
  final adverts = <AdvertInfo>[];
  int withdrawals = 0;
  bool fail = false;

  @override
  Future<void> advertise(AdvertInfo info) async {
    if (fail) throw StateError('no mDNS here');
    adverts.add(info);
  }

  @override
  Future<void> withdraw() async => withdrawals++;
}
