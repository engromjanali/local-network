import '../../core/errors/app_exception.dart';
import '../../core/network/connect_outcome.dart';

export '../../core/network/connect_outcome.dart';

/// What to tell the user when nobody can be reached (docs/PLAN.md §9.3).
enum NetworkVerdict {
  /// Nothing points to a problem (yet).
  ok,

  /// Devices see each other but can't connect: the network blocks
  /// device-to-device traffic (campus, hotel, public Wi-Fi).
  isolationLikely,

  /// The address isn't on this device's network.
  differentNetwork,

  /// The other device isn't sharing (connection refused).
  notListening,

  /// We aren't on any local network.
  noLocalNetwork,
}

abstract final class Reachability {
  /// Rough "same LAN" test without the netmask: /24 for 192.168.x.x,
  /// /16 for 10.x and 172.16–31.x (covers home routers and the usual
  /// Android / iPhone hotspot ranges).
  static bool sameSubnet(String a, String b) {
    final x = a.split('.'), y = b.split('.');
    if (x.length != 4 || y.length != 4) return false;
    final octets = x[0] == '192' ? 3 : 2;
    for (var i = 0; i < octets; i++) {
      if (x[i] != y[i]) return false;
    }
    return true;
  }

  static NetworkVerdict verdict({
    required List<String> ownAddresses,
    required String target,
    required ConnectOutcome outcome,
    bool wasDiscovered = false,
  }) {
    if (outcome == ConnectOutcome.ok) return NetworkVerdict.ok;
    if (ownAddresses.isEmpty) return NetworkVerdict.noLocalNetwork;
    if (outcome == ConnectOutcome.refused) return NetworkVerdict.notListening;
    final sameNet = ownAddresses.any((a) => sameSubnet(a, target));
    if (!sameNet && !wasDiscovered) return NetworkVerdict.differentNetwork;
    if (outcome == ConnectOutcome.timeout) {
      return NetworkVerdict.isolationLikely;
    }
    return NetworkVerdict.ok;
  }

  /// The verdict as a user-facing error (translated in the UI); null for
  /// [NetworkVerdict.ok].
  static AppException? explain(NetworkVerdict v) => switch (v) {
    NetworkVerdict.ok => null,
    NetworkVerdict.isolationLikely => const AppException(
      AppException.isolationSuspected,
      "This network doesn't let devices talk to each other. "
      'Turn on a hotspot on one phone and connect the other one to it.',
    ),
    NetworkVerdict.differentNetwork => const AppException(
      AppException.differentNetwork,
      "That address isn't on your network. "
      'Make sure both devices are on the same Wi-Fi or hotspot.',
    ),
    NetworkVerdict.notListening => const AppException(
      AppException.peerNotListening,
      "The other device isn't sharing right now. "
      'Ask them to tap Start sharing.',
    ),
    NetworkVerdict.noLocalNetwork => const AppException(
      AppException.noLocalNetwork,
      'Connect to Wi-Fi or turn on hotspot first.',
    ),
  };

  /// Subnet broadcast address guess for UDP discovery (same rule as
  /// [sameSubnet]).
  static String broadcastFor(String address) {
    final o = address.split('.');
    return o[0] == '192'
        ? '${o[0]}.${o[1]}.${o[2]}.255'
        : '${o[0]}.${o[1]}.255.255';
  }
}
