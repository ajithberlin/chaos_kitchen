import 'package:flutter/material.dart';

import 'ui/title_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ChaosKitchenApp());
}

class ChaosKitchenApp extends StatelessWidget {
  const ChaosKitchenApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chaos Kitchen',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const TitleScreen(),
    );
  }
}
