import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'receive_cubit.dart';
import '../../l10n/l10n.dart';

/// "Enter address" (docs/PLAN.md §10.4): for networks where discovery
/// doesn't work. Returns once a connection attempt has been made.
class ManualConnectSheet extends StatefulWidget {
  const ManualConnectSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => BlocProvider.value(
      value: context.read<ReceiveCubit>(),
      child: const ManualConnectSheet(),
    ),
  );

  @override
  State<ManualConnectSheet> createState() => _ManualConnectSheetState();
}

class _ManualConnectSheetState extends State<ManualConnectSheet> {
  final _controller = TextEditingController();
  bool _invalid = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _connect() {
    if (ReceiveCubit.parseAddress(_controller.text) == null) {
      setState(() => _invalid = true);
      return;
    }
    final cubit = context.read<ReceiveCubit>();
    Navigator.pop(context);
    cubit.connect(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.enterAddressTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l.address,
              hintText: l.addressHint,
              border: const OutlineInputBorder(),
              errorText: _invalid ? l.errInvalidAddress : null,
            ),
            onSubmitted: (_) => _connect(),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _connect,
            icon: const Icon(Icons.link),
            label: Text(l.connect),
          ),
        ],
      ),
    );
  }
}
