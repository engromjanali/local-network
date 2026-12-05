import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/file_kind.dart';
import 'host_cubit.dart';
import 'share_qr_card.dart';
import 'shared_file_registry.dart';
import '../../l10n/l10n.dart';

/// Share tab (docs/PLAN.md §6.3): pick and review files, then the sharing
/// view with PIN, QR, address and receivers.
class ShareScreen extends StatelessWidget {
  const ShareScreen({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<HostCubit, HostState>(
      listenWhen: (a, b) => b.message != null && a.message != b.message,
      listener: (context, s) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.describe(s.message!))),
        );
        context.read<HostCubit>().clearMessage();
      },
      builder: (context, state) => state.sharing
          ? _SharingView(services: services, state: state)
          : _ReviewView(services: services, state: state),
    );
  }
}

class _ReviewView extends StatelessWidget {
  const _ReviewView({required this.services, required this.state});

  final AppServices services;
  final HostState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<HostCubit>();
    final theme = Theme.of(context);
    final l = context.l10n;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(l.shareTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(l.shareIntro(services.deviceName)),
              const SizedBox(height: 16),
              if (state.files.isEmpty)
                _EmptyFiles(onAdd: state.busy ? null : cubit.pickFiles)
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.fileCountSize(
                          state.files.length,
                          Formatters.bytes(state.totalBytes),
                        ),
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: state.busy ? null : cubit.pickFiles,
                      icon: const Icon(Icons.add),
                      label: Text(l.addFiles),
                    ),
                  ],
                ),
                for (final f in state.files)
                  _SharedFileTile(
                    file: f,
                    onRemove: () => cubit.removeFile(f.id),
                  ),
              ],
              if (state.busy) const LinearProgressIndicator(),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: state.busy || state.files.isEmpty ? null : cubit.start,
              icon: const Icon(Icons.wifi_tethering),
              label: Text(l.startSharing),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyFiles extends StatelessWidget {
  const _EmptyFiles({required this.onAdd});

  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.upload_file, size: 48, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            Text(l.pickFilesHint),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: Text(l.pickFiles),
            ),
          ],
        ),
      ),
    );
  }
}

class _SharedFileTile extends StatelessWidget {
  const _SharedFileTile({required this.file, required this.onRemove});

  final SharedFile file;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(iconFor(file.mimeType)),
    title: Text(file.name, maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: Text(Formatters.bytes(file.size)),
    trailing: IconButton(
      icon: const Icon(Icons.close),
      tooltip: context.l10n.removeFile(file.name),
      onPressed: onRemove,
    ),
  );
}

class _SharingView extends StatelessWidget {
  const _SharingView({required this.services, required this.state});

  final AppServices services;
  final HostState state;

  Future<void> _confirmStop(BuildContext context) async {
    final cubit = context.read<HostCubit>();
    if (state.receivers.isEmpty) return cubit.stop();
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.stopSharingQ),
        content: Text(l.stopSharingBody(state.receivers.length)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.keepSharing),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.stop),
          ),
        ],
      ),
    );
    if (ok ?? false) await cubit.stop();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<HostCubit>();
    final theme = Theme.of(context);
    final l = context.l10n;
    final stopsAt = state.stopsAt;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (state.networkLost)
          Card(
            color: theme.colorScheme.errorContainer,
            child: ListTile(
              leading: const Icon(Icons.wifi_off),
              title: Text(l.noLocalNetwork),
              subtitle: Text(l.networkLostBody),
            ),
          ),
        Row(
          children: [
            Icon(Icons.wifi_tethering, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l.sharingAs(services.deviceName),
                style: theme.textTheme.titleMedium,
              ),
            ),
          ],
        ),
        if (stopsAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l.stopsAt(TimeOfDay.fromDateTime(stopsAt).format(context)),
              style: theme.textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 12),
        _PinCard(state: state, onNewPin: cubit.newPin),
        if (state.qr != null) ShareQrCard(data: state.qr!),
        _AddressCard(state: state, securityCode: services.identity.shortCode),
        _ReceiversCard(state: state, onKick: cubit.kick),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                l.filesCount(state.files.length),
                style: theme.textTheme.titleSmall,
              ),
            ),
            TextButton.icon(
              onPressed: state.busy ? null : cubit.pickFiles,
              icon: const Icon(Icons.add),
              label: Text(l.addFiles),
            ),
          ],
        ),
        for (final f in state.files)
          _SharedFileTile(file: f, onRemove: () => cubit.removeFile(f.id)),
        const SizedBox(height: 16),
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: () => _confirmStop(context),
          icon: const Icon(Icons.stop),
          label: Text(l.stopSharing),
        ),
      ],
    );
  }
}

class _PinCard extends StatelessWidget {
  const _PinCard({required this.state, required this.onNewPin});

  final HostState state;
  final VoidCallback onNewPin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    final pin = state.pin ?? '------';
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(l.pin, style: theme.textTheme.labelLarge),
            Semantics(
              label: l.pinSpoken(pin.split('').join(' ')),
              excludeSemantics: true,
              child: Text(
                '${pin.substring(0, 3)} ${pin.substring(3)}',
                style: theme.textTheme.displayMedium?.copyWith(
                  letterSpacing: 6,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (state.pinLocked)
              Text(
                l.pinLockedHost,
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            TextButton.icon(
              onPressed: onNewPin,
              icon: const Icon(Icons.refresh),
              label: Text(l.newPin),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.state, required this.securityCode});

  final HostState state;
  final String securityCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text(l.orEnterAddress, style: theme.textTheme.titleSmall),
          ),
          for (final a in state.addresses)
            ListTile(
              title: SelectableText(
                '${a.address}:${state.port}',
                style: theme.textTheme.titleLarge,
              ),
              trailing: IconButton(
                icon: const Icon(Icons.copy),
                tooltip: l.copyAddress,
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(text: '${a.address}:${state.port}'),
                  );
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(l.addressCopied)));
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              l.theyShouldSee(securityCode),
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiversCard extends StatelessWidget {
  const _ReceiversCard({required this.state, required this.onKick});

  final HostState state;
  final ValueChanged<String> onKick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              l.connectedCount(state.receivers.length),
              style: theme.textTheme.titleSmall,
            ),
          ),
          if (state.receivers.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(l.waitingForReceivers),
            ),
          for (final r in state.receivers)
            ListTile(
              leading: const Icon(Icons.smartphone),
              title: Text(r.name),
              subtitle: Text(
                r.activeDownloads.isEmpty
                    ? l.receiverConnected(r.address)
                    : l.receiverDownloading(r.activeDownloads.join(', ')),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                icon: const Icon(Icons.person_remove_outlined),
                tooltip: l.disconnectName(r.name),
                onPressed: () => onKick(r.id),
              ),
            ),
        ],
      ),
    );
  }
}
