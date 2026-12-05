import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';

import '../../core/utils/formatters.dart';
import '../../core/errors/app_exception.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets/file_kind.dart';
import 'transfer.dart';
import 'transfer_manager.dart';

/// Translated problem text of a transfer: its error code, falling back to
/// the stored English message.
String problemText(AppLocalizations l, Transfer t) {
  if (t.errorMessage == TransferManager.retryingMessage) {
    return l.statusRetrying;
  }
  final code = t.errorCode;
  if (code == null) return t.errorMessage ?? l.statusFailed;
  return l.describe(AppException(code, t.errorMessage ?? l.statusFailed));
}

/// Plain-words status line for a transfer.
String statusText(AppLocalizations l, Transfer t) {
  final size = Formatters.bytes(t.totalBytes);
  final done = Formatters.bytes(t.transferredBytes);
  switch (t.status) {
    case TransferStatus.queued:
      return l.statusQueued(size);
    case TransferStatus.waiting:
      return l.statusWaiting;
    case TransferStatus.transferring:
      final progress = l.statusProgress(
        done,
        size,
        Formatters.speed(t.bytesPerSecond),
      );
      final left = t.secondsLeft;
      return left == null
          ? progress
          : '$progress · ${l.statusTimeLeft(l.duration(left))}';
    case TransferStatus.verifying:
      return l.statusVerifying;
    case TransferStatus.interrupted:
      return '${problemText(l, t)} (${l.statusSaved(done, size)})';
    case TransferStatus.completed:
      return l.statusCompleted(
        size,
        t.verified ? l.verified : l.sizeChecked,
        t.peer.name,
      );
    case TransferStatus.cancelled:
      return l.statusCancelled;
    case TransferStatus.failed:
    case TransferStatus.verifyFailed:
    case TransferStatus.expired:
      return problemText(l, t);
  }
}

/// One transfer with its progress and the actions that fit its state.
class TransferTile extends StatelessWidget {
  const TransferTile({
    super.key,
    required this.transfer,
    this.onCancel,
    this.onResume,
    this.onRetry,
    this.onRemove,
    this.onTap,
  });

  final Transfer transfer;
  final VoidCallback? onCancel;
  final VoidCallback? onResume;

  /// Start again from zero (failed, verify-failed, expired).
  final VoidCallback? onRetry;
  final VoidCallback? onRemove;

  /// Opens the detail screen.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = transfer;
    final theme = Theme.of(context);
    final l = context.l10n;
    final isError =
        t.status == TransferStatus.failed ||
        t.status == TransferStatus.verifyFailed ||
        t.status == TransferStatus.expired;
    final actions = <Widget>[
      if (!t.status.isFinal &&
          t.status != TransferStatus.interrupted &&
          onCancel != null)
        IconButton(
          icon: const Icon(Icons.close),
          tooltip: l.cancel,
          onPressed: onCancel,
        ),
      if (t.status == TransferStatus.interrupted && onResume != null)
        IconButton(
          icon: const Icon(Icons.play_arrow),
          tooltip: l.resume,
          onPressed: onResume,
        ),
      if (t.status == TransferStatus.interrupted && onCancel != null)
        IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: l.discard,
          onPressed: onCancel,
        ),
      if (isError && onRetry != null)
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: l.tryAgain,
          onPressed: onRetry,
        ),
      if (t.status == TransferStatus.completed && t.finalPath != null)
        IconButton(
          icon: const Icon(Icons.open_in_new),
          tooltip: l.open,
          onPressed: () => OpenFilex.open(t.finalPath!),
        ),
      if (t.status.isFinal && onRemove != null)
        IconButton(
          icon: const Icon(Icons.close),
          tooltip: l.removeFromHistory,
          onPressed: onRemove,
        ),
    ];
    final showBar = !t.status.isFinal;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          onTap: onTap,
          leading: Icon(iconFor(t.mimeType)),
          title: Text(t.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            statusText(l, t),
            style: isError ? TextStyle(color: theme.colorScheme.error) : null,
          ),
          trailing: actions.isEmpty
              ? null
              : Row(mainAxisSize: MainAxisSize.min, children: actions),
        ),
        if (showBar)
          LinearProgressIndicator(
            value:
                t.status == TransferStatus.queued ||
                    t.status == TransferStatus.waiting ||
                    t.status == TransferStatus.verifying
                ? null
                : t.fraction,
          ),
      ],
    );
  }
}
