/// Wire-level constants for LanShare protocol v1.
///
/// Shared by the server and the client: change them only together with a
/// protocol version bump (see docs/PLAN.md §12.3).
abstract final class Protocol {
  static const name = 'lanshare';
  static const version = 1;
  static const minVersion = 1;

  /// Preferred TCP port for the HTTPS server; the OS picks another if busy.
  static const preferredPort = 47213;

  /// mDNS / DNS-SD service type (must match NSBonjourServices on iOS).
  static const serviceType = '_lanshare._tcp';

  /// UDP port for the discovery fallback (Android / desktop only).
  static const udpDiscoveryPort = 47214;

  static const pathInfo = '/v1/info';
  static const pathFiles = '/v1/files';
  static const pathSession = '/v1/session';

  /// Largest JSON request body the host accepts.
  static const maxJsonBody = 16 * 1024;

  static const headerVersion = 'x-lanshare-version';
  static const headerDevice = 'x-lanshare-device';
}
