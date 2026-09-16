import 'dart:async';

import 'package:flutter/material.dart';

import 'pixel_ui.dart';
import 'title_screen.dart';

/// Short boot screen that gives the game mark a clean first frame while the
/// title artwork and audio prepare.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) => const TitleScreen(),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KitchenPalette.ink,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/logo/chaos-kitchen-logo.png',
              key: const ValueKey('loading-logo'),
              width: 330,
              filterQuality: FilterQuality.none,
            ),
            const SizedBox(height: 32),
            const SizedBox(
              width: 220,
              child: PixelMeter(
                value: 0.7,
                color: KitchenPalette.ember,
                height: 6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
