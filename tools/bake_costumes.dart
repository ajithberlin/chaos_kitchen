// Run with flutter test tools/bake_costumes.dart. Original animation cells
// supply the pivot for each hand-pixelled accessory, including diagonal poses.
import 'dart:io';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';

const ink = 0xff291637,
    gold = 0xffffbd38,
    light = 0xffffed96,
    mint = 0xff63ffd2;
const clothes = {
  'cat': (0xff8038ac, 0xff492469, 0xff07816e),
  'dog': (0xff259665, 0xff105347, 0xffcc3247),
  'raccoon': (0xffb9dcef, 0xff577297, 0xff365479),
  'chicken': (0xffffbe31, 0xffc66322, 0xff9647b6),
  'human': (0xff337fba, 0xff303d81, 0xff2684b7),
};

void main() {
  test('bake the five wardrobes', () async {
    for (final id in clothes.keys) {
      final codec = await instantiateImageCodec(
          await File('assets/images/characters/$id.png').readAsBytes());
      final im = (await codec.getNextFrame()).image;
      final data = (await im.toByteData(format: ImageByteFormat.rawRgba))!;
      final rec = PictureRecorder();
      final c = Canvas(rec);
      final p = Paint()..isAntiAlias = false;
      c.drawImage(im, Offset.zero, p);
      for (int row = 0; row < 10; row++) {
        for (int col = 0; col < 4; col++) {
          final ox = 48 * col, oy = 48 * row;
          int top = 18, sum = 0, n = 0;
          for (int y = 0; y < 18; y++) {
            for (int x = 0; x < 48; x++) {
              final i = 4 * ((oy + y) * im.width + ox + x);
              if (data.getUint8(i + 3) > 150 && data.getUint8(i + 1) > 160) {
                if (y < top) top = y;
                sum += x;
                n++;
              }
            }
          }
          final cx = (sum / n).round();
          final side = [1, 4, 6, 7, 8, 9].contains(row);
          final back = [2, 5, 7, 9].contains(row);
          final (base, shadow, coat) = clothes[id]!;
          c.save();
          c.translate((ox + cx).toDouble(), (oy + top).toDouble());
          void box(int x, int y, int w, int h, int color) {
            c.drawRect(
                Rect.fromLTWH(
                    x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()),
                p..color = Color(color));
          }

          void gem(int x, int y, int color) {
            box(x - 1, y - 2, 3, 5, ink);
            box(x - 2, y - 1, 5, 3, ink);
            box(x, y - 1, 1, 3, color);
            box(x - 1, y, 3, 1, color);
            box(x, y - 1, 1, 1, 0xffffffff);
          }

          // Hat crown, shaded band and stepped brim.
          box(-8, 0, 17, 7, ink);
          box(-6, -1, 13, 2, ink);
          box(-7, 1, 15, 5, shadow);
          box(-6, 0, 11, 5, base);
          box(-5, 1, 3, 1, light);
          switch (id) {
            case 'cat':
              for (int i = 0; i < 7; i++) {
                box(-7 + i, 1 - i, 15 - i * 2, 2, ink);
                box(-6 + i, 2 - i, 13 - i * 2, 1, base);
              }
              box(-2, -6, 8, 2, ink);
              box(4, -5, 4, 2, ink);
              box(6, -4, 2, 4, gold);
              box(0, -5, 5, 1, base);
              box(-4, -1, 2, 2, 0xffca86ed);
            case 'dog':
              for (int i = 0; i < 7; i++) {
                box(-6 + 2 * i, -i, 13 - i, 2, ink);
                box(-5 + 2 * i, 1 - i, 11 - i, 1, base);
              }
              for (int i = 0; i < 8; i++) {
                box(4 + i, 2 - i, 4, 2, i.isEven ? light : gold);
              }
            case 'raccoon':
              box(-3, -5, 7, 6, ink);
              box(-2, -4, 5, 5, base);
              box(1, -4, 2, 5, shadow);
              box(-4, -5, 9, 2, ink);
              box(-3, -5, 7, 1, light);
              for (final x in [-6, 0, 6]) {
                box(x, 3, 2, 2, shadow);
                box(x, 3, 1, 1, 0xffffffff);
              }
            case 'chicken':
              for (final x in [-8, -4, 0, 4, 8]) {
                final y = x == 0 ? -5 : -3;
                box(x - 1, y, 3, 7, ink);
                box(x, y + 1, 1, 6, gold);
                box(x - 1, y, 2, 2, light);
              }
              box(-8, 1, 17, 3, gold);
              gem(0, 1, 0xffff4477);
            case 'human':
              box(-8, -3, 17, 4, ink);
              box(-7, -2, 15, 5, base);
              box(-6, -1, 3, 4, 0xff75b8ef);
              box(-9, -4, 19, 2, ink);
              box(-8, -4, 17, 1, gold);
              for (int i = 0; i < 5; i++) {
                box(5 + i, -i, 3, 2, 0xfffb4164);
              }
          }
          box(-10, 6, 21, 3, ink);
          box(-12, 7, 25, 1, ink);
          box(-9, 6, 19, 2, shadow);
          box(-7, 5, 15, 2, gold);
          box(-6, 5, 9, 1, light);
          gem(side ? -5 : 0, 6, id == 'raccoon' ? 0xfff44661 : mint);
          // Keep paws, feet and tail free. Follow the body independently of hat bob.
          final x = (id == 'raccoon' && row < 6 ? 21 : 23) - cx;
          final y = (id == 'human'
                  ? 32
                  : id == 'chicken'
                      ? 33
                      : 35) +
              (row >= 3 && row <= 5 || row >= 8 ? 1 : 0) -
              top;
          final w = side ? 4 : 5;
          box(x - w, y, 2 * w + 1, 6, shadow);
          box(x - w + 1, y, 2 * w - 1, 5, coat);
          box(x - w, y + 5, 2 * w + 1, 1, gold);
          box(x - w - 1, y - 1, 2 * w + 3, 2, id == 'dog' ? 0xffff4659 : base);
          if (!back) {
            final a = x - (side ? 2 : 0);
            gem(a, y + 1, id == 'raccoon' ? 0xfffe365e : gold);
            if (id == 'human') {
              for (final k in [-2, 0, 2]) {
                box(x + k, y + 3, 1, 2, 0xffc5faff);
              }
            }
          } else {
            box(x - 2, y + 1, 2, 2, light);
            box(x + 1, y + 1, 2, 2, gold);
          }
          c.restore();
        }
      }
      final result = await rec.endRecording().toImage(im.width, im.height);
      await File('assets/images/characters/oz_$id.png').writeAsBytes(
          (await result.toByteData(format: ImageByteFormat.png))!
              .buffer
              .asUint8List());
      if (id == 'cat') {
        final icon = PictureRecorder();
        final canvas = Canvas(icon);
        canvas.drawColor(const Color(0xff123d3c), BlendMode.src);
        canvas.drawImageRect(result, const Rect.fromLTWH(0, 0, 48, 48),
            const Rect.fromLTWH(0, -40, 1024, 1024), p);
        final image = await icon.endRecording().toImage(1024, 1024);
        await File('assets/logo/oz_icon.png').writeAsBytes(
            (await image.toByteData(format: ImageByteFormat.png))!
                .buffer
                .asUint8List());
        image.dispose();
      }
      result.dispose();
      im.dispose();
      codec.dispose();
    }
  });
}
