import 'dart:async';

import '../../core/errors/app_exception.dart';
import '../../core/network/connect_outcome.dart';
import '../../protocol/dto/device_info.dart';
import 'peer_client.dart';

/// A verified connection to one address of a peer.
class PeerConnection {
  const PeerConnection(this.client, this.info, this.host);

  final PeerClient client;
  final DeviceInfo info;
  final String host;
}

/// Tries every address of a peer at once and keeps the first that completes
/// the TLS handshake and `/v1/info` (docs/PLAN.md §9.1).
class PeerConnector {
  const PeerConnector({
    required this.localDeviceId,
    this.timeout = const Duration(seconds: 5),
  });

  final String localDeviceId;
  final Duration timeout;

  Future<PeerConnection> connect({
    required List<String> hosts,
    required int port,
    String? fingerprint,
    String? fingerprintPrefix,
    String? expectedDeviceId,
  }) async {
    if (hosts.isEmpty) {
      throw const AppException(
        AppException.peerUnreachable,
        'No address to connect to.',
      );
    }
    final clients = [
      for (final h in hosts)
        PeerClient(
          host: h,
          port: port,
          localDeviceId: localDeviceId,
          expectedFingerprint: fingerprint,
          expectedFingerprintPrefix: fingerprintPrefix,
          connectTimeout: timeout,
        ),
    ];
    final winner = Completer<PeerConnection>();
    final errors = <AppException>[];
    var pending = clients.length;

    for (final c in clients) {
      unawaited(
        c
            .info()
            .then((info) {
              if (expectedDeviceId != null &&
                  info.deviceId != expectedDeviceId) {
                throw const AppException(
                  AppException.fingerprintMismatch,
                  "This isn't the device you picked. Refresh the list and try again.",
                );
              }
              if (winner.isCompleted) {
                c.close();
              } else {
                winner.complete(PeerConnection(c, info, c.host));
              }
            })
            .catchError((Object e) {
              c.close();
              errors.add(
                e is AppException
                    ? e
                    : const AppException(
                        AppException.peerUnreachable,
                        "Can't reach that device.",
                      ),
              );
            })
            .whenComplete(() {
              pending--;
              if (pending == 0 && !winner.isCompleted) {
                winner.completeError(_best(errors));
              }
            }),
      );
    }
    return winner.future;
  }

  /// The most useful error to show: a security problem first, then a
  /// timeout (suggests network isolation), then the rest.
  static AppException _best(List<AppException> errors) {
    AppException? pick(bool Function(AppException) test) =>
        errors.where(test).firstOrNull;
    return pick((e) => e.code == AppException.fingerprintMismatch) ??
        pick((e) => e.code == AppException.versionUnsupported) ??
        pick((e) => e.outcome == ConnectOutcome.timeout) ??
        pick((e) => e.outcome == ConnectOutcome.refused) ??
        errors.first;
  }
}
