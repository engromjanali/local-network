import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'transfer.dart';
import 'transfer_detail_screen.dart';
import 'transfer_widgets.dart';
import 'transfers_cubit.dart';

/// History filters (docs/PLAN.md §18.2).
enum HistoryFilter {
  all('All'),
  completed('Completed'),
  failed('Failed');

  const HistoryFilter(this.label);

  final String label;

  bool matches(Transfer t) => switch (this) {
    all => true,
    completed => t.status == TransferStatus.completed,
    failed => t.status != TransferStatus.completed,
  };
}

/// Active downloads and history.
class TransfersScreen extends StatefulWidget {
  const TransfersScreen({super.key});

  @override
  State<TransfersScreen> createState() => _TransfersScreenState();
}

class _TransfersScreenState extends State<TransfersScreen> {
  HistoryFilter _filter = HistoryFilter.all;

  void _open(Transfer t) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TransferDetailScreen(transferId: t.id),
    ),
  );

  Future<void> _confirmClear(TransfersCubit cubit) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text(
          'This removes the list only. Downloaded files stay on your device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok ?? false) await cubit.clearHistory();
  }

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
          return const _Empty();
        }
        final history = state.history.where(_filter.matches).toList();
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (state.active.isNotEmpty) ...[
              _Header('Active (${state.active.length})'),
              for (final t in state.active)
                TransferTile(
                  transfer: t,
                  onTap: () => _open(t),
                  onCancel: () => cubit.cancel(t.id),
                  onResume: () => cubit.resume(t.id),
                ),
            ],
            if (state.history.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('History', style: theme.textTheme.titleSmall),
                    ),
                    TextButton(
                      onPressed: () => _confirmClear(cubit),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final f in HistoryFilter.values)
                      ChoiceChip(
                        label: Text(f.label),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                  ],
                ),
              ),
              if (history.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Nothing here.', textAlign: TextAlign.center),
                ),
              for (final t in history)
                TransferTile(
                  transfer: t,
                  onTap: () => _open(t),
                  onRemove: () => cubit.remove(t.id),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.swap_vert,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text('No transfers yet.', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text(
              'Files you download from nearby devices show up here.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
