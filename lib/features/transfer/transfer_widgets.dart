import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';

import '../../core/utils/formatters.dart';
import '../../shared/widgets/file_kind.dart';
import 'transfer.dart';

/// Plain-words status line for a transfer.
String statusText(Transfer t) {
  final size = Formatters.bytes(t.totalBytes);
  switch (t.status) {
    case TransferStatus.queued:
      return 'Queued · $size';
    case TransferStatus.waiting:
      return 'Sender is busy. Waiting for a free slot…';
    case TransferStatus.transferring:
      final left = t.secondsLeft;
      final eta = left == null ? '' : ' · ${formatDuration(left)} left';
      return '${Formatters.bytes(t.transferredBytes)} / $size · ${Formatters.speed(t.bytesPerSecond)}$eta';
    case TransferStatus.verifying:
      return 'Checking the file…';
    case TransferStatus.interrupted:
      final done = '${Formatters.bytes(t.transferredBytes)} of $size saved';
      return '${t.errorMessage ?? 'Interrupted.'} ($done)';
    case TransferStatus.completed:
      return '$size · ${t.verified ? 'verified' : 'size checked'} · from ${t.peer.name}';
    case TransferStatus.cancelled:
      return 'Cancelled';
    case TransferStatus.failed:
    case TransferStatus.verifyFailed:
    case TransferStatus.expired:
      return t.errorMessage ?? 'Download failed.';
  }
}

String formatDuration(int seconds) {
  if (seconds < 60) return '${seconds}s';
  if (seconds < 3600) return '${seconds ~/ 60} min';
  return '${seconds ~/ 3600} h ${(seconds % 3600) ~/ 60} min';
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
          tooltip: 'Cancel',
          onPressed: onCancel,
        ),
      if (t.status == TransferStatus.interrupted && onResume != null)
        IconButton(
          icon: const Icon(Icons.play_arrow),
          tooltip: 'Resume',
          onPressed: onResume,
        ),
      if (t.status == TransferStatus.interrupted && onCancel != null)
        IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: 'Discard',
          onPressed: onCancel,
        ),
      if (isError && onRetry != null)
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: 'Try again',
          onPressed: onRetry,
        ),
      if (t.status == TransferStatus.completed && t.finalPath != null)
        IconButton(
          icon: const Icon(Icons.open_in_new),
          tooltip: 'Open',
          onPressed: () => OpenFilex.open(t.finalPath!),
        ),
      if (t.status.isFinal && onRemove != null)
        IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Remove from history',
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
            statusText(t),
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
