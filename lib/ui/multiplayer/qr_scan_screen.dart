import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../net/net_config.dart';
import '../pixel_ui.dart';

/// Full-screen camera that reads the host's join QR code and pops with the
/// [JoinTarget] it contains. Falls back to a clear message if the camera is
/// unavailable.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null) continue;
      final target = decodeJoinTarget(raw);
      if (target != null) {
        _handled = true;
        Navigator.of(context).pop(target);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => _CameraUnavailable(error: error),
          ),
          const _ScanFrame(),
          // Dark scrim behind the top controls for readability.
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 120,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xCC000000), Color(0x00000000)],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: [
                  _ScanBackButton(onPressed: () => Navigator.of(context).pop()),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'SCAN TO JOIN',
                      style: TextStyle(
                        color: KitchenPalette.cream,
                        fontFamily: 'monospace',
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.2,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Toggle flash',
                    onPressed: () => _controller.toggleTorch(),
                    icon: const Icon(Icons.flash_on,
                        color: KitchenPalette.butter),
                  ),
                ],
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 40,
            child: Text(
              'Point the camera at the host\'s QR code',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: KitchenPalette.cream,
                  fontFamily: 'monospace',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  shadows: [Shadow(color: Colors.black, blurRadius: 8)]),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanBackButton extends StatelessWidget {
  const _ScanBackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: KitchenPalette.inkSoft.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: KitchenPalette.smoke, width: 1.5),
        ),
        child: const Center(
          child: Icon(Icons.arrow_back_rounded,
              color: KitchenPalette.cream, size: 20),
        ),
      ),
    );
  }
}

class _ScanFrame extends StatelessWidget {
  const _ScanFrame();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 240,
        height: 240,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: KitchenPalette.butter, width: 3),
          boxShadow: [
            BoxShadow(
              color: KitchenPalette.butter.withValues(alpha: 0.25),
              blurRadius: 14,
              spreadRadius: 1,
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraUnavailable extends StatelessWidget {
  const _CameraUnavailable({required this.error});

  final MobileScannerException error;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: KitchenPalette.ink,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography,
                  color: KitchenPalette.butter, size: 56),
              const SizedBox(height: 16),
              const Text('Camera unavailable',
                  style: TextStyle(
                      color: KitchenPalette.cream,
                      fontFamily: 'monospace',
                      fontSize: 17,
                      fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              const Text(
                'Allow camera access, or join from the room list instead.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: KitchenPalette.smoke,
                    fontFamily: 'monospace',
                    fontSize: 12),
              ),
              const SizedBox(height: 8),
              Text(error.errorCode.name,
                  style: const TextStyle(
                      color: KitchenPalette.smoke,
                      fontFamily: 'monospace',
                      fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }
}
