import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../settings/settings_cubit.dart';

/// First run (docs/PLAN.md §6.2): what the app does, device name, and why
/// it will ask for permissions.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  late final TextEditingController _name;
  int _page = 0;
  String? _nameError;

  static const _count = 3;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(
      text: context.read<SettingsCubit>().state.deviceName,
    );
  }

  @override
  void dispose() {
    _pages.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    final cubit = context.read<SettingsCubit>();
    if (_page == 1) {
      final problem = await cubit.setDeviceName(_name.text);
      setState(() => _nameError = problem);
      if (problem != null) return;
    }
    if (_page == _count - 1) {
      await cubit.completeOnboarding();
      return;
    }
    await _pages.nextPage(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pages,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (p) => setState(() => _page = p),
                children: [
                  const _Page(
                    icon: Icons.swap_horiz,
                    title: 'Share files nearby',
                    body:
                        'Send photos, videos and documents to people on the '
                        'same Wi-Fi or hotspot. No internet, no account, '
                        'nothing uploaded.',
                  ),
                  _Page(
                    icon: Icons.badge_outlined,
                    title: 'Name this device',
                    body: 'Nearby devices will see this name.',
                    child: TextField(
                      controller: _name,
                      maxLength: SettingsCubit.maxNameLength,
                      decoration: InputDecoration(
                        labelText: 'Device name',
                        border: const OutlineInputBorder(),
                        errorText: _nameError,
                      ),
                      onSubmitted: (_) => _next(),
                    ),
                  ),
                  _Page(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Permissions',
                    body: Platform.isIOS
                        ? 'iOS will ask to find devices on your local network. '
                              'Tap Allow, or nearby devices won\'t show up.\n\n'
                              'The camera is used only when you scan a QR code.'
                        : 'LanShare only talks to devices on your own network.\n\n'
                              'The camera is used only when you scan a QR code.',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  for (var i = 0; i < _count; i++)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == _page
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outlineVariant,
                      ),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _next,
                    child: Text(_page == _count - 1 ? 'Get started' : 'Next'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({
    required this.icon,
    required this.title,
    required this.body,
    this.child,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 32),
          Icon(icon, size: 64, color: theme.colorScheme.primary),
          const SizedBox(height: 24),
          Text(title, style: theme.textTheme.headlineMedium),
          const SizedBox(height: 12),
          Text(body, style: theme.textTheme.bodyLarge),
          if (child != null) ...[const SizedBox(height: 24), child!],
        ],
      ),
    );
  }
}
