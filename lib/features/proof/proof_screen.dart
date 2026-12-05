import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/security/fingerprint.dart';
import '../../core/utils/formatters.dart';
import '../../protocol/dto/file_entry.dart';
import '../transfer/transfer.dart';
import 'host_cubit.dart';
import 'nearby_section.dart';
import 'receive_cubit.dart';
import 'share_qr_card.dart';
import 'transfers_cubit.dart';
import 'transfers_tab.dart';

/// Test screen (docs/PLAN.md §25): share files from one device, find it
/// from another (nearby list, QR or address), download over HTTPS.
class ProofScreen extends StatefulWidget {
  const ProofScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<ProofScreen> createState() => _ProofScreenState();
}

class _ProofScreenState extends State<ProofScreen> {
  late final AppLifecycleListener _lifecycle;

  AppServices get services => widget.services;

  @override
  void initState() {
    super.initState();
    // Browse only while visible: saves battery and multicast traffic.
    // Advertising goes on while sharing (docs/PLAN.md §10.1).
    services.discovery.startBrowsing();
    _lifecycle = AppLifecycleListener(
      onResume: services.discovery.startBrowsing,
      onHide: services.discovery.stopBrowsing,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    services.discovery.stopBrowsing();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => HostCubit(services)),
        BlocProvider(create: (_) => ReceiveCubit(services)),
        BlocProvider(create: (_) => TransfersCubit(services.transfers)),
      ],
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('LanShare · network test'),
            bottom: const TabBar(
              tabs: [
                Tab(icon: Icon(Icons.upload_file), text: 'Share'),
                Tab(icon: Icon(Icons.download), text: 'Receive'),
                Tab(icon: Icon(Icons.swap_vert), text: 'Transfers'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _ShareTab(services: services),
              _ReceiveTab(services: services),
              const TransfersTab(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShareTab extends StatelessWidget {
  const _ShareTab({required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HostCubit, HostState>(
      builder: (context, state) {
        final cubit = context.read<HostCubit>();
        final theme = Theme.of(context);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.phone_android),
                title: Text(services.deviceName),
                subtitle: Text('Security code: ${services.identity.shortCode}'),
              ),
            ),
            const SizedBox(height: 8),
            if (state.sharing) ...[
              Text(
                'Sharing. On the other device, open Receive and pick '
                '${services.deviceName}, scan the QR code, or enter:',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              for (final a in state.addresses)
                Card(
                  color: theme.colorScheme.primaryContainer,
                  child: ListTile(
                    title: SelectableText(
                      '${a.address}:${state.port}',
                      style: theme.textTheme.headlineSmall,
                    ),
                    subtitle: Text('${a.kind.name} · ${a.interfaceName}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy),
                      tooltip: 'Copy',
                      onPressed: () => Clipboard.setData(
                        ClipboardData(text: '${a.address}:${state.port}'),
                      ),
                    ),
                  ),
                ),
              Text(
                'They should see security code ${services.identity.shortCode}.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              if (state.qr != null) ShareQrCard(data: state.qr!),
              _PinCard(state: state),
              const SizedBox(height: 8),
              _ReceiversCard(state: state),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: cubit.stop,
                icon: const Icon(Icons.stop),
                label: const Text('Stop sharing'),
              ),
            ] else ...[
              Text(
                state.addresses.isEmpty
                    ? 'No local network found. Connect to Wi-Fi or turn on hotspot.'
                    : 'Your address: ${state.addresses.map((a) => a.address).join(', ')}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: state.busy ? null : cubit.start,
                icon: const Icon(Icons.wifi_tethering),
                label: const Text('Start sharing'),
              ),
            ],
            if (state.message != null) ...[
              const SizedBox(height: 8),
              Text(
                state.message!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const Divider(height: 32),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Files (${state.files.length})',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                TextButton.icon(
                  onPressed: state.busy ? null : cubit.pickFiles,
                  icon: const Icon(Icons.add),
                  label: const Text('Add files'),
                ),
              ],
            ),
            if (state.busy) const LinearProgressIndicator(),
            for (final f in state.files)
              ListTile(
                leading: const Icon(Icons.insert_drive_file_outlined),
                title: Text(
                  f.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(Formatters.bytes(f.size)),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Remove',
                  onPressed: () => cubit.removeFile(f.id),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PinCard extends StatelessWidget {
  const _PinCard({required this.state});

  final HostState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pin = state.pin ?? '------';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text('PIN', style: theme.textTheme.labelLarge),
            Text(
              '${pin.substring(0, 3)} ${pin.substring(3)}',
              style: theme.textTheme.displaySmall?.copyWith(letterSpacing: 4),
            ),
            if (state.pinLocked)
              Text(
                'Too many wrong tries. Make a new PIN to let people in.',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            TextButton.icon(
              onPressed: context.read<HostCubit>().newPin,
              icon: const Icon(Icons.refresh),
              label: const Text('New PIN'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiversCard extends StatelessWidget {
  const _ReceiversCard({required this.state});

  final HostState state;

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
                    ? r.address
                    : 'Downloading ${r.activeDownloads.join(', ')}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.person_remove_outlined),
                tooltip: 'Disconnect',
                onPressed: () => context.read<HostCubit>().kick(r.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReceiveTab extends StatefulWidget {
  const _ReceiveTab({required this.services});

  final AppServices services;

  @override
  State<_ReceiveTab> createState() => _ReceiveTabState();
}

class _ReceiveTabState extends State<_ReceiveTab> {
  final _address = TextEditingController();
  final _pin = TextEditingController();

  @override
  void dispose() {
    _address.dispose();
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReceiveCubit, ReceiveState>(
      builder: (context, state) {
        final cubit = context.read<ReceiveCubit>();
        final theme = Theme.of(context);
        final peer = state.peer;
        return RefreshIndicator(
          onRefresh: cubit.refresh,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (peer == null) ...[
                NearbySection(services: widget.services),
                const Divider(height: 32),
                Text(
                  'Or enter the address shown on the sender',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _address,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: "Sender's address",
                    hintText: '192.168.1.10:47213',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: cubit.connect,
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: state.connecting
                      ? null
                      : () => cubit.connect(_address.text),
                  icon: const Icon(Icons.link),
                  label: Text(state.connecting ? 'Connecting…' : 'Connect'),
                ),
              ] else
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.devices),
                    title: Text(peer.name),
                    subtitle: Text(
                      'Security code: ${Fingerprint.shortCode(peer.fingerprint)}\n'
                      'Check it matches the code on the sender.',
                    ),
                    isThreeLine: true,
                    trailing: IconButton(
                      icon: const Icon(Icons.link_off),
                      tooltip: 'Disconnect',
                      onPressed: cubit.disconnect,
                    ),
                  ),
                ),
              if (peer != null && state.needsPin) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _pin,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'PIN shown on the sender',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: cubit.submitPin,
                ),
                FilledButton.icon(
                  onPressed: state.connecting
                      ? null
                      : () => cubit.submitPin(_pin.text),
                  icon: const Icon(Icons.lock_open),
                  label: Text(state.connecting ? 'Checking…' : 'Unlock'),
                ),
              ],
              if (state.error != null) ...[
                const SizedBox(height: 8),
                Text(
                  state.error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              if (peer != null && !state.needsPin && state.files.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    "This device isn't sharing anything right now. Pull to refresh.",
                  ),
                ),
              if (state.files.isNotEmpty)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: cubit.downloadAll,
                    icon: const Icon(Icons.download_for_offline_outlined),
                    label: const Text('Download all'),
                  ),
                ),
              for (final f in state.files)
                _FileTile(entry: f, transfer: state.transfers[f.id]),
            ],
          ),
        );
      },
    );
  }
}

class _FileTile extends StatelessWidget {
  const _FileTile({required this.entry, required this.transfer});

  final FileEntry entry;
  final Transfer? transfer;

  @override
  Widget build(BuildContext context) {
    final t = transfer;
    final cubit = context.read<ReceiveCubit>();
    final transfers = context.read<TransfersCubit>();
    if (t == null || t.status == TransferStatus.cancelled) {
      return ListTile(
        leading: Icon(iconFor(entry.mimeType)),
        title: Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(Formatters.bytes(entry.size)),
        trailing: IconButton(
          icon: const Icon(Icons.download),
          tooltip: 'Download',
          onPressed: () => cubit.download([entry]),
        ),
      );
    }
    return TransferTile(
      transfer: t,
      onCancel: () => transfers.cancel(t.id),
      onResume: () => transfers.resume(t.id),
      onRetry: () => cubit.download([entry]),
    );
  }
}
