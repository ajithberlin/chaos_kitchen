import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Raised pixel panel with a readable front face, a two-to-one top bevel,
/// brass corner pins and a shaded right edge.
class IsoPanelDecoration extends Decoration {
  const IsoPanelDecoration(
      {required this.face,
      required this.trim,
      this.highlight = const Color(0xfffff1ce),
      this.bevel = 8});
  final Color face, trim, highlight;
  final double bevel;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _IsoBoxPainter(this);

  void paintSurface(Canvas c, Size size) {
    final w = size.width.floorToDouble(), h = size.height.floorToDouble();
    final e = bevel.clamp(2.0, (w / 3).clamp(2.0, 12.0)).floorToDouble();
    final rise = (e / 2).floorToDouble().clamp(1.0, h / 2);
    final p = Paint()..isAntiAlias = false;
    void polygon(List<Offset> points, Color color) =>
        c.drawPath(Path()..addPolygon(points, true), p..color = color);
    polygon([Offset(0, rise), Offset(e, 0), Offset(w, 0), Offset(w - e, rise)],
        Color.lerp(trim, highlight, .38)!);
    polygon([
      Offset(w - e, rise),
      Offset(w, 0),
      Offset(w, h - rise),
      Offset(w - e, h)
    ], Color.lerp(trim, const Color(0xff231e30), .58)!);
    c.drawRect(Rect.fromLTRB(0, rise, w - e, h), p..color = trim);
    c.drawRect(Rect.fromLTRB(2, rise + 2, w - e - 2, h - 2), p..color = face);
    if (w > 55 && h > 28) {
      for (final x in [4.0, w - e - 6]) {
        for (final y in [rise + 6, h - 6]) {
          c.drawRect(Rect.fromLTWH(x - 1, y, 5, 1), p..color = highlight);
          c.drawRect(Rect.fromLTWH(x + 1, y - 2, 1, 5), p);
        }
      }
    }
  }
}

class _IsoBoxPainter extends BoxPainter {
  _IsoBoxPainter(this.skin);
  final IsoPanelDecoration skin;
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    skin.paintSurface(canvas, configuration.size!);
    canvas.restore();
  }
}

/// Shared visual language for the game's Flutter UI layer.
abstract final class KitchenPalette {
  static const ink = Color(0xFF100f24);
  static const inkSoft = Color(0xFF172f38);
  static const inkRaised = Color(0xFF215057);
  static const ember = Color(0xFF49e2b5);
  static const butter = Color(0xFFffce57);
  static const cream = Color(0xFFFFF1D0);
  static const tomato = Color(0xFFE85D4A);
  static const mint = Color(0xFFB7E4C7);
  static const smoke = Color(0xFFb2cfcf);
}

/// Returns true if running in a mobile/touch environment where physical keyboards are absent.
bool isMobileView(BuildContext context) {
  final platform = Theme.of(context).platform;
  final isMobilePlatform =
      platform == TargetPlatform.android || platform == TargetPlatform.iOS;
  final isSmallScreen = MediaQuery.sizeOf(context).shortestSide < 600;
  return isMobilePlatform || isSmallScreen;
}

/// Cropped regions from the AI-generated transparent sticker sheet.
abstract final class PixelStickers {
  static const asset =
      'assets/images/ui/generated/chaos_kitchen_ui_stickers.png';

  static const primary = Rect.fromLTWH(12, 156, 575, 288);
  static const secondary = Rect.fromLTWH(600, 175, 345, 275);
  static const action = Rect.fromLTWH(936, 135, 318, 330);
  static const ticket = Rect.fromLTWH(11, 488, 594, 261);
  static const chip = Rect.fromLTWH(590, 480, 380, 282);
  static const star = Rect.fromLTWH(970, 480, 275, 285);
  static const pin = Rect.fromLTWH(190, 755, 300, 405);
  static const fire = Rect.fromLTWH(575, 780, 400, 380);
}

