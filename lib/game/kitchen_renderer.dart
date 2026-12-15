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
  final _fadedPixels = Paint()
    ..isAntiAlias = false
    ..filterQuality = FilterQuality.none;
  final _fixtures = <_Fixture>[];
  final _labels = <String, Paragraph>{};
  final _sprites = <String, Sprite>{};
  final _itemSprites = <String, Sprite>{};
  final _queue = _ServiceQueue();
  @visibleForTesting
  int get visibleCustomers => _queue.people.length + _queue.handoffs.length;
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
          ? game._netOrders.map(
              (o) =>
                  (o.id, o.dishSprite ?? OrderView.defaultDishIconFor(o.label)),
            )
          : game.orders.active.map((o) => (o.id, o.recipe.dishSpriteName)),
      game._deliveries,
      game.elapsed,
      dt,
    );
  }

  Picture? _ground;
  Picture? _room;
  int _revision = -1;
  bool _groundInsideRoom = false;

  bool get _insideRoom =>
      game._followChef &&
      !const {'ferry', 'tram', 'terminal'}.contains(game.level.tileset);

  void _tile(Canvas canvas, String name, Offset center, {Paint? paint}) {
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
        overridePaint: paint ?? _pixels);
  }

  // Continue the tiled floor past the cutaway rails and give the rear of the
  // kitchen full-height walls. This dressing stays outside the collision grid.
  Picture _buildRoom() {
    final iso = game.projection;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final floorPaint = Paint()
      ..isAntiAlias = false
      ..filterQuality = FilterQuality.none
      ..colorFilter =
          const ColorFilter.mode(Color(0x80603d32), BlendMode.srcATop);
    // At close-camera zoom the visible floor extends at most ten tiles beyond
    // the chef after accounting for the HUD offset and the isometric angle.
    const margin = 12;
    for (var y = -margin; y < iso.rows + margin; y++) {
      for (var x = -margin; x < iso.cols + margin; x++) {
        if (game.grid.inside(x, y)) continue;
        _tile(canvas, (x + y).isEven ? 'floor_a' : 'floor_b', iso.center(x, y),
            paint: floorPaint);
      }
    }

    const tile = Grid.tileSize;
    final corner = iso.project(0, 0);
    final wallRows = iso.rows + margin;
    final wallCols = iso.cols + margin;
    _roomWall(
        canvas, corner, iso.project(0, wallRows * tile.toDouble()), wallRows,
        lit: false);
    _roomWall(
        canvas, corner, iso.project(wallCols * tile.toDouble(), 0), wallCols,
        lit: true);
    return recorder.endRecording();
  }

  void _roomWall(Canvas canvas, Offset start, Offset end, int length,
      {required bool lit}) {
    final step = (end - start) / length.toDouble();
    final paint = Paint()..isAntiAlias = false;

    void panel(Offset a, Offset b, double bottom, double top, Color color) {
      canvas.drawPath(
        Path()
          ..addPolygon([
            a.translate(0, -bottom),
            b.translate(0, -bottom),
            b.translate(0, -top),
            a.translate(0, -top),
          ], true),
        paint..color = color,
      );
    }

    panel(start, end, 0, 288,
        lit ? const Color(0xffa37e67) : const Color(0xff866652));
    panel(start, end, 0, 58,
        lit ? const Color(0xff4b6961) : const Color(0xff37534e));
    panel(start, end, 55, 63, const Color(0xff583b34));
    panel(start, end, 61, 64, const Color(0xffce9b6f));
    for (var i = 0; i < length; i++) {
      final a = start + step * i.toDouble();
      final b = a + step;
      panel(a, a + step * .06, 0, 55, const Color(0xff314741));
      for (var height = 66.0; height < 288; height += 18) {
        panel(a, b, height, height + 1,
            lit ? const Color(0xff8e6c57) : const Color(0xff755646));
        final seam = a + step * (height.toInt() % 4 == 0 ? .5 : .04);
        panel(seam, seam + step * .035, height + 1, height + 18,
            lit ? const Color(0xff8e6c57) : const Color(0xff755646));
      }
    }
  }

  late final Path _platform = Path()
    ..moveTo(0, game.grid.rows * 16.0)
    ..relativeLineTo(game.grid.cols * 32.0, game.grid.cols * 16.0)
    ..relativeLineTo(game.grid.rows * 32.0, -game.grid.rows * 16.0)
    ..relativeLineTo(0, 8)
    ..relativeLineTo(-game.grid.rows * 32.0, game.grid.rows * 16.0)
    ..relativeLineTo(-game.grid.cols * 32.0, -game.grid.cols * 16.0)
    ..close();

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
    if (!_insideRoom) {
      c.drawPath(_platform, Paint()..color = const Color(0xff494453));
    }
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
        final station = game._stationByIndex[grid.index(x, y)];
        if (station?.behavior case DispenserBehavior(item: 'plate')) {
          sprite = 'plate_rack_empty';
        }
        _fixtures.add(_Fixture(center, sprite, def.animation, station));
      }
    }
    _ground?.dispose();
    _ground = recorder.endRecording();
    _revision = grid.revision;
    _groundInsideRoom = _insideRoom;
  }

  @override
  void onRemove() {
    _ground?.dispose();
    _room?.dispose();
    for (final label in _labels.values) {
      label.dispose();
    }
    super.onRemove();
  }

  @override
  void render(Canvas canvas) {
    if (_revision != game.grid.revision || _groundInsideRoom != _insideRoom) {
      _prepare();
    }
    _scenery(canvas);
    if (_insideRoom) {
      canvas.drawPicture(_room ??= _buildRoom());
    }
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
      add(
          guest.at.dy,
          1,
          () => _guest(
              canvas, guest.id, guest.at, guest.walking, guest.facesRight));
    }
    for (final handoff in _queue.handoffs) {
      if (handoff.age < 0) continue;
      final at = handoff.at;
      add(at.dy, 1, () {
        _guest(canvas, handoff.delivery.orderId, at, handoff.walking,
            handoff.facesRight,
            opacity: handoff.opacity);
        if (handoff.carrying) {
          _item(canvas, handoff.delivery.dishSprite,
              _guestHands(at, handoff.facesRight), 22,
              opacity: handoff.opacity);
        }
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
      if (station != null) {
        _station(canvas, station, fixture.center);
        _stockLabel(canvas, station, fixture.center);
      }
    }
    while (i < actors.length) {
      actors[i++].draw();
    }
    for (final guest in _queue.people.values) {
      final dish = guest.request;
      if (dish != null) _orderBubble(canvas, guest.at.translate(0, -46), dish);
    }
    for (final handoff in _queue.handoffs) {
      if (handoff.age >= 0) _deliveryEffect(canvas, handoff);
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
      final p = at.translate(-18, rack ? -53 : -8);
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

  void _item(Canvas canvas, String name, Offset center, double size,
      {double opacity = 1}) {
    var sprite = _itemSprites[name];
    if (sprite == null) {
      final sheet = game.manifest.spriteSheetFor(name);
      if (sheet?.image == null) return;
      sprite = _itemSprites[name] = sheet!.sprite(name);
    }
    final paint = opacity == 1
        ? _pixels
        : (_fadedPixels..color = Color.fromRGBO(255, 255, 255, opacity));
    sprite.renderRect(
        canvas, Rect.fromCenter(center: center, width: size, height: size),
        overridePaint: paint);
  }

  void _guest(Canvas canvas, int id, Offset at, bool walking, bool facesRight,
      {double opacity = 1}) {
    final frame = walking ? ((game.elapsed * 9).floor() + id) % 4 : 0;
    canvas.drawOval(Rect.fromCenter(center: at, width: 17, height: 6),
        Paint()..color = Color.fromRGBO(64, 59, 66, opacity / 3));
    if (facesRight) {
      canvas.save();
      canvas.translate(at.dx * 2, 0);
      canvas.scale(-1, 1);
    }
    _item(canvas, 'guest_${id % 4}_$frame', at.translate(0, -16), 38,
        opacity: opacity);
    if (facesRight) canvas.restore();
  }

  Offset _guestHands(Offset at, bool facesRight) =>
      at.translate(facesRight ? 7 : -7, -14);

  void _orderBubble(Canvas canvas, Offset center, String dish) {
    final body = Rect.fromCenter(center: center, width: 27, height: 22);
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius(body, const Radius.circular(4)))
      ..addPolygon([
        Offset(center.dx - 4, body.bottom - 2),
        Offset(center.dx, body.bottom + 5),
        Offset(center.dx + 4, body.bottom - 2),
      ], true);
    outline.fillType = PathFillType.nonZero;
    canvas.drawPath(outline, Paint()..color = const Color(0xff343743));
    canvas.drawRRect(
        RRect.fromRectAndRadius(body.deflate(2), const Radius.circular(2)),
        Paint()..color = const Color(0xfffff0ce));
    _item(canvas, dish, center, 22);
  }

  void _deliveryEffect(Canvas canvas, _Handoff handoff) {
    final dish = handoff.delivery.dishSprite;
    final hands = _guestHands(handoff.at, handoff.facesRight);
    if (!handoff.carrying) {
      final t = handoff.flight;
      final at = Offset.lerp(handoff.spot.counter.translate(0, -28), hands, t)!
          .translate(0, -15 * sin(pi * t));
      _item(canvas, dish, at, 23);
      return;
    }
    final t = handoff.sparkle;
    if (t >= 1) return;
    final paint = Paint()..isAntiAlias = false;
    for (var i = 0; i < 5; i++) {
      final angle = i * 2 * pi / 5 - pi / 2;
      final distance = 10 + 17 * t;
      final at =
          hands.translate(cos(angle) * distance, sin(angle) * distance - 8 * t);
      final radius = i.isEven ? 3.0 : 2.0;
      paint.color =
          (i.isEven ? const Color(0xffffe19a) : const Color(0xffffffff))
              .withValues(alpha: 1 - t);
      canvas.drawRect(
          Rect.fromCenter(center: at, width: radius * 2 + 1, height: 1), paint);
      canvas.drawRect(
          Rect.fromCenter(center: at, width: 1, height: radius * 2 + 1), paint);
    }
  }

  void _plateStock(Canvas canvas, Offset at) {
    final count = min(game.plates.cleanCount, 9);
    final paint = Paint()..isAntiAlias = false;
    for (var i = 0; i < count; i++) {
      final center = at.translate(0, -22.0 - 3 * i);
      canvas.drawOval(Rect.fromCenter(center: center, width: 28, height: 9),
          paint..color = const Color(0xff758b93));
      canvas.drawOval(
          Rect.fromCenter(
              center: center.translate(0, -1), width: 27, height: 7),
          paint..color = const Color(0xfff5ead5));
    }
    if (count > 0) {
      canvas.drawOval(
          Rect.fromCenter(
              center: at.translate(0, -23.0 - 3 * (count - 1)),
              width: 15,
              height: 3),
          paint..color = const Color(0xffc6cbbc));
    }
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
    if (b case DispenserBehavior(item: 'plate')) {
      _plateStock(canvas, at);
    }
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
