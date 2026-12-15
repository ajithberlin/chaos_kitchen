import 'dart:async';

import 'package:flutter/material.dart';

import '../game/assets_manifest.dart';
import '../game/content_loader.dart';
import '../game_brand.dart';
import '../game/registry/content_database.dart';
import 'pixel_ui.dart';
import 'title_screen.dart';

/// Boot screen that loads and validates all game content
/// (`assets/content/`) plus the sprite sheets before the title screen can
/// appear. A content failure is shown here instead of crashing mid-game.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_boot());
  }

  Future<void> _boot() async {
    // Keep the splash up briefly so the logo reads as intentional.
    final results = await Future.wait<Object?>([
      _preload(),
      Future<void>.delayed(const Duration(milliseconds: 700)),
    ]);
    if (!mounted) return;
    final error = results[0] as String?;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => const TitleScreen(),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
    );
  }

  /// Returns null on success, an error message otherwise.
  Future<String?> _preload() async {
    try {
      final db = await loadGameContent();
      await AssetManifest.load(db);
      return null;
    } on ContentException catch (e) {
      return e.toString();
    } catch (e) {
      return 'Failed to load game content: $e';
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return Scaffold(
      backgroundColor: KitchenPalette.ink,
      body: Stack(fit: StackFit.expand, children: [
        Image.asset(GameBrand.forest,
            fit: BoxFit.cover, filterQuality: FilterQuality.none),
        const ColoredBox(color: Color(0x99120927)),
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  GameBrand.logo,
                  key: const ValueKey('loading-logo'),
                  width: 330,
                  filterQuality: FilterQuality.none,
                ),
                const SizedBox(height: 32),
                if (error == null)
                  const SizedBox(
                    width: 220,
                    child: PixelMeter(
                      value: 0.7,
                      color: KitchenPalette.ember,
                      height: 6,
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      error,
                      key: const ValueKey('loading-error'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: KitchenPalette.tomato,
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}
