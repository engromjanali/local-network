import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/features/hosting/session/session_manager.dart';

void main() {
  late DateTime now;
  late SessionManager sessions;

  setUp(() {
    now = DateTime(2026, 12, 5, 10);
    sessions = SessionManager(clock: () => now)..startShare();
  });

  String open({String? pin, String ip = '10.0.0.2', String device = 'dev-1'}) =>
      sessions.openSession(
        method: 'pin',
        secret: pin ?? sessions.pin,
        deviceId: device,
        name: 'Phone',
        os: 'android',
        clientIp: ip,
      );

  Matcher code(String c) =>
      throwsA(isA<SessionError>().having((e) => e.code, 'code', c));

  test('PIN is 6 digits and a correct PIN gives a working token', () {
    expect(sessions.pin, matches(RegExp(r'^\d{6}$')));
    final token = open();
    final session = sessions.authenticate('Bearer $token', 'dev-1');
    expect(session.name, 'Phone');
    expect(sessions.sessions, hasLength(1));
  });

  test('wrong PIN counts down, then locks the IP for 60 s', () {
    final wrong = sessions.pin == '000000' ? '111111' : '000000';
    for (var left = 4; left >= 1; left--) {
      expect(
        () => open(pin: wrong),
        throwsA(
          isA<SessionError>().having(
            (e) => e.message,
            'message',
            contains('$left'),
          ),
        ),
      );
    }
    expect(() => open(pin: wrong), code('PIN_INVALID'));
    // Locked even with the right PIN.
    expect(() => open(), code('TOO_MANY_ATTEMPTS'));
    // Another IP is not affected.
    expect(open(ip: '10.0.0.3'), isNotEmpty);
    now = now.add(const Duration(seconds: 61));
    expect(open(), isNotEmpty);
  });

  test(
    '20 wrong PINs per share lock the PIN until the host makes a new one',
    () {
      final wrong = sessions.pin == '000000' ? '111111' : '000000';
      for (var i = 0; i < 20; i++) {
        expect(() => open(pin: wrong, ip: '10.0.1.$i'), code('PIN_INVALID'));
      }
      expect(sessions.pinLocked, isTrue);
      expect(() => open(ip: '10.0.2.1'), code('TOO_MANY_ATTEMPTS'));
      sessions.newPin();
      expect(open(ip: '10.0.2.1'), isNotEmpty);
    },
  );

  test('token is bound to the device ID', () {
    final token = open();
    expect(
      () => sessions.authenticate('Bearer $token', 'other-device'),
      code('UNAUTHORIZED'),
    );
  });

  test('missing or malformed tokens are refused', () {
    expect(() => sessions.authenticate(null, 'dev-1'), code('UNAUTHORIZED'));
    expect(
      () => sessions.authenticate('Basic abc', 'dev-1'),
      code('UNAUTHORIZED'),
    );
    expect(
      () => sessions.authenticate('Bearer ${'x' * 40}', 'dev-1'),
      code('UNAUTHORIZED'),
    );
  });

  test('kicked receivers get KICKED', () {
    final token = open();
    final id = sessions.authenticate('Bearer $token', 'dev-1').id;
    sessions.revoke(id);
    expect(
      () => sessions.authenticate('Bearer $token', 'dev-1'),
      code('KICKED'),
    );
  });

  test('tokens expire', () {
    final token = open();
    now = now.add(const Duration(hours: 12, seconds: 1));
    expect(
      () => sessions.authenticate('Bearer $token', 'dev-1'),
      code('TOKEN_EXPIRED'),
    );
  });

  test('stopping the share ends every session; a new share has a new PIN and QR token', () {
    final token = open();
    final oldQr = sessions.qrToken;
    sessions.endShare();
    expect(
      () => sessions.authenticate('Bearer $token', 'dev-1'),
      code('NOT_SHARING'),
    );
    sessions.startShare();
    expect(sessions.qrToken, isNot(oldQr));
    expect(
      () => sessions.authenticate('Bearer $token', 'dev-1'),
      code('UNAUTHORIZED'),
    );
  });

  test('QR token works for many receivers; a wrong one is refused', () {
    final qr = sessions.qrToken!;
    for (final device in ['a', 'b', 'c']) {
      expect(
        sessions.openSession(
          method: 'qr',
          secret: qr,
          deviceId: device,
          name: device,
          os: 'ios',
          clientIp: '10.0.0.9',
        ),
        isNotEmpty,
      );
    }
    expect(
      () => sessions.openSession(
        method: 'qr',
        secret: 'nope',
        deviceId: 'd',
        name: 'd',
        os: 'ios',
        clientIp: '10.0.0.9',
      ),
      code('QR_TOKEN_INVALID'),
    );
  });

  test('device names are cleaned and capped', () {
    final token = sessions.openSession(
      method: 'pin',
      secret: sessions.pin,
      deviceId: 'd',
      name: '\u0000${'x' * 80}',
      os: 'android',
      clientIp: 'ip',
    );
    final s = sessions.authenticate('Bearer $token', 'd');
    expect(s.name, hasLength(40));
    expect(s.name.contains('\u0000'), isFalse);
  });

  test('unknown method and not sharing', () {
    expect(
      () => sessions.openSession(
        method: 'magic',
        secret: 'x',
        deviceId: 'd',
        name: 'd',
        os: 'x',
        clientIp: 'ip',
      ),
      code('BAD_REQUEST'),
    );
    sessions.endShare();
    expect(() => open(), code('NOT_SHARING'));
  });
}
