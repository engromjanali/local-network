import 'package:material_ui/material_ui.dart';

import '../core/errors/app_exception.dart';
import '../shared/widgets/file_kind.dart';
import '../protocol/dto/error_body.dart';
import 'gen/app_localizations.dart';

export 'gen/app_localizations.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

extension Describe on AppLocalizations {
  /// User-facing text for an error or notice (docs/PLAN.md §19). Unknown
  /// codes (e.g. from a newer sender) fall back to the English message.
  String describe(AppException e) {
    int? intArg(String key) => e.args[key] as int?;
    String? strArg(String key) => e.args[key] as String?;
    return switch (e.code) {
      AppException.invalidAddress => errInvalidAddress,
      AppException.notQrCode => errNotQrCode,
      AppException.peerNotSharing => errPeerNotSharing(strArg('name') ?? '?'),
      AppException.pinFormat => errPinFormat,
      AppException.noLocalNetwork => errNoLan,
      AppException.isolationSuspected => errIsolation,
      AppException.differentNetwork => errDifferentNetwork,
      AppException.peerNotListening => errNotListening,
      AppException.noFilesToShare => errNoFiles,
      AppException.addFilesFailed => errAddFiles,
      AppException.startSharingFailed => errStartSharing,
      AppException.sharingAutoStopped => errAutoStopped(intArg('minutes') ?? 0),
      AppException.peerUnreachable => switch (strArg('address')) {
        final a? => errUnreachableAt(a),
        null => errUnreachable,
      },
      AppException.fingerprintMismatch => errFingerprint,
      AppException.versionUnsupported => errVersion,
      AppException.fileChanged => errFileChanged,
      AppException.verifyFailed => errVerifyFailed,
      AppException.insufficientStorage => errStorage,
      AppException.interrupted => errInterrupted,
      AppException.cancelled => statusCancelled,
      AppException.badResponse => errBadResponse,
      ErrorCodes.unauthorized || ErrorCodes.tokenExpired => errSessionEnded,
      ErrorCodes.pinInvalid => switch ((intArg('triesLeft'), e.retryAfter)) {
        (final n?, _) => errPinInvalid(n),
        (null, final s?) => errPinWait(s),
        _ => e.message,
      },
      ErrorCodes.tooManyAttempts => switch (e.retryAfter) {
        final s? => pinLockedFor(s),
        null => errPinLockedOnHost,
      },
      ErrorCodes.qrTokenInvalid => errQrInvalid,
      ErrorCodes.kicked => errKicked,
      ErrorCodes.serverBusy => errServerBusy,
      ErrorCodes.notSharing => errNotSharing,
      ErrorCodes.fileNotFound || ErrorCodes.fileGone => errFileGone,
      ErrorCodes.internal => errInternal,
      _ => e.message,
    };
  }

  String kind(FileKind k) => switch (k) {
    FileKind.all => kindAll,
    FileKind.images => kindImages,
    FileKind.videos => kindVideos,
    FileKind.audio => kindAudio,
    FileKind.documents => kindDocuments,
    FileKind.apps => kindApps,
    FileKind.other => kindOther,
  };

  /// "45 s", "3 min", "1 h 5 min".
  String duration(int seconds) {
    if (seconds < 60) return durationSeconds(seconds);
    if (seconds < 3600) return durationMinutes(seconds ~/ 60);
    return durationHours(seconds ~/ 3600, (seconds % 3600) ~/ 60);
  }
}
