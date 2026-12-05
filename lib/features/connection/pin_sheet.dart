import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/security/fingerprint.dart';
import 'receive_cubit.dart';
import '../../l10n/l10n.dart';

/// Asks for the sender's PIN (docs/PLAN.md §18.2). Closes itself when the
/// PIN is accepted (returns true) or the connection goes away.
class PinSheet extends StatefulWidget {
  const PinSheet({super.key});

  static Future<bool?> show(BuildContext context) => showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => BlocProvider.value(
      value: context.read<ReceiveCubit>(),
      child: const PinSheet(),
    ),
  );

  @override
  State<PinSheet> createState() => _PinSheetState();
}

class _PinSheetState extends State<PinSheet> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Redraw the lockout countdown.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      final until = context.read<ReceiveCubit>().state.lockedUntil;
      if (mounted && until != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final cubit = context.read<ReceiveCubit>();
    if (cubit.state.connecting || _lockSeconds(cubit.state) > 0) return;
    cubit.submitPin(_controller.text);
  }

  static int _lockSeconds(ReceiveState s) {
    final until = s.lockedUntil;
    if (until == null) return 0;
    final left = until.difference(DateTime.now()).inSeconds + 1;
    return left > 0 ? left : 0;
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ReceiveCubit, ReceiveState>(
      listenWhen: (a, b) =>
          b.connected != a.connected ||
          b.peer == null ||
          (b.error != null && b.error != a.error),
      listener: (context, s) {
        if (s.connected) {
          Navigator.pop(context, true);
        } else if (s.peer == null) {
          Navigator.pop(context, false);
        } else {
          _controller.clear();
          setState(() {});
        }
      },
      builder: (context, state) {
        final peer = state.peer;
        final theme = Theme.of(context);
        final l = context.l10n;
        final lock = _lockSeconds(state);
        final locked = lock > 0;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            0,
            24,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                peer == null ? l.enterPin : l.enterPinOf(peer.name),
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              if (peer != null) ...[
                const SizedBox(height: 4),
                Text(
                  l.checkSecurityCode(Fingerprint.shortCode(peer.fingerprint)),
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 16),
              _PinBoxes(
                label: l.pinBoxesLabel,
                controller: _controller,
                focus: _focus,
                enabled: !locked && !state.connecting,
                onChanged: (v) {
                  setState(() {});
                  if (v.length == 6) _submit();
                },
              ),
              const SizedBox(height: 12),
              if (locked)
                Text(
                  l.pinLockedFor(lock),
                  style: TextStyle(color: theme.colorScheme.error),
                  textAlign: TextAlign.center,
                )
              else if (state.error != null)
                Text(
                  l.describe(state.error!),
                  style: TextStyle(color: theme.colorScheme.error),
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed:
                      locked || state.connecting || _controller.text.length != 6
                      ? null
                      : _submit,
                  icon: state.connecting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.lock_open),
                  label: Text(state.connecting ? l.checking : l.unlock),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Six boxes over one hidden text field, so paste, autofill and screen
/// readers still work.
class _PinBoxes extends StatelessWidget {
  const _PinBoxes({
    required this.controller,
    required this.focus,
    required this.enabled,
    required this.onChanged,
    required this.label,
  });

  /// Read by screen readers.
  final String label;
  final TextEditingController controller;
  final FocusNode focus;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = controller.text;
    return Stack(
      alignment: Alignment.center,
      children: [
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 6; i++) ...[
                if (i == 3) const SizedBox(width: 12),
                Container(
                  width: 44,
                  height: 56,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      width: i == text.length && enabled ? 2 : 1,
                      color: i == text.length && enabled
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline,
                    ),
                  ),
                  child: Text(
                    i < text.length ? text[i] : '',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
              ],
            ],
          ),
        ),
        Positioned.fill(
          // Invisible but still in the semantics tree, so screen readers
          // announce one PIN field instead of six boxes.
          child: Opacity(
            opacity: 0,
            alwaysIncludeSemantics: true,
            child: TextField(
              key: const Key('pin-field'),
              controller: controller,
              focusNode: focus,
              enabled: enabled,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              showCursor: false,
              enableInteractiveSelection: false,
              decoration: InputDecoration(
                border: InputBorder.none,
                counterText: '',
                labelText: label,
              ),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}
