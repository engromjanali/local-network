import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../discovery/qr_payload.dart';
import '../../l10n/l10n.dart';

/// Full-screen camera that returns the first LanShare QR code it sees.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  /// Opens the scanner; returns the raw QR text, or null if cancelled.
  static Future<String?> open(BuildContext context) =>
      Navigator.of(context)
          .push<String>(MaterialPageRoute(builder: (_) => const ScanPage()));

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool _done = false;

  /// Shown after a code that isn't ours was seen.
  bool _wrongCode = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final code in capture.barcodes) {
      final raw = code.rawValue;
      if (raw == null) continue;
      if (QrPayload.tryParse(raw) != null) {
        _done = true;
        Navigator.of(context).pop(raw);
        return;
      }
      setState(() => _wrongCode = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.scanQr)),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  error.errorCode == MobileScannerErrorCode.permissionDenied
                      ? l.scanNoPermission
                      : l.scanNoCamera,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              color: Colors.black54,
              padding: const EdgeInsets.all(16),
              child: Text(
                _wrongCode ? l.scanNotLanShare : l.scanHint,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
