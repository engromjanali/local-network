import 'dart:io';

/// Why a connection attempt failed, as far as the socket can tell.
enum ConnectOutcome {
  ok,

  /// No answer at all: typical when the network blocks device-to-device
  /// traffic, or the address is on another network.
  timeout,

  /// The device answered "nothing here": it isn't sharing.
  refused,
  otherError;

  /// Classifies a socket-level error.
  static ConnectOutcome classify(Object error) {
    if (error is SocketException) {
      final code = error.osError?.errorCode;
      final text = '${error.message} ${error.osError?.message ?? ''}'
          .toLowerCase();
      // ECONNREFUSED: 111 Linux/Android, 61 macOS/iOS, 10061 Windows.
      if (code == 111 ||
          code == 61 ||
          code == 10061 ||
          text.contains('refused')) {
        return refused;
      }
      // ETIMEDOUT: 110 Linux/Android, 60 macOS/iOS, 10060 Windows.
      if (code == 110 ||
          code == 60 ||
          code == 10060 ||
          text.contains('timed out')) {
        return timeout;
      }
      // EHOSTUNREACH / ENETUNREACH often mean "not on this network".
      if (code == 113 || code == 65 || code == 101 || code == 51) {
        return timeout;
      }
      return otherError;
    }
    return otherError;
  }
}
