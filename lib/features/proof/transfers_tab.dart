import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';

import '../../core/utils/formatters.dart';
import '../transfer/transfer.dart';
import 'transfers_cubit.dart';

/// Icon for a MIME type.
IconData iconFor(String mimeType) {
  if (mimeType.startsWith('image/')) return Icons.image_outlined;
  if (mimeType.startsWith('video/')) return Icons.movie_outlined;
  if (mimeType.startsWith('audio/')) return Icons.audiotrack_outlined;
  if (mimeType == 'application/vnd.android.package-archive') {
    return Icons.android;
  }
  if (mimeType == 'application/pdf' || mimeType.startsWith('text/')) {
    return Icons.description_outlined;
  }
  if (mimeType.contains('zip')) return Icons.folder_zip_outlined;
  return Icons.insert_drive_file_outlined;
}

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
      final eta = left == null ? '' : ' · ${_duration(left)} left';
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

String _duration(int seconds) {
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
  });

  final Transfer transfer;
  final VoidCallback? onCancel;
  final VoidCallback? onResume;

  /// Start again from zero (failed, verify-failed, expired).
  final VoidCallback? onRetry;
  final VoidCallback? onRemove;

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

class TransfersTab extends StatelessWidget {
  const TransfersTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TransfersCubit, TransfersState>(
      listenWhen: (_, s) => s.message != null,
      listener: (context, s) =>
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(s.message!))),
      builder: (context, state) {
        final cubit = context.read<TransfersCubit>();
        final theme = Theme.of(context);
        if (state.active.isEmpty && state.history.isEmpty) {
          return const Center(child: Text('No transfers yet.'));
        }
        return ListView(
          children: [
            if (state.active.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  'Active (${state.active.length})',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              for (final t in state.active)
                TransferTile(
                  transfer: t,
                  onCancel: () => cubit.cancel(t.id),
                  onResume: () => cubit.resume(t.id),
                ),
            ],
            if (state.history.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('History', style: theme.textTheme.titleSmall),
                    ),
                    TextButton(
                      onPressed: cubit.clearHistory,
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ),
              for (final t in state.history)
                TransferTile(transfer: t, onRemove: () => cubit.remove(t.id)),
            ],
          ],
        );
      },
    );
  }
}
