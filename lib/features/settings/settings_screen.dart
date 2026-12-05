import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../l10n/l10n.dart';
import '../transfer/downloader.dart';
import 'diagnostics_screen.dart';
import 'settings_cubit.dart';

/// Settings tab (docs/PLAN.md §20).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.services});

  final AppServices services;

  static const appVersion = '0.5.0';

  /// Language names are shown in their own language.
  static const _languageNames = {'en': 'English', 'bn': 'বাংলা'};

  Future<void> _editName(BuildContext context, SettingsCubit cubit) =>
      showDialog<void>(
        context: context,
        builder: (_) => _NameDialog(cubit: cubit),
      );

  /// Single-choice dialog; null when dismissed.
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

  static String conflictLabel(AppLocalizations l, ConflictPolicy p) =>
      switch (p) {
        ConflictPolicy.rename => l.conflictRename,
        ConflictPolicy.overwrite => l.conflictOverwrite,
      };

  static String autoStopLabel(AppLocalizations l, AutoStop a) => switch (a) {
    AutoStop.never => l.autoStopNever,
    AutoStop.min15 => l.autoStop15,
    AutoStop.hour1 => l.autoStop60,
  };

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, Settings>(
      builder: (context, s) {
        final cubit = context.read<SettingsCubit>();
        final theme = Theme.of(context);
        final l = context.l10n;
        Widget header(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
          child: Semantics(
            header: true,
            child: Text(
              text,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        );
        return ListView(
          children: [
            header(l.settingsDevice),
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text(l.deviceName),
              subtitle: Text(s.deviceName),
              onTap: () => _editName(context, cubit),
            ),
            ListTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: Text(l.securityCodeTitle),
              subtitle: Text(
                '${services.identity.shortCode}\n${l.securityCodeHelp}',
              ),
              isThreeLine: true,
            ),
            ListTile(
              leading: const Icon(Icons.translate),
              title: Text(l.language),
              subtitle: Text(_languageNames[s.language] ?? l.languageSystem),
              onTap: () async {
                // '' stands for "system", since null means "dismissed".
                final v = await _choose(context, l.language, [
                  ('', l.languageSystem),
                  for (final code in SettingsCubit.languages)
                    (code, _languageNames[code]!),
                ], s.language ?? '');
                if (v != null) await cubit.setLanguage(v.isEmpty ? null : v);
              },
            ),
            header(l.settingsSharing),
            SwitchListTile(
              secondary: const Icon(Icons.visibility_outlined),
              title: Text(l.visible),
              subtitle: Text(l.visibleHelp),
              value: s.visible,
              onChanged: cubit.setVisible,
            ),
            ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: Text(l.autoStop),
              subtitle: Text(autoStopLabel(l, s.autoStop)),
              onTap: () async {
                final v = await _choose(context, l.autoStop, [
                  for (final a in AutoStop.values) (a, autoStopLabel(l, a)),
                ], s.autoStop);
                if (v != null) await cubit.setAutoStop(v);
              },
            ),
            header(l.settingsReceiving),
            ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: Text(l.saveLocation),
              subtitle: Text(services.downloadsDir.path),
            ),
            ListTile(
              leading: const Icon(Icons.file_copy_outlined),
              title: Text(l.sameName),
              subtitle: Text(conflictLabel(l, s.conflictPolicy)),
              onTap: () async {
                final v = await _choose(context, l.sameNameTitle, [
                  for (final p in ConflictPolicy.values)
                    (p, conflictLabel(l, p)),
                ], s.conflictPolicy);
                if (v != null) await cubit.setConflictPolicy(v);
              },
            ),
            header(l.settingsHelp),
            ListTile(
              leading: const Icon(Icons.network_check),
              title: Text(l.diagnostics),
              subtitle: Text(l.diagnosticsHelp),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DiagnosticsScreen(services: services),
                ),
              ),
            ),
            AboutListTile(
              icon: const Icon(Icons.info_outline),
              applicationName: l.appTitle,
              applicationVersion: appVersion,
              aboutBoxChildren: [Text(l.aboutBody)],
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
  NameProblem? _problem;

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
      setState(() => _problem = problem);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.deviceName),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: SettingsCubit.maxNameLength,
        decoration: InputDecoration(
          helperText: l.deviceNameHelp,
          errorText: nameProblemText(l, _problem),
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(l.save)),
      ],
    );
  }
}

String? nameProblemText(AppLocalizations l, NameProblem? p) => switch (p) {
  null => null,
  NameProblem.empty => l.nameEmpty,
  NameProblem.tooLong => l.nameTooLong(SettingsCubit.maxNameLength),
};
