import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../l10n/l10n.dart';

/// QR code with everything a receiver needs: addresses, port, the full
/// certificate fingerprint and a token that replaces the PIN
/// (docs/PLAN.md §10.3).
class ShareQrCard extends StatelessWidget {
  const ShareQrCard({super.key, required this.data});

  final String data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(l.scanToConnect, style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            // Always dark on white so every scanner can read it.
            ColoredBox(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: QrImageView(
                  data: data,
                  size: 200,
                  backgroundColor: Colors.white,
                  semanticsLabel: l.qrSemantics,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(l.noPinWhenScanning, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
