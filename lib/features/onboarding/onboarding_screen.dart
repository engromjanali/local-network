import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../settings/settings_cubit.dart';
import '../settings/settings_screen.dart';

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
  NameProblem? _nameProblem;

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
      setState(() => _nameProblem = problem);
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
    final l = context.l10n;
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
                  _Page(
                    icon: Icons.swap_horiz,
                    title: l.obWelcomeTitle,
                    body: l.obWelcomeBody,
                  ),
                  _Page(
                    icon: Icons.badge_outlined,
                    title: l.obNameTitle,
                    body: l.obNameBody,
                    child: TextField(
                      controller: _name,
                      maxLength: SettingsCubit.maxNameLength,
                      decoration: InputDecoration(
                        labelText: l.deviceName,
                        border: const OutlineInputBorder(),
                        errorText: nameProblemText(l, _nameProblem),
                      ),
                      onSubmitted: (_) => _next(),
                    ),
                  ),
                  _Page(
                    icon: Icons.privacy_tip_outlined,
                    title: l.obPermTitle,
                    body: Platform.isIOS ? l.obPermIos : l.obPermOther,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  Semantics(
                    label: l.obStep(_page + 1, _count),
                    child: ExcludeSemantics(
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
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _next,
                    child: Text(_page == _count - 1 ? l.obStart : l.next),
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