/// Isolated button plates prepared with the 9-slice splitter. The center
/// slices keep the pixel corners and rivets crisp at every button size.
abstract final class PixelNineSliceAssets {
  static const primary =
      'assets/images/ui/generated/nine_slice/primary_button.png';
  static const secondary =
      'assets/images/ui/generated/nine_slice/secondary_button.png';

  static const primaryCenter = Rect.fromLTWH(68, 58, 441, 168);
  static const secondaryCenter = Rect.fromLTWH(42, 38, 275, 141);
}

class PixelNineSlice extends StatelessWidget {
  const PixelNineSlice({
    super.key,
    required this.asset,
    required this.centerSlice,
    required this.size,
  });

  final String asset;
  final Rect centerSlice;
  final Size size;

  static final Map<String, Future<ui.Image>> _images = {};

  static Future<ui.Image> _loadImage(String asset) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size.width,
      height: size.height,
      child: FutureBuilder<ui.Image>(
        future: _images.putIfAbsent(asset, () => _loadImage(asset)),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const SizedBox.shrink();
          return CustomPaint(
            painter: _NineSlicePainter(
              image: snapshot.data!,
              centerSlice: centerSlice,
            ),
          );
        },
      ),
    );
  }
}

class _NineSlicePainter extends CustomPainter {
  const _NineSlicePainter({required this.image, required this.centerSlice});

  final ui.Image image;
  final Rect centerSlice;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageNine(
      image,
      centerSlice,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.none,
    );
  }

  @override
  bool shouldRepaint(_NineSlicePainter oldDelegate) =>
      image != oldDelegate.image || centerSlice != oldDelegate.centerSlice;
}

class PixelFrame extends StatelessWidget {
  const PixelFrame({
    super.key,
    this.fill = KitchenPalette.inkRaised,
    this.border = KitchenPalette.butter,
    this.highlight = KitchenPalette.cream,
    this.radius = 8,
  });

  final Color fill;
  final Color border;
  final Color highlight;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PixelFramePainter(
        fill: fill,
        border: border,
        highlight: highlight,
        radius: radius,
      ),
    );
  }
}

class _PixelFramePainter extends CustomPainter {
  const _PixelFramePainter({
    required this.fill,
    required this.border,
    required this.highlight,
    required this.radius,
  });

  final Color fill;
  final Color border;
  final Color highlight;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    IsoPanelDecoration(
            face: fill, trim: border, highlight: highlight, bevel: radius)
        .paintSurface(canvas, size);
  }

  @override
  bool shouldRepaint(_PixelFramePainter oldDelegate) =>
      fill != oldDelegate.fill ||
      border != oldDelegate.border ||
      highlight != oldDelegate.highlight ||
      radius != oldDelegate.radius;
}

class PixelPanel extends StatelessWidget {
  const PixelPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = KitchenPalette.inkSoft,
    this.borderColor = const Color(0x66FFF1D0),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: IsoPanelDecoration(face: color, trim: borderColor),
      child: child,
    );
  }
}

class PixelSticker extends StatelessWidget {
  const PixelSticker({
    super.key,
    required this.source,
    required this.size,
    this.alignment = Alignment.center,
    this.active = false,
  });

  final bool active;
  final Rect source;
  final Size size;
  final Alignment alignment;

  static final Future<ui.Image> _sheet = _loadSheet();

  static Future<ui.Image> _loadSheet() async {
    final data = await rootBundle.load(PixelStickers.asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  @override
  Widget build(BuildContext context) {
    if (source == PixelStickers.action) {
      return SizedBox.fromSize(
          size: size,
          child: DecoratedBox(
              decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: KitchenPalette.butter, width: 2),
            gradient: RadialGradient(
                center: Alignment.topLeft,
                radius: 1.6,
                colors: active
                    ? const [KitchenPalette.cream, KitchenPalette.butter]
                    : const [
                        Color(0xff1f9981),
                        Color(0xff0e534f),
                        Color(0xff221535)
                      ]),
          )));
    }
    if (source == PixelStickers.ticket) {
      return Image.asset('assets/images/ui/iso_ticket.png',
          width: size.width,
          height: size.height,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.none);
    }
    return SizedBox(
      width: size.width,
      height: size.height,
      child: FutureBuilder<ui.Image>(
        future: _sheet,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const SizedBox.shrink();
          return CustomPaint(
            painter: _StickerPainter(
              image: snapshot.data!,
              source: source,
              alignment: alignment,
            ),
          );
        },
      ),
    );
  }
}

