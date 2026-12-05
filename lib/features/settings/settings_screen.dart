import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../transfer/downloader.dart';
import 'diagnostics_screen.dart';
import 'settings_cubit.dart';

/// Settings tab (docs/PLAN.md §20).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.services});

  final AppServices services;

  static const appVersion = '0.5.0';

  Future<void> _editName(BuildContext context, SettingsCubit cubit) =>
      showDialog<void>(
        context: context,
        builder: (_) => _NameDialog(cubit: cubit),
      );

  Future<T?> _choose<T>(
    BuildContext context,
    String title,
    List<(T, String)> options,
    T current,
  ) => showDialog<T>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(title),
      children: [
        RadioGroup<T>(
          groupValue: current,
          onChanged: (v) => Navigator.pop(context, v),
          child: Column(
            children: [
              for (final (value, label) in options)
                RadioListTile<T>(value: value, title: Text(label)),
            ],
          ),
        ),
      ],
    ),
  );

  static String conflictLabel(ConflictPolicy p) => switch (p) {
    ConflictPolicy.rename => 'Keep both (rename the new one)',
    ConflictPolicy.overwrite => 'Replace the old file',
  };

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, Settings>(
      builder: (context, s) {
        final cubit = context.read<SettingsCubit>();
        final theme = Theme.of(context);
        Widget header(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
          child: Text(
            text,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        );
        return ListView(
          children: [
            header('This device'),
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: const Text('Device name'),
              subtitle: Text(s.deviceName),
              onTap: () => _editName(context, cubit),
            ),
            ListTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: const Text('Security code'),
              subtitle: Text(
                '${services.identity.shortCode}\n'
                'Others check this code before entering your PIN.',
              ),
              isThreeLine: true,
            ),
            header('Sharing'),
            SwitchListTile(
              secondary: const Icon(Icons.visibility_outlined),
              title: const Text('Visible to nearby devices'),
              subtitle: const Text(
                'Off: people connect only with your QR code or address.',
              ),
              value: s.visible,
              onChanged: cubit.setVisible,
            ),
            ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: const Text('Stop sharing automatically'),
              subtitle: Text(s.autoStop.label),
              onTap: () async {
                final v = await _choose(context, 'Stop sharing', [
                  for (final a in AutoStop.values) (a, a.label),
                ], s.autoStop);
                if (v != null) await cubit.setAutoStop(v);
              },
            ),
            header('Receiving'),
            ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: const Text('Save location'),
              subtitle: Text(services.downloadsDir.path),
            ),
            ListTile(
              leading: const Icon(Icons.file_copy_outlined),
              title: const Text('If a file with that name exists'),
              subtitle: Text(conflictLabel(s.conflictPolicy)),
              onTap: () async {
                final v = await _choose(context, 'Same name', [
                  for (final p in ConflictPolicy.values) (p, conflictLabel(p)),
                ], s.conflictPolicy);
                if (v != null) await cubit.setConflictPolicy(v);
              },
            ),
            header('Help'),
            ListTile(
              leading: const Icon(Icons.network_check),
              title: const Text('Network diagnostics'),
              subtitle: const Text("When devices can't find each other"),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DiagnosticsScreen(services: services),
                ),
              ),
            ),
            AboutListTile(
              icon: const Icon(Icons.info_outline),
              applicationName: 'LanShare',
              applicationVersion: appVersion,
              aboutBoxChildren: const [
                Text(
                  'Files go straight from one device to the other over your '
                  'local network, encrypted. Nothing is uploaded and no '
                  'account is needed.',
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}

/// Owns its text controller, so it lives as long as the dialog's route.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.cubit});

  final SettingsCubit cubit;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(
    text: widget.cubit.state.deviceName,
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final problem = await widget.cubit.setDeviceName(_controller.text);
    if (!mounted) return;
    if (problem == null) {
      Navigator.pop(context);
    } else {
      setState(() => _error = problem);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Device name'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      maxLength: SettingsCubit.maxNameLength,
      decoration: InputDecoration(
        helperText: 'Nearby devices see this name.',
        errorText: _error,
      ),
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
