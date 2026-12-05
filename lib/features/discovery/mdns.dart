import 'dart:async';
import 'dart:io';

import 'package:bonsoir/bonsoir.dart';

import '../../protocol/constants.dart';
import 'advert.dart';
import 'discovered_peer.dart';

/// mDNS browsing, behind an interface so tests and unsupported platforms can
/// swap it out.
abstract interface class MdnsBrowser {
  /// Resolved LanShare devices.
  Stream<DiscoveredPeer> get sightings;

  /// Device IDs whose service went away.
  Stream<String> get losses;
  Future<void> start();
  Future<void> stop();
}

abstract interface class MdnsAdvertiser {
  Future<void> advertise(AdvertInfo info);
  Future<void> withdraw();
}

/// [MdnsBrowser] on Bonsoir (NSD on Android, Bonjour on Apple). Bonsoir holds
/// the Android multicast lock while browsing.
class BonsoirBrowser implements MdnsBrowser {
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _sub;
  final _sightings = StreamController<DiscoveredPeer>.broadcast();
  final _losses = StreamController<String>.broadcast();
  final _idByName = <String, String>{};

  @override
  Stream<DiscoveredPeer> get sightings => _sightings.stream;

  @override
  Stream<String> get losses => _losses.stream;

  @override
  Future<void> start() async {
    if (_discovery != null) return;
    final discovery = BonsoirDiscovery(
      type: Protocol.serviceType,
      printLogs: false,
    );
    _discovery = discovery;
    await discovery.initialize();
    _sub = discovery.eventStream?.listen((event) {
      switch (event) {
        case BonsoirDiscoveryServiceFoundEvent(:final service):
          discovery.serviceResolver.resolveService(service);
        case BonsoirDiscoveryServiceResolvedEvent(:final service):
        case BonsoirDiscoveryServiceUpdatedEvent(:final service):
          _onResolved(service);
        case BonsoirDiscoveryServiceLostEvent(:final service):
          final id = _idByName.remove(service.name) ?? service.attributes['id'];
          if (id != null) _losses.add(id);
        default:
          break;
      }
    });
    await discovery.start();
  }

  void _onResolved(BonsoirService service) {
    final advert = AdvertInfo.fromTxt(
      service.attributes,
      name: service.name,
      port: service.port,
    );
    if (advert == null) return;
    final ipv4 = service.hostAddresses.where(
      (a) => InternetAddress.tryParse(a)?.type == InternetAddressType.IPv4,
    );
    if (ipv4.isEmpty) return;
    _idByName[service.name] = advert.deviceId;
    _sightings.add(
      DiscoveredPeer(
        deviceId: advert.deviceId,
        name: advert.name,
        os: advert.os,
        addresses: ipv4.toList(),
        port: advert.port,
        fingerprintPrefix: advert.fingerprintPrefix,
        sharing: advert.sharing,
        needsPin: advert.needsPin,
        lastSeen: {DiscoverySource.mdns: DateTime.now()},
      ),
    );
  }

  @override
  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    final discovery = _discovery;
    _discovery = null;
    await discovery?.stop();
  }
}

/// [MdnsAdvertiser] on Bonsoir.
class BonsoirAdvertiser implements MdnsAdvertiser {
  BonsoirBroadcast? _broadcast;

  @override
  Future<void> advertise(AdvertInfo info) async {
    await withdraw();
    final broadcast = BonsoirBroadcast(
      printLogs: false,
      service: BonsoirService(
        name: info.name,
        type: Protocol.serviceType,
        port: info.port,
        attributes: info.toTxt(),
      ),
    );
    _broadcast = broadcast;
    await broadcast.initialize();
    await broadcast.start();
  }

  @override
  Future<void> withdraw() async {
    final broadcast = _broadcast;
    _broadcast = null;
    await broadcast?.stop();
  }
}
