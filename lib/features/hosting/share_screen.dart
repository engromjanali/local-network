import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/file_kind.dart';
import 'host_cubit.dart';
import 'share_qr_card.dart';
import 'shared_file_registry.dart';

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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.message!)));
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
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Share files', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'People on the same Wi-Fi or hotspot will see '
                '"${services.deviceName}" and can download these files.',
              ),
              const SizedBox(height: 16),
              if (state.files.isEmpty)
                _EmptyFiles(onAdd: state.busy ? null : cubit.pickFiles)
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${state.files.length} '
                        '${state.files.length == 1 ? 'file' : 'files'} · '
                        '${Formatters.bytes(state.totalBytes)}',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: state.busy ? null : cubit.pickFiles,
                      icon: const Icon(Icons.add),
                      label: const Text('Add files'),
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
              label: const Text('Start sharing'),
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.upload_file, size: 48, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            const Text('Pick the files you want to share.'),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Pick files'),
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
      tooltip: 'Remove ${file.name}',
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stop sharing?'),
        content: Text(
          '${state.receivers.length} '
          '${state.receivers.length == 1 ? 'person is' : 'people are'} '
          'connected. Their downloads will stop; they can resume if you '
          'share again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep sharing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Stop'),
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
    final stopsAt = state.stopsAt;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (state.networkLost)
          Card(
            color: theme.colorScheme.errorContainer,
            child: const ListTile(
              leading: Icon(Icons.wifi_off),
              title: Text('No local network'),
              subtitle: Text(
                'Nobody can reach you right now. Reconnect to Wi-Fi or turn '
                'hotspot back on; sharing continues by itself.',
              ),
            ),
          ),
        Row(
          children: [
            Icon(Icons.wifi_tethering, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Sharing as ${services.deviceName}',
                style: theme.textTheme.titleMedium,
              ),
            ),
          ],
        ),
        if (stopsAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Stops by itself at '
              '${TimeOfDay.fromDateTime(stopsAt).format(context)}.',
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
                'Files (${state.files.length})',
                style: theme.textTheme.titleSmall,
              ),
            ),
            TextButton.icon(
              onPressed: state.busy ? null : cubit.pickFiles,
              icon: const Icon(Icons.add),
              label: const Text('Add files'),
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
          label: const Text('Stop sharing'),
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
    final pin = state.pin ?? '------';
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text('PIN', style: theme.textTheme.labelLarge),
            Semantics(
              label: 'PIN ${pin.split('').join(' ')}',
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
                'Too many wrong tries. Make a new PIN to let people in.',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            TextButton.icon(
              onPressed: onNewPin,
              icon: const Icon(Icons.refresh),
              label: const Text('New PIN'),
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
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text(
              'Or enter this address',
              style: theme.textTheme.titleSmall,
            ),
          ),
          for (final a in state.addresses)
            ListTile(
              title: SelectableText(
                '${a.address}:${state.port}',
                style: theme.textTheme.titleLarge,
              ),
              trailing: IconButton(
                icon: const Icon(Icons.copy),
                tooltip: 'Copy address',
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(text: '${a.address}:${state.port}'),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Address copied')),
                  );
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              'They should see security code $securityCode.',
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
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Connected (${state.receivers.length})',
              style: theme.textTheme.titleSmall,
            ),
          ),
          if (state.receivers.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text('Waiting for someone to connect…'),
            ),
          for (final r in state.receivers)
            ListTile(
              leading: const Icon(Icons.smartphone),
              title: Text(r.name),
              subtitle: Text(
                r.activeDownloads.isEmpty
                    ? 'Connected · ${r.address}'
                    : 'Downloading ${r.activeDownloads.join(', ')}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                icon: const Icon(Icons.person_remove_outlined),
                tooltip: 'Disconnect ${r.name}',
                onPressed: () => onKick(r.id),
              ),
            ),
        ],
      ),
    );
  }
}
