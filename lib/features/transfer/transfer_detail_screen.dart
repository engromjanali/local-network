import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';

import '../../core/utils/formatters.dart';
import '../../shared/widgets/file_kind.dart';
import 'transfer.dart';
import 'transfer_widgets.dart';
import 'transfers_cubit.dart';

/// Everything about one transfer (docs/PLAN.md §18.2).
class TransferDetailScreen extends StatelessWidget {
  const TransferDetailScreen({super.key, required this.transferId});

  final String transferId;

  static String _time(DateTime? t) {
    if (t == null) return '—';
    final l = t.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TransfersCubit, TransfersState>(
      builder: (context, state) {
        final t = [
          ...state.active,
          ...state.history,
        ].where((t) => t.id == transferId).firstOrNull;
        if (t == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('This transfer was removed.')),
          );
        }
        final cubit = context.read<TransfersCubit>();
        final theme = Theme.of(context);
        final done = t.status == TransferStatus.completed;
        return Scaffold(
          appBar: AppBar(title: const Text('Transfer')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Icon(iconFor(t.mimeType), size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(t.fileName, style: theme.textTheme.titleLarge),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(statusText(t)),
              if (!t.status.isFinal) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(value: t.fraction),
              ],
              const Divider(height: 32),
              _Row('From', t.peer.name),
              _Row('Size', Formatters.bytes(t.totalBytes)),
              _Row('Received', Formatters.bytes(t.transferredBytes)),
              _Row('Started', _time(t.createdAt)),
              _Row('Finished', _time(t.completedAt)),
              if (done)
                _Row(
                  'Check',
                  t.verified
                      ? 'Verified (SHA-256 matched)'
                      : 'Size checked only',
                ),
              if (t.finalPath != null) _Row('Saved to', t.finalPath!),
              if (t.errorMessage != null && !done)
                _Row('Problem', t.errorMessage!, error: true),
              const SizedBox(height: 24),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (done && t.finalPath != null)
                    FilledButton.icon(
                      onPressed: () => OpenFilex.open(t.finalPath!),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Open'),
                    ),
                  if (t.status == TransferStatus.interrupted)
                    FilledButton.icon(
                      onPressed: () => cubit.resume(t.id),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Resume'),
                    ),
                  if (!t.status.isFinal)
                    OutlinedButton.icon(
                      onPressed: () => cubit.cancel(t.id),
                      icon: const Icon(Icons.close),
                      label: const Text('Cancel'),
                    ),
                  if (t.status.isFinal)
                    OutlinedButton.icon(
                      onPressed: () async {
                        await cubit.remove(t.id);
                        if (context.mounted) Navigator.pop(context);
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Remove from history'),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.error = false});

  final String label;
  final String value;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(label, style: theme.textTheme.bodySmall),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: error ? TextStyle(color: theme.colorScheme.error) : null,
            ),
          ),
        ],
      ),
    );
  }
}
