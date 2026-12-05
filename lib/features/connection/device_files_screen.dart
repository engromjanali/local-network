import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/security/fingerprint.dart';
import '../../core/utils/formatters.dart';
import '../../protocol/dto/file_entry.dart';
import '../../shared/widgets/file_kind.dart';
import '../transfer/transfer.dart';
import '../transfer/transfer_widgets.dart';
import '../transfer/transfers_cubit.dart';
import 'pin_sheet.dart';
import 'receive_cubit.dart';
import '../../l10n/l10n.dart';

enum FileSort {
  name,
  size,
  type;

  String label(AppLocalizations l) => switch (this) {
    name => l.sortByName,
    size => l.sortBySize,
    type => l.sortByType,
  };
}

/// Files of the connected device: categories, sort, multi-select, download
/// (docs/PLAN.md §18.2).
class DeviceFilesScreen extends StatefulWidget {
  const DeviceFilesScreen({super.key});

  /// Files in [kind], sorted.
  static List<FileEntry> visible(
    List<FileEntry> files,
    FileKind kind,
    FileSort sort,
  ) {
    final list = files.where((f) => kind.matches(f.mimeType)).toList();
    int byName(FileEntry a, FileEntry b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());
    list.sort(switch (sort) {
      FileSort.name => byName,
      FileSort.size => (a, b) {
        final c = b.size.compareTo(a.size);
        return c != 0 ? c : byName(a, b);
      },
      FileSort.type => (a, b) {
        final c = FileKind.of(a.mimeType).index
            .compareTo(FileKind.of(b.mimeType).index);
        return c != 0 ? c : byName(a, b);
      },
    });
    return list;
  }

  @override
  State<DeviceFilesScreen> createState() => _DeviceFilesScreenState();
}

class _DeviceFilesScreenState extends State<DeviceFilesScreen> {
  FileKind _kind = FileKind.all;
  FileSort _sort = FileSort.name;
  final _selected = <String>{};

  /// Files shown with a checkbox (failed ones get a Retry button instead).
  static bool _canDownload(Transfer? t) =>
      t == null || t.status == TransferStatus.cancelled;

  Future<void> _download(ReceiveCubit cubit, List<FileEntry> files) async {
    if (files.isEmpty) return;
    await cubit.download(files);
    if (!mounted) return;
    setState(_selected.clear);
    final l = context.l10n;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          files.length == 1
              ? l.downloadingOne(files.single.name)
              : l.downloadingMany(files.length),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ReceiveCubit, ReceiveState>(
      listenWhen: (a, b) => a.peer != null && b.peer == null,
      listener: (context, _) => Navigator.of(context).maybePop(),
      builder: (context, state) {
        final cubit = context.read<ReceiveCubit>();
        final transfers = context.read<TransfersCubit>();
        final theme = Theme.of(context);
        final peer = state.peer;
        final present = state.files.map((f) => f.id).toSet();
        _selected.retainAll(present);
        final kinds = {
          FileKind.all,
          for (final f in state.files) FileKind.of(f.mimeType),
        }.toList()..sort((a, b) => a.index.compareTo(b.index));
        if (!kinds.contains(_kind)) _kind = FileKind.all;
        final files = DeviceFilesScreen.visible(state.files, _kind, _sort);
        final selectable = [
          for (final f in files)
            if (_canDownload(state.transfers[f.id])) f,
        ];
        final chosen = [
          for (final f in state.files)
            if (_selected.contains(f.id)) f,
        ];
        final chosenBytes = chosen.fold(0, (sum, f) => sum + f.size);
        final l = context.l10n;

        return Scaffold(
          appBar: AppBar(
            title: Text(peer?.name ?? l.files),
            actions: [
              PopupMenuButton<FileSort>(
                icon: const Icon(Icons.sort),
                tooltip: l.sortBy,
                initialValue: _sort,
                onSelected: (s) => setState(() => _sort = s),
                itemBuilder: (_) => [
                  for (final s in FileSort.values)
                    PopupMenuItem(value: s, child: Text(s.label(l))),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.link_off),
                tooltip: l.disconnect,
                onPressed: cubit.disconnect,
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: cubit.refresh,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                if (peer != null)
                  ListTile(
                    leading: const Icon(Icons.verified_user_outlined),
                    title: Text(l.connectedTo(peer.name)),
                    subtitle: Text(
                      l.securityCode(Fingerprint.shortCode(peer.fingerprint)),
                    ),
                  ),
                if (state.error != null)
                  _Problem(
                    message: l.describe(state.error!),
                    needsPin: state.needsPin,
                    onPin: () => PinSheet.show(context),
                  ),
                if (kinds.length > 2)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        for (final k in kinds)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              avatar: Icon(k.icon, size: 18),
                              label: Text(l.kind(k)),
                              selected: _kind == k,
                              onSelected: (_) => setState(() => _kind = k),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (state.connected && state.files.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(l.nothingShared, textAlign: TextAlign.center),
                  ),
                if (selectable.isNotEmpty)
                  CheckboxListTile(
                    title: Text(
                      _selected.containsAll(selectable.map((f) => f.id))
                          ? l.unselectAll
                          : l.selectAll(selectable.length),
                    ),
                    value: _selected.containsAll(selectable.map((f) => f.id)),
                    onChanged: (on) => setState(() {
                      final ids = selectable.map((f) => f.id);
                      on ?? false
                          ? _selected.addAll(ids)
                          : _selected.removeAll(ids);
                    }),
                  ),
                for (final f in files)
                  _FileRow(
                    entry: f,
                    transfer: state.transfers[f.id],
                    selected: _selected.contains(f.id),
                    onSelect: (on) => setState(
                      () => on ? _selected.add(f.id) : _selected.remove(f.id),
                    ),
                    onCancel: (t) => transfers.cancel(t.id),
                    onResume: (t) => transfers.resume(t.id),
                    onRetry: () => _download(cubit, [f]),
                  ),
              ],
            ),
          ),
          bottomNavigationBar: chosen.isEmpty
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () => _download(cubit, chosen),
                      icon: const Icon(Icons.download),
                      label: Text(
                        l.downloadSelected(
                          chosen.length,
                          Formatters.bytes(chosenBytes),
                        ),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem({
    required this.message,
    required this.needsPin,
    required this.onPin,
  });

  final String message;
  final bool needsPin;
  final VoidCallback onPin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.all(16),
      color: theme.colorScheme.errorContainer,
      child: ListTile(
        leading: Icon(
          Icons.error_outline,
          color: theme.colorScheme.onErrorContainer,
        ),
        title: Text(
          message,
          style: TextStyle(color: theme.colorScheme.onErrorContainer),
        ),
        trailing: needsPin
            ? TextButton(onPressed: onPin, child: Text(context.l10n.enterPin))
            : null,
      ),
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.entry,
    required this.transfer,
    required this.selected,
    required this.onSelect,
    required this.onCancel,
    required this.onResume,
    required this.onRetry,
  });

  final FileEntry entry;
  final Transfer? transfer;
  final bool selected;
  final ValueChanged<bool> onSelect;
  final ValueChanged<Transfer> onCancel;
  final ValueChanged<Transfer> onResume;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = transfer;
    if (t == null || t.status == TransferStatus.cancelled) {
      return CheckboxListTile(
        value: selected,
        onChanged: (v) => onSelect(v ?? false),
        secondary: Icon(iconFor(entry.mimeType)),
        title: Text(entry.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(Formatters.bytes(entry.size)),
      );
    }
    return TransferTile(
      transfer: t,
      onCancel: () => onCancel(t),
      onResume: () => onResume(t),
      onRetry: onRetry,
    );
  }
}
