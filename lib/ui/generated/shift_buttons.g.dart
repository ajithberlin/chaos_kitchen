// GENERATED FILE. DO NOT EDIT.
// Regenerate from the pixel UI manifest with manifest_to_dart.py.
// ignore: unnecessary_library_name
library shift_buttons;

import 'package:flutter/material.dart';

enum PixelUiScaling { none, stretch, tile }

@immutable
class PixelUiAsset {
  const PixelUiAsset({
    required this.path,
    required this.sourceSize,
    required this.padding,
    required this.nineSlice,
    required this.scaling,
  });

  final String path;
  final Size sourceSize;
  final double padding;
  final bool nineSlice;
  final PixelUiScaling scaling;

  FilterQuality get filterQuality => FilterQuality.none;

  String flameKey({String imagesPrefix = 'assets/images/'}) {
    if (!path.startsWith(imagesPrefix)) {
      throw ArgumentError.value(
        imagesPrefix,
        'imagesPrefix',
        'Asset path does not start with the Flame images prefix',
      );
    }
    return path.substring(imagesPrefix.length);
  }

  Rect? get centerSlice => nineSlice
      ? Rect.fromLTRB(
          padding,
          padding,
          sourceSize.width - padding,
          sourceSize.height - padding,
        )
      : null;
}

abstract final class ShiftButtons {
  ShiftButtons._();

  static const PixelUiAsset btnPrimaryDefault = PixelUiAsset(
    path: 'assets/images/ui/generated/buttons/btn_primary__default.png',
    sourceSize: Size(64.0, 32.0),
    padding: 10.0,
    nineSlice: true,
    scaling: PixelUiScaling.stretch,
  );

  static const PixelUiAsset btnPrimaryHover = PixelUiAsset(
    path: 'assets/images/ui/generated/buttons/btn_primary__hover.png',
    sourceSize: Size(64.0, 32.0),
    padding: 10.0,
    nineSlice: true,
    scaling: PixelUiScaling.stretch,
  );

  static const PixelUiAsset btnPrimaryPressed = PixelUiAsset(
    path: 'assets/images/ui/generated/buttons/btn_primary__pressed.png',
    sourceSize: Size(64.0, 32.0),
    padding: 10.0,
    nineSlice: true,
    scaling: PixelUiScaling.stretch,
  );

  static const PixelUiAsset btnSecondaryDefault = PixelUiAsset(
    path: 'assets/images/ui/generated/buttons/btn_secondary__default.png',
    sourceSize: Size(64.0, 32.0),
    padding: 10.0,
    nineSlice: true,
    scaling: PixelUiScaling.stretch,
  );

  static const PixelUiAsset btnSecondaryHover = PixelUiAsset(
    path: 'assets/images/ui/generated/buttons/btn_secondary__hover.png',
    sourceSize: Size(64.0, 32.0),
    padding: 10.0,
    nineSlice: true,
    scaling: PixelUiScaling.stretch,
  );

  static const PixelUiAsset btnSecondaryPressed = PixelUiAsset(
    path: 'assets/images/ui/generated/buttons/btn_secondary__pressed.png',
    sourceSize: Size(64.0, 32.0),
    padding: 10.0,
    nineSlice: true,
    scaling: PixelUiScaling.stretch,
  );

  static const Map<String, Map<String, PixelUiAsset>> byComponentAndState = {
    'btn_primary': {
      'default': btnPrimaryDefault,
      'hover': btnPrimaryHover,
      'pressed': btnPrimaryPressed,
    },
    'btn_secondary': {
      'default': btnSecondaryDefault,
      'hover': btnSecondaryHover,
      'pressed': btnSecondaryPressed,
    },
  };
}
