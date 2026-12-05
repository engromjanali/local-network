import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// QR code with everything a receiver needs: addresses, port, the full
/// certificate fingerprint and a token that replaces the PIN
/// (docs/PLAN.md §10.3).
class ShareQrCard extends StatelessWidget {
  const ShareQrCard({super.key, required this.data});

  final String data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text('Scan to connect', style: theme.textTheme.labelLarge),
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
                  semanticsLabel: 'QR code to connect to this device',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'No PIN needed when scanning.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
