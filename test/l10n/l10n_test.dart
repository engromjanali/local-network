import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/core/errors/app_exception.dart';
import 'package:lan_share/l10n/l10n.dart';
import 'package:lan_share/protocol/dto/error_body.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final bn = lookupAppLocalizations(const Locale('bn'));

  Map<String, Object?> arb(String name) =>
      (jsonDecode(File('lib/l10n/$name').readAsStringSync()) as Map).cast();

  test('Bangla has every English string', () {
    final keys = arb('app_en.arb').keys.where((k) => !k.startsWith('@'));
    final bnKeys = arb('app_bn.arb').keys.toSet();
    expect(keys.where((k) => !bnKeys.contains(k)), isEmpty);
  });

  /// Codes the app can show; each must have its own text (not the English
  /// fallback).
  const codes = [
    AppException.invalidAddress,
    AppException.notQrCode,
    AppException.pinFormat,
    AppException.noLocalNetwork,
    AppException.isolationSuspected,
    AppException.differentNetwork,
    AppException.peerNotListening,
    AppException.noFilesToShare,
    AppException.addFilesFailed,
    AppException.startSharingFailed,
    AppException.peerUnreachable,
    AppException.fingerprintMismatch,
    AppException.versionUnsupported,
    AppException.fileChanged,
    AppException.verifyFailed,
    AppException.insufficientStorage,
    AppException.interrupted,
    AppException.cancelled,
    AppException.badResponse,
    ErrorCodes.unauthorized,
    ErrorCodes.tokenExpired,
    ErrorCodes.qrTokenInvalid,
    ErrorCodes.tooManyAttempts,
    ErrorCodes.kicked,
    ErrorCodes.serverBusy,
    ErrorCodes.notSharing,
    ErrorCodes.fileNotFound,
    ErrorCodes.fileGone,
    ErrorCodes.internal,
  ];

  test('every known code is translated', () {
    for (final code in codes) {
      const fallback = '<fallback>';
      expect(en.describe(AppException(code, fallback)), isNot(fallback));
      expect(bn.describe(AppException(code, fallback)), isNot(fallback));
    }
  });

  test('arguments reach the message', () {
    expect(
      en.describe(
        const AppException(
          AppException.peerNotSharing,
          'x',
          args: {'name': 'Pixel 8'},
        ),
      ),
      "Pixel 8 isn't sharing right now.",
    );
    expect(
      en.describe(
        const AppException(ErrorCodes.pinInvalid, 'x', args: {'triesLeft': 1}),
      ),
      'Wrong PIN. 1 try left.',
    );
    expect(
      en.describe(
        const AppException(ErrorCodes.pinInvalid, 'x', args: {'triesLeft': 3}),
      ),
      'Wrong PIN. 3 tries left.',
    );
    expect(
      en.describe(
        const AppException(ErrorCodes.pinInvalid, 'x', retryAfter: 60),
      ),
      'Wrong PIN. Try again in 60 s.',
    );
    expect(
      en.describe(
        const AppException(ErrorCodes.tooManyAttempts, 'x', retryAfter: 9),
      ),
      'Too many tries. Try again in 9 s.',
    );
    expect(
      en.describe(
        const AppException(
          AppException.peerUnreachable,
          'x',
          args: {'address': '10.0.0.2:47213'},
        ),
      ),
      contains('10.0.0.2:47213'),
    );
  });

  test('unknown codes fall back to the sender message', () {
    expect(
      en.describe(const AppException('SOMETHING_NEW', 'From the future.')),
      'From the future.',
    );
  });

  test('durations', () {
    expect(en.duration(45), '45 s');
    expect(en.duration(180), '3 min');
    expect(en.duration(3900), '1 h 5 min');
  });
}