class _StickerPainter extends CustomPainter {
  const _StickerPainter({
    required this.image,
    required this.source,
    required this.alignment,
  });

  final ui.Image image;
  final Rect source;
  final Alignment alignment;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = (size.width / source.width).clamp(
      0.0,
      size.height / source.height,
    );
    final dstSize = Size(source.width * scale, source.height * scale);
    final dst = alignment.inscribe(dstSize, Offset.zero & size);
    canvas.drawImageRect(
      image,
      source,
      dst,
      Paint()..filterQuality = FilterQuality.none,
    );
  }

  @override
  bool shouldRepaint(_StickerPainter oldDelegate) =>
      image != oldDelegate.image ||
      source != oldDelegate.source ||
      alignment != oldDelegate.alignment;
}

class PixelButton extends StatefulWidget {
  const PixelButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.semanticLabel,
    this.primary = true,
    this.icon,
    this.width = 300,
    this.height = 84,
  });

  final String label;
  final VoidCallback onPressed;
  final String? semanticLabel;
  final bool primary;
  final IconData? icon;
  final double width;
  final double height;

  @override
  State<PixelButton> createState() => _PixelButtonState();
}

class _PixelButtonState extends State<PixelButton> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  void _activate() {
    if (!_pressed) widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final buttonAsset = widget.primary
        ? PixelNineSliceAssets.primary
        : PixelNineSliceAssets.secondary;
    final centerSlice = widget.primary
        ? PixelNineSliceAssets.primaryCenter
        : PixelNineSliceAssets.secondaryCenter;

    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      label: widget.semanticLabel ?? widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: FocusableActionDetector(
          onShowFocusHighlight: (value) => setState(() => _focused = value),
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                _activate();
                return null;
              },
            ),
          },
          child: GestureDetector(
            onTap: _activate,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            child: Transform.translate(
              offset: Offset(
                  0,
                  _pressed
                      ? 3
                      : _hovered
                          ? -4
                          : 0),
              child: AnimatedScale(
                scale: _hovered ? 1.015 : 1,
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOut,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: widget.width,
                  height: widget.height,
                  decoration: BoxDecoration(
                    boxShadow: [
                      if (_hovered || _focused)
                        BoxShadow(
                          color: (widget.primary
                                  ? KitchenPalette.ember
                                  : KitchenPalette.mint)
                              .withValues(alpha: 0.45),
                          blurRadius: 18,
                          spreadRadius: 2,
                        ),
                      const BoxShadow(
                        color: Color(0x990B0A16),
                        offset: Offset(0, 6),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PixelNineSlice(
                        asset: buttonAsset,
                        centerSlice: centerSlice,
                        size: Size(widget.width, widget.height),
                      ),
                      Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.icon != null) ...[
                              Icon(
                                widget.icon,
                                size: 20,
                                color: widget.primary
                                    ? KitchenPalette.ink
                                    : KitchenPalette.cream,
                              ),
                              const SizedBox(width: 10),
                            ],
                            Text(
                              widget.label,
                              style: TextStyle(
                                color: widget.primary
                                    ? KitchenPalette.ink
                                    : KitchenPalette.cream,
                                fontFamily: 'monospace',
                                fontSize: widget.primary ? 17 : 14,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PixelMeter extends StatelessWidget {
  const PixelMeter({
    super.key,
    required this.value,
    required this.color,
    this.height = 8,
    this.width = double.infinity,
    this.borderColor,
    this.backgroundColor = KitchenPalette.ink,
  });

  final double value;
  final Color color;
  final double height;
  final double width;
  final Color? borderColor;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border.all(
          color: borderColor ?? KitchenPalette.cream.withValues(alpha: 0.4),
          width: 1,
        ),
      ),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: value.clamp(0, 1),
        child: ColoredBox(color: color),
      ),
    );
  }
}
