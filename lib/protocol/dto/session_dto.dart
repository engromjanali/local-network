/// Body of `POST /v1/session`.
class SessionRequest {
  const SessionRequest.pin(String pin, {required this.client})
    : method = 'pin',
      secret = pin;

  const SessionRequest.qr(String token, {required this.client})
    : method = 'qr',
      secret = token;

  const SessionRequest._(this.method, this.secret, this.client);

  final String method;
  final String? secret;
  final ClientInfo client;

  Map<String, Object?> toJson() => {
    'method': method,
    if (method == 'pin') 'pin': secret,
    if (method == 'qr') 'token': secret,
    'client': client.toJson(),
  };

  /// Returns null when the body is not a valid request.
  static SessionRequest? tryParse(Object? json) {
    if (json is! Map) return null;
    final method = json['method'];
    final client = ClientInfo.tryParse(json['client']);
    if (method is! String || client == null) return null;
    final secret = switch (method) {
      'pin' => json['pin'],
      'qr' => json['token'],
      _ => null,
    };
    return SessionRequest._(method, secret is String ? secret : null, client);
  }
}

class ClientInfo {
  const ClientInfo({
    required this.deviceId,
    required this.name,
    required this.os,
  });

  final String deviceId;
  final String name;
  final String os;

  Map<String, Object?> toJson() => {
    'deviceId': deviceId,
    'name': name,
    'os': os,
  };

  static ClientInfo? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = json['deviceId'];
    if (id is! String) return null;
    final name = json['name'];
    final os = json['os'];
    return ClientInfo(
      deviceId: id,
      name: name is String ? name : 'Unknown device',
      os: os is String ? os : 'unknown',
    );
  }
}

/// `201` response of `POST /v1/session`.
class SessionGrant {
  const SessionGrant({
    required this.token,
    required this.expiresAt,
    required this.permissions,
  });

  final String token;
  final DateTime expiresAt;
  final List<String> permissions;

  Map<String, Object?> toJson() => {
    'token': token,
    'expiresAt': expiresAt.toUtc().toIso8601String(),
    'permissions': permissions,
  };

  factory SessionGrant.fromJson(Map<String, Object?> json) => SessionGrant(
    token: json['token'] as String,
    expiresAt:
        DateTime.tryParse(json['expiresAt'] as String? ?? '') ?? DateTime.now(),
    permissions:
        (json['permissions'] as List?)?.whereType<String>().toList() ??
        const [],
  );
}
