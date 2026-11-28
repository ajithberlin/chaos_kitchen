import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/systems/profile_settings_service.dart';
import 'package:chaos_kitchen/ui/components/pixel_icons.dart';

void main() {
  testWidgets('all chef portraits and the full-body mascot paint visible art',
      (tester) async {
    final portraits = {
      for (final avatar in ChefAvatar.values) avatar: GlobalKey()
    };
    final mascot = GlobalKey();
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              for (final entry in portraits.entries)
                RepaintBoundary(
                  key: entry.value,
                  child: PixelAvatarWidget(
                    avatarId: entry.key.id,
                    size: 66,
                    showBorder: false,
                  ),
                ),
              RepaintBoundary(
                key: mascot,
                child: const PixelCharacterSprite(avatarId: 'cat', height: 82),
              ),
            ],
          ),
        ),
      ));
      final context = mascot.currentContext!;
      await Future.wait([
        for (final avatar in ChefAvatar.values)
          precacheImage(AssetImage(avatar.assetPath), context),
      ]);
    });
    await tester.pump();

    await tester.runAsync(() async {
      for (final key in [...portraits.values, mascot]) {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final pixels =
            (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        var lightPixels = 0;
        for (var i = 0; i < pixels.lengthInBytes; i += 4) {
          if (pixels.getUint8(i) > 150 &&
              pixels.getUint8(i + 1) > 130 &&
              pixels.getUint8(i + 3) > 200) {
            lightPixels++;
          }
        }
        image.dispose();
        expect(lightPixels, greaterThan(40),
            reason: 'The light chef hat should be visible inside the crop.');
      }
    });
  });
}
