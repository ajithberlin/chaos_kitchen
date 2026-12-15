import 'package:flutter/material.dart';

import '../components/pixel_icons.dart';

/// Popover / modal dialog explaining how multiplayer co-op kitchen works.
class HowItWorksDialog extends StatelessWidget {
  const HowItWorksDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.75),
      builder: (_) => const HowItWorksDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        width: 540,
        constraints: const BoxConstraints(maxHeight: 520),
        decoration: BoxDecoration(
          color: const Color(0xFF100f24),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFFffce57),
            width: 2.5,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0xCC000000),
              offset: Offset(0, 10),
              blurRadius: 20,
              spreadRadius: 4,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(context),
            const Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  children: [
                    _StepRow(
                      stepNumber: '1',
                      title: 'CONNECT SAME NETWORK',
                      description:
                          'All chefs must be on the same local Wi-Fi or connected to the host\'s personal hotspot.',
                      icon: Icon(
                        Icons.wifi_rounded,
                        color: Color(0xFF41d6a3),
                        size: 22,
                      ),
                      accentColor: Color(0xFF41d6a3),
                    ),
                    SizedBox(height: 12),
                    _StepRow(
                      stepNumber: '2',
                      title: 'HOST OPENS ROOM',
                      description:
                          'One player taps "HOST GAME" to start a local server and show the room QR code & IP.',
                      icon: PixelHomeIcon(
                        size: 22,
                        color: Color(0xFFD8F3DC),
                        outlineColor: Color(0xFF143825),
                      ),
                      accentColor: Color(0xFF41d6a3),
                    ),
                    SizedBox(height: 12),
                    _StepRow(
                      stepNumber: '3',
                      title: 'FRIENDS JOIN',
                      description:
                          'Friends tap "JOIN GAME" to quickly scan the QR code or pick the host from auto-discovered nearby rooms.',
                      icon: PixelGroupIcon(
                        size: 22,
                        color: Color(0xFFFFD8C2),
                        outlineColor: Color(0xFF381F13),
                      ),
                      accentColor: Color(0xFFD97706),
                    ),
                    SizedBox(height: 12),
                    _StepRow(
                      stepNumber: '4',
                      title: 'COOK TOGETHER IN CHAOS!',
                      description:
                          'Up to 6 chefs collaborate in real time—chopping, boiling, washing dishes, and serving high scores!',
                      icon: PixelChefHatIcon(
                        size: 22,
                        color: Colors.white,
                        outlineColor: Color(0xFF1E1B2E),
                      ),
                      accentColor: Color(0xFFffce57),
                    ),
                  ],
                ),
              ),
            ),
            _buildFooter(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: Color(0xFF17373e),
        borderRadius: BorderRadius.vertical(top: Radius.circular(13)),
        border: Border(
          bottom: BorderSide(color: Color(0xFF29605e), width: 1.5),
        ),
      ),
      child: Row(
        children: [
          const PixelBulbIcon(size: 20),
          const SizedBox(width: 10),
          const Text(
            'HOW IT WORKS',
            style: TextStyle(
              color: Color(0xFFFFF1D0),
              fontFamily: 'monospace',
              fontSize: 16,
              fontWeight: FontWeight.w900,
              letterSpacing: 2.0,
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: Color(0xFFb2cfcf), size: 22),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            tooltip: 'Close',
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFF102e36),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(13)),
        border: Border(
          top: BorderSide(color: Color(0xFF29605e), width: 1.5),
        ),
      ),
      child: Row(
        children: [
          const Text(
            'Local LAN & Hotspot Co-op',
            style: TextStyle(
              color: Color(0xFF6B7280),
              fontFamily: 'monospace',
              fontSize: 10,
            ),
          ),
          const Spacer(),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFffce57),
              foregroundColor: const Color(0xFF100f24),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            ),
            child: const Text(
              'GOT IT!',
              style: TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.stepNumber,
    required this.title,
    required this.description,
    required this.icon,
    required this.accentColor,
  });

  final String stepNumber;
  final String title;
  final String description;
  final Widget icon;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF102e36),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.45),
          width: 1.5,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFF151828),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: accentColor, width: 1.5),
            ),
            child: Center(child: icon),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'STEP $stepNumber',
                        style: TextStyle(
                          color: accentColor,
                          fontFamily: 'monospace',
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: Color(0xFFFFF1D0),
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  description,
                  style: const TextStyle(
                    color: Color(0xFFb2cfcf),
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
