part of 'chaos_kitchen_game.dart';

/// Simulation components update in grid space. The camera paints them once,
/// interleaved with fixtures at their projected ground-contact points.
class _KitchenWorld extends World {
  @override
  void renderFromCamera(Canvas canvas) {
    for (final kitchen in children.whereType<KitchenRenderer>()) {
      kitchen.render(canvas);
    }
  }
}

class _Fixture {
  _Fixture(this.center, this.sprite, this.animation, this.station);
  final Offset center;
  final String sprite;
  final TileAnimation? animation;
  final Station? station;
}

class KitchenRenderer extends PositionComponent
    with HasGameReference<ChaosKitchenGame> {
  final _pixels = Paint()
    ..isAntiAlias = false
    ..filterQuality = FilterQuality.none;
  final _fixtures = <_Fixture>[];
  final _labels = <String, Paragraph>{};
  final _sprites = <String, Sprite>{};
  final _queue = _ServiceQueue();
  @visibleForTesting
  int get visibleCustomers => _queue.people.length;
  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _queue.place(game);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _queue.advance(
        game.isClient
            ? game._netOrders.map((o) => o.id)
            : game.orders.active.map((o) => o.id),
        dt);
  }

  Picture? _ground;
  int _revision = -1;

  void _tile(Canvas canvas, String name, Offset center) {
    final sheet = game.manifest.sheets['iso_${game.level.tileset}'];
    if (sheet?.image == null || !sheet!.has(name)) {
      final diamond = Path()
        ..moveTo(center.dx, center.dy - 16)
        ..relativeLineTo(32, 16)
        ..relativeLineTo(-32, 16)
        ..relativeLineTo(-32, -16)
        ..close();
      final color =
          ContentDatabase.instance?.tiles.maybe(name)?.fallbackColorArgb;
      canvas.drawPath(diamond, Paint()..color = Color(color ?? 0xff8c8276));
      return;
    }
    final sprite = _sprites.putIfAbsent(name, () => sheet.sprite(name));
    sprite.renderRect(
        canvas, Rect.fromLTWH(center.dx - 32, center.dy - 48, 64, 64),
        overridePaint: _pixels);
  }

  void _prepare() {
    final grid = game.grid;
    final iso = game.projection;
    final recorder = PictureRecorder();
    final c = Canvas(recorder);
    if (game.level.tileset == 'ferry') {
      // Pixel ripples extend beyond the hull at every supported camera zoom.
      final paint = Paint()..isAntiAlias = false;
      final sea = Random(853);
      final bounds = iso.bounds.inflate(320);
      for (var i = 0; i < 550; i++) {
        final x =
            (bounds.left + sea.nextDouble() * bounds.width).floorToDouble();
        final y =
            (bounds.top + sea.nextDouble() * bounds.height).floorToDouble();
        final width = 5.0 + sea.nextInt(14);
        paint.color =
            i.isEven ? const Color(0xff305061) : const Color(0xff284958);
        c.drawRect(Rect.fromLTWH(x, y, width, 2), paint);
        c.drawRect(Rect.fromLTWH(x + width, y - 2, 4, 2), paint);
      }
    }
    final platform = Path()
      ..moveTo(0, grid.rows * 16.0)
      ..relativeLineTo(grid.cols * 32.0, grid.cols * 16.0)
      ..relativeLineTo(grid.rows * 32.0, -grid.rows * 16.0)
      ..relativeLineTo(0, 8)
      ..relativeLineTo(-grid.rows * 32.0, grid.rows * 16.0)
      ..relativeLineTo(-grid.cols * 32.0, -grid.cols * 16.0)
      ..close();
    c.drawPath(platform, Paint()..color = const Color(0xff494453));
    for (final cell in _queue.deck) {
      _tile(c, "queue_deck", cell);
    }
    _fixtures.clear();
    for (var d = 0; d < grid.rows + grid.cols - 1; d++) {
      for (var y = max(0, d - grid.cols + 1); y <= min(d, grid.rows - 1); y++) {
        final x = d - y;
        final id = grid.at(x, y);
        final center = iso.center(x, y);
        _tile(c, id == 'floor_b' || d.isOdd ? 'floor_b' : 'floor_a', center);
        if (id == 'floor_a' || id == 'floor_b') continue;
        final def = ContentDatabase.instance!.tiles.byId(id);
        if (id == 'rail_cart' || id == 'rail_track') {
          _tile(c, 'rail_track', center);
          continue;
        }
        var sprite = def.sprite;
        if (id == 'wall') {
          if (x == grid.cols - 1 || y == grid.rows - 1) {
            sprite = 'wall_low';
          } else if (d % 5 == 3) {
            sprite = 'wall_herbs';
          } else if (d % 4 == 1) {
            sprite = 'wall_light';
          }
        }
        _fixtures.add(_Fixture(center, sprite, def.animation,
            game._stationByIndex[grid.index(x, y)]));
      }
    }
    _ground?.dispose();
    _ground = recorder.endRecording();
    _revision = grid.revision;
  }

  @override
  void onRemove() {
    _ground?.dispose();
    for (final label in _labels.values) {
      label.dispose();
    }
    super.onRemove();
  }

  @override
  void render(Canvas canvas) {
    if (_revision != game.grid.revision) _prepare();
    _scenery(canvas);
    canvas.drawPicture(_ground!);
    final actors =
        <({double depth, int layer, int serial, void Function() draw})>[];
    void add(double depth, int layer, void Function() draw) => actors
        .add((depth: depth, layer: layer, serial: actors.length, draw: draw));
    for (final actor in game.world.children.whereType<PositionComponent>()) {
      if (actor is! Player &&
          actor is! GameAnimationEffect &&
          actor is! ThrownItem) {
        continue;
      }
      var foot = game.projection.project(actor.x, actor.y);
      var lift = 0.0;
      if (actor is Player) {
        lift = 18;
      } else if (actor is ThrownItem) {
        lift = actor.heightAboveGround;
      } else if (actor is GameAnimationEffect) {
        if (actor.effectId == 'dirt_sprint') {
          foot = game.projection.project(actor.x, actor.y - 8);
        } else {
          lift = actor.effectId == 'sprint_wind' ? 18 : 27;
        }
      }
      add(foot.dy, actor.priority, () {
        if (actor is Player) _chefMarker(canvas, actor, foot);
        canvas.save();
        canvas.translate(foot.dx - actor.x, foot.dy - actor.y - lift);
        actor.renderTree(canvas);
        canvas.restore();
      });
    }
    for (final guest in _queue.people.values) {
      final frame =
          guest.walking ? ((game.elapsed * 8).floor() + guest.id) % 4 : 0;
      add(guest.at.dy, 1, () {
        canvas.drawOval(Rect.fromCenter(center: guest.at, width: 17, height: 6),
            Paint()..color = const Color(0x55403b42));
        _item(canvas, 'guest_${guest.id % 4}_$frame',
            guest.at.translate(0, -16), 38);
      });
    }
    for (final belt in game._belts) {
      final item = belt.item;
      if (item == null) continue;
      final drive = belt.behavior as ConveyorBehavior;
      final phase = belt.progress.clamp(0.0, 1.0);
      final center = game.projection.center(belt.gx, belt.gy);
      final at = center.translate((drive.dx - drive.dy) * 32 * phase,
          (drive.dx + drive.dy) * 16 * phase);
      add(at.dy, 1,
          () => _item(canvas, item.spriteName, at.translate(0, -22), 25));
    }
    for (final cart in game.carts) {
      final pos = cart.position(game.transportTime);
      final at = game.projection.project(pos.dx, pos.dy);
      add(at.dy, 0, () {
        _tile(canvas, 'rail_cart', at);
        final item = cart.station.item;
        if (item != null) {
          _item(canvas, item.spriteName, at.translate(0, -23), 25);
        }
      });
    }
    for (final gate in game.gates.values) {
      final foot = game.projection.center(gate.col, gate.row);
      final closed = game.gateClosed(gate);
      add(foot.dy, -2,
          () => _tile(canvas, closed ? 'gate_closed' : 'gate_open', foot));
    }
    for (final drop in game.floorItems) {
      final at = game.projection.center(drop.gx, drop.gy);
      add(at.dy, -1,
          () => _item(canvas, drop.item.spriteName, at.translate(0, -5), 22));
    }
    for (final idx in game.fire.burning) {
      final at =
          game.projection.center(idx % game.grid.cols, idx ~/ game.grid.cols);
      add(at.dy, 3, () {
        _tile(canvas, 'flame_${(game.elapsed * 7).floor() % 4}', at);
        final fraction = game.fire.extinguishFraction(idx);
        if (fraction > 0) {
          _bar(canvas, at.translate(0, -47), fraction, const Color(0xff78d6e5));
        }
      });
    }
    actors.sort((a, b) {
      final order = a.depth.compareTo(b.depth);
      if (order != 0) return order;
      final layer = a.layer.compareTo(b.layer);
      return layer == 0 ? a.serial.compareTo(b.serial) : layer;
    });
    var i = 0;
    for (final fixture in _fixtures) {
      while (i < actors.length && actors[i].depth < fixture.center.dy) {
        actors[i++].draw();
      }
      final animation = fixture.animation;
      final clock = fixture.station?.behavior is ConveyorBehavior
          ? game.transportTime
          : game.elapsed;
      final sprite = animation == null ||
              animation.frames.isEmpty ||
              !animation.fps.isFinite ||
              animation.fps <= 0
          ? fixture.sprite
          : animation.frames[
              (clock * animation.fps).floor() % animation.frames.length];
      final station = fixture.station;
      final cutting = station != null &&
          station.tileDef.id == 'cutting_board' &&
          game._desiredStationEffects[
                  game.grid.index(station.gx, station.gy)] ==
              'knife_cutting';
      _tile(canvas, cutting ? 'board_busy' : sprite, fixture.center);
      if (station != null) _station(canvas, station, fixture.center);
    }
    while (i < actors.length) {
      actors[i++].draw();
    }
    for (final station in game.stations) {
      if (station.behavior is DispenserBehavior || game._isWasher(station)) {
        _stockLabel(
            canvas, station, game.projection.center(station.gx, station.gy));
      }
    }
  }

  void _scenery(Canvas canvas) {
    final theme = game.level.tileset;
    if (theme != 'tram' && theme != 'terminal') return;
    final sheet = game.manifest.sheets['transit_scenery'];
    if (sheet?.image == null) return;
    final view = game.camera.visibleWorldRect;
    final span = view.height;
    if (span <= 0) return;
    for (final layer in ['far', 'near']) {
      final sprite = sheet!.sprite('${theme}_$layer');
      final drift = theme == 'tram' ? (layer == 'far' ? 7.0 : 36.0) : 0.0;
      final offset = (game.transportTime * drift +
              view.left * (layer == 'far' ? .12 : .25)) %
          span;
      for (var x = view.left - offset; x < view.right; x += span) {
        sprite.renderRect(canvas, Rect.fromLTWH(x, view.top, span + .5, span),
            overridePaint: _pixels);
      }
    }
  }

  void _stockLabel(Canvas canvas, Station station, Offset at) {
    final b = station.behavior;
    final rack = b is DispenserBehavior && b.item == 'plate';
    if (rack || game._isWasher(station)) {
      final text = rack
          ? '${game.plates.cleanCount} clean'
          : '${game.plates.dirtyTotal} dirty';
      final label = _labels.putIfAbsent(text, () {
        final builder = ParagraphBuilder(
            ParagraphStyle(fontSize: 8, textAlign: TextAlign.center))
          ..pushStyle(TextStyle(color: const Color(0xfffff0ce), fontSize: 8))
          ..addText(text);
        return builder.build()..layout(const ParagraphConstraints(width: 36));
      });
      final p = at.translate(-18, -8);
      canvas.drawRect(
          p & const Size(36, 10), Paint()..color = const Color(0xff343743));
      canvas.drawParagraph(label, p);
    }
  }

  void _chefMarker(Canvas canvas, Player chef, Offset at) {
    canvas.drawOval(Rect.fromCenter(center: at, width: 28, height: 12),
        Paint()..color = const Color(0x65322d35));
    final facing = chef.facingCardinal;
    final direction = Offset(facing.x - facing.y, (facing.x + facing.y) / 2);
    final tip = at + direction * 20;
    final side = Offset(-direction.dy, direction.dx) * 3;
    final base = at + direction * 13;
    canvas.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(base.dx + side.dx, base.dy + side.dy)
          ..lineTo(base.dx - side.dx, base.dy - side.dy)
          ..close(),
        Paint()
          ..color = kPlayerColors[chef.playerIndex % kPlayerColors.length]);
  }

  void _item(Canvas canvas, String name, Offset center, double size) {
    final sheet = game.manifest.spriteSheetFor(name);
    if (sheet?.image == null) return;
    sheet!.sprite(name).renderRect(
        canvas, Rect.fromCenter(center: center, width: size, height: size),
        overridePaint: _pixels);
  }

  void _bar(Canvas c, Offset at, double fraction, Color color) {
    final r = Rect.fromCenter(center: at, width: 32, height: 5);
    c.drawRect(r, Paint()..color = const Color(0xff292938));
    c.drawRect(
        Rect.fromLTWH(r.left + 1, r.top + 1, 30 * fraction.clamp(0, 1), 3),
        Paint()..color = color);
  }

  void _station(Canvas canvas, Station station, Offset at) {
    final item = station.item;
    final b = station.behavior;
    if (item != null && b is! ConveyorBehavior) {
      final bob = station.cooking ? (game.elapsed * 6).floor() % 2 : 0;
      final spot = at.translate(0, -30.0 - bob);
      _item(canvas, item.spriteName, spot, 25);
      if (station.cooking) {
        _item(canvas, 'sizzle_${(game.elapsed * 6).floor() % 4}',
            spot.translate(0, -9), 24);
      }
    }
    if (b is ProcessorBehavior && station.progress > 0) {
      _bar(canvas, at.translate(0, -43), station.progress,
          const Color(0xff90d99a));
    }
    if (station.cooking && item?.itemId != null) {
      final stages = game._cookStagesFor(item!.itemId!);
      if (stages != null && stages.isNotEmpty) {
        final ready = station.progress >= stages.first.at;
        final warning = stages.any((s) => s.warn && station.progress >= s.at);
        _bar(
            canvas,
            at.translate(0, -43),
            station.progress / stages.last.at,
            Color(warning
                ? 0xfff07456
                : ready
                    ? 0xffffd077
                    : 0xff90d99a));
      }
    }
  }
}
