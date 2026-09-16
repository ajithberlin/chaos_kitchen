import 'package:flutter/material.dart';

import 'game/systems/audio_manager.dart';
import 'ui/loading_screen.dart';
import 'ui/pixel_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AudioManager.instance.init();
  runApp(const ChaosKitchenApp());
}

class ChaosKitchenApp extends StatelessWidget {
  const ChaosKitchenApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chaos Kitchen',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: KitchenPalette.ink,
        colorScheme: const ColorScheme.dark(
          primary: KitchenPalette.ember,
          secondary: KitchenPalette.mint,
          surface: KitchenPalette.inkSoft,
          onPrimary: KitchenPalette.ink,
          onSecondary: KitchenPalette.ink,
          onSurface: KitchenPalette.cream,
        ),
        textTheme: ThemeData.dark(useMaterial3: true).textTheme.apply(
              fontFamily: 'monospace',
              bodyColor: KitchenPalette.cream,
              displayColor: KitchenPalette.cream,
            ),
      ),
      home: const LoadingScreen(),
    );
  }
}
