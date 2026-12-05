import '../../protocol/constants.dart';

/// Everything a receiver needs to connect, in one QR code
/// (docs/PLAN.md §10.3):
/// `lanshare://c?v=1&h=192.168.1.10,10.0.0.5&p=47213&fp=<fingerprint>&t=<token>&n=Pixel%208`
///
/// The token is the share's QR token: valid only while that share lasts.
class QrPayload {
  const QrPayload({
    required this.hosts,
    required this.port,
    required this.fingerprint,
    required this.token,
    required this.name,
    this.version = Protocol.version,
  });

  static const scheme = 'lanshare';

  final List<String> hosts;
  final int port;
  final String fingerprint;
  final String token;
  final String name;
  final int version;

  String encode() => Uri(
    scheme: scheme,
    host: 'c',
    queryParameters: {
      'v': '$version',
      'h': hosts.join(','),
      'p': '$port',
      'fp': fingerprint,
      't': token,
      'n': name,
    },
  ).toString();

  /// Null if [raw] is not a LanShare QR code or is malformed.
  static QrPayload? tryParse(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme != scheme || uri.host != 'c') return null;
    final q = uri.queryParameters;
    final version = int.tryParse(q['v'] ?? '');
    final port = int.tryParse(q['p'] ?? '');
    final hosts = (q['h'] ?? '')
        .split(',')
        .map((h) => h.trim())
        .where((h) => RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(h))
        .toList();
    final fp = q['fp'] ?? '';
    final token = q['t'] ?? '';
    if (version == null || port == null || port <= 0 || port > 65535) {
      return null;
    }
    if (hosts.isEmpty || fp.length < 40 || token.length < 16) return null;
    return QrPayload(
      hosts: hosts,
      port: port,
      fingerprint: fp,
      token: token,
      name: (q['n'] ?? 'Device').trim(),
      version: version,
    );
  }
}
