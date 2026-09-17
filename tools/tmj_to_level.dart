import 'dart:convert';
import 'dart:io';

/// Converts a Tiled JSON map export (`assets/maps/*.json`, format v1.10) into
/// a runtime level JSON (`assets/content/levels/*.json` shape).
///
/// Usage:
///
///   dart run tools/tmj_to_level.dart <input.tmj.json> \
///     --out assets/content/levels/<id>.json \
///     [--level-id 2-1] [--name "My Level"] [--tileset kitchen]
///
/// Pipeline:
///   1. Tile layers are merged into one grid. Precedence per cell (highest
///      first): Structures > Overhead > Decor > Ground. The first non-zero gid
///      in that order wins; a cell that is zero everywhere becomes `floor_a`.
///      Structures wins so gameplay tiles (walls, stations) are never hidden
///      by decorative overlays; Ground is the base floor beneath everything.
///   2. gid -> sprite name via the tileset's JSON sidecar (located next to the
///      tileset image, e.g. `assets/images/tiles/<name>.json`), inverting the
///      `name -> [col, row]` map: `gid = firstgid + col + row * columns`.
///   3. sprite name -> tile id via the tile registry (`assets/content/tiles/`)
///      `sprite` fields; if no tile uses the sprite, a tile whose id equals
///      the sprite name; otherwise the gid is reported as unmapped and the
///      cell falls back to `floor_a` (decor-only art).
///   4. Legend chars are stable: chars already used for a tile id in the
///      existing level files are reused; new tile ids get an unused
///      letter/punctuation char. `1`/`2` (and further digits) are reserved
///      for player spawns.
///   5. Tiled object layers: objects named/typed `spawn` become spawn chars,
///      `mover`/`door` become movers entries, `decor` becomes decor entries.
///      Object x/y are pixels and are divided by tilewidth/tileheight.
///
/// Gameplay fields (duration, orderPool, ...) are filled with defaults and a
/// `_todo` marker so a human finishes tuning them; the content validator will
/// still pass on the generated file.
library;

const _layerPrecedence = ['Structures', 'Overhead', 'Decor', 'Ground'];

/// Chars that may be allocated to new tile ids, in allocation order. Digits
/// are reserved for spawns and `.`/`#` are expected to come from reuse.
const _charPool =
    'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ,;:!?@\$%&*+-=~^<>';

void main(List<String> args) {
  final cli = _Cli.parse(args);

  final inputFile = File(cli.inputPath);
  if (!inputFile.existsSync()) {
    stderr.writeln('input not found: ${cli.inputPath}');
    exitCode = 1;
    return;
  }
  final tmj = jsonDecode(inputFile.readAsStringSync()) as Map<String, dynamic>;

  final width = tmj['width'] as int;
  final height = tmj['height'] as int;
  final tileWidth = (tmj['tilewidth'] as num?)?.toInt() ?? 32;
  final tileHeight = (tmj['tileheight'] as num?)?.toInt() ?? 32;

  final registry = _TileRegistry.load(cli.contentRoot);
  final knownChars = _knownLegendChars(cli.contentRoot);

  // gid -> sprite name, across all tilesets.
  final resolver = _GidResolver(tmj, cli.inputPath);

  // Ordered tile layers: named precedence first, any other tilelayers after.
  final tileLayers = (tmj['layers'] as List? ?? const [])
      .whereType<Map>()
      .where((l) => l['type'] == 'tilelayer')
      .map((l) => l.cast<String, dynamic>())
      .toList();
  tileLayers.sort((a, b) {
    int rank(Map<String, dynamic> l) {
      final i = _layerPrecedence.indexOf(l['name'] as String? ?? '');
      return i < 0 ? _layerPrecedence.length : i;
    }

    return rank(a).compareTo(rank(b));
  });

  final warnings = <String>[];
  final unmappedGids = <int>{};
  final tileIds = <String?>[]; // per cell, null = nothing resolved

  for (var i = 0; i < width * height; i++) {
    int gid = 0;
    for (final layer in tileLayers) {
      final data = layer['data'] as List;
      final raw = (data[i] as num).toInt() & 0x1FFFFFFF; // strip flip bits
      if (raw != 0) {
        gid = raw;
        break;
      }
    }
    if (gid == 0) {
      tileIds.add('floor_a');
      continue;
    }
    final sprite = resolver.spriteFor(gid);
    if (sprite == null) {
      unmappedGids.add(gid);
      tileIds.add('floor_a');
      continue;
    }
    final tileId = registry.tileIdFor(sprite);
    if (tileId == null) {
      unmappedGids.add(gid);
      warnings.add('sprite "$sprite" (gid $gid) has no tile id; '
          'using floor_a');
      tileIds.add('floor_a');
      continue;
    }
    tileIds.add(tileId);
  }

  // Object layers: spawns / movers / doors / decor.
  final spawns = <List<int>>[];
  final movers = <Map<String, dynamic>>[];
  final decor = <Map<String, dynamic>>[];
  var moverCount = 0;
  for (final layer in (tmj['layers'] as List? ?? const [])
      .whereType<Map>()
      .where((l) => l['type'] == 'objectgroup')) {
    for (final obj in (layer['objects'] as List? ?? const [])
        .whereType<Map>()) {
      final o = obj.cast<String, dynamic>();
      final props = _objectProperties(o);
      final kind =
          ((o['type'] as String?)?.isNotEmpty == true ? o['type'] : o['name'])
                  ?.toString()
                  .toLowerCase() ??
              '';
      final tx = ((o['x'] as num?) ?? 0) ~/ tileWidth;
      final ty = ((o['y'] as num?) ?? 0) ~/ tileHeight;
      switch (kind) {
        case 'spawn':
          spawns.add([tx, ty]);
        case 'mover':
          moverCount++;
          final entry = <String, dynamic>{
            'id': (o['name'] as String?)?.isNotEmpty == true
                ? o['name'] as String
                : 'mover_$moverCount',
            'kind': 'mover',
            if (props['sprite'] != null) 'sprite': props['sprite'],
            'size': [
              (((o['width'] as num?) ?? tileWidth) / tileWidth).round().clamp(1, 99),
              (((o['height'] as num?) ?? tileHeight) / tileHeight).round().clamp(1, 99),
            ],
            'path': _parsePointList(props['path']) ?? [[tx, ty]],
            'speed': (props['speed'] as num?)?.toDouble() ?? 1.5,
            'loop': props['loop']?.toString() ?? 'pingpong',
            'collision': props['collision']?.toString() ?? 'solid',
            if (props['station'] != null)
              'station': {'ref': props['station'].toString()},
          };
          movers.add(entry);
        case 'door':
          moverCount++;
          movers.add({
            'id': (o['name'] as String?)?.isNotEmpty == true
                ? o['name'] as String
                : 'door_$moverCount',
            'kind': 'door',
            'tiles': _parsePointList(props['tiles']) ?? [[tx, ty]],
            'rule': {
              'type': 'timer',
              'period': (props['period'] as num?)?.toDouble() ?? 12.0,
              'openFor': (props['openFor'] as num?)?.toDouble() ?? 6.0,
            },
          });
        case 'decor':
          final effect = props['effect']?.toString();
          if (effect == null) {
            warnings.add('decor object at ($tx,$ty) has no "effect" property; '
                'skipped');
            continue;
          }
          decor.add({
            'effect': effect,
            'at': [tx, ty],
            'loop': props['loop'] as bool? ?? true,
            'priority': (props['priority'] as num?)?.toInt() ?? 5,
            'mirror': props['mirror'] as bool? ?? false,
          });
        default:
          warnings.add('unknown object "$kind" at ($tx,$ty); skipped');
      }
    }
  }

  // Spawn fallback: without spawn objects the level would fail validation
  // ("no spawn tiles"), so place two spawns on the walkable row nearest the
  // vertical middle.
  if (spawns.isEmpty) {
    final placed = _autoPlaceSpawns(tileIds, width, height, registry);
    if (placed != null) {
      spawns.addAll(placed);
      warnings.add('no spawn objects found; auto-placed spawns at '
          '${placed.map((p) => '(${p[0]},${p[1]})').join(' and ')}');
    } else {
      warnings.add('no spawn objects found and no row with two walkable '
          'tiles; level will fail validation');
    }
  }

  // Legend: reuse known chars per tile id, allocate fresh chars otherwise.
  final usedIds = <String>{...tileIds.nonNulls};
  final charByTile = <String, String>{};
  final takenChars = <String>{};
  for (final id in usedIds.toList()..sort()) {
    final known = knownChars[id];
    if (known != null && !takenChars.contains(known)) {
      charByTile[id] = known;
      takenChars.add(known);
    }
  }
  final pool = _charPool.split('').iterator..moveNext();
  String nextChar() {
    while (takenChars.contains(pool.current)) {
      if (!pool.moveNext()) {
        throw StateError('ran out of legend characters');
      }
    }
    return pool.current;
  }

  for (final id in usedIds.toList()..sort()) {
    if (charByTile.containsKey(id)) continue;
    final ch = nextChar();
    charByTile[id] = ch;
    takenChars.add(ch);
  }

  final legend = <String, dynamic>{};
  final map = <String>[];
  final spawnChars = '123456789';
  for (var y = 0; y < height; y++) {
    final row = StringBuffer();
    for (var x = 0; x < width; x++) {
      final spawnIndex = spawns.indexWhere((p) => p[0] == x && p[1] == y);
      if (spawnIndex >= 0 && spawnIndex < spawnChars.length) {
        row.write(spawnChars[spawnIndex]);
        continue;
      }
      row.write(charByTile[tileIds[y * width + x]] ?? '.');
    }
    map.add(row.toString());
  }
  // Legend in first-use order so it reads like the map.
  final seenIds = <String>{};
  for (final row in map) {
    for (final ch in row.split('')) {
      final spawnIndex = spawnChars.indexOf(ch);
      if (spawnIndex >= 0 && spawnIndex < spawns.length) {
        legend[ch] = 'spawn';
        continue;
      }
      final id = charByTile.entries
          .where((e) => e.value == ch)
          .map((e) => e.key)
          .firstOrNull;
      if (id != null && seenIds.add(id)) legend[ch] = id;
    }
  }

  final output = <String, dynamic>{
    '_generated':
        'tmj_to_level.dart from ${cli.inputPath} — do not edit by hand; '
            're-run the tool instead',
    '_todo': 'Fill in orderPool, duration, starThresholds and orderInterval '
        'for this level; the generated defaults are placeholders.',
    'id': cli.levelId,
    'name': cli.name ?? _titleFromFilename(cli.inputPath),
    'tileset': cli.tileset,
    'legend': legend,
    'map': map,
    'duration': 150,
    'starThresholds': [150, 300, 450],
    'orderPool': <String>[],
    'orderInterval': {'start': 14.0, 'end': 9.0},
    'hazards': {
      'fire': {'enabled': false, 'startTime': 0.0},
    },
    'boss': {'isBoss': false, 'rushTime': 150.0},
    'movers': movers,
    'decor': decor,
  };

  final outFile = File(cli.outPath);
  outFile.parent.createSync(recursive: true);
  outFile.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(output)}\n');

  final converted = width * height - unmappedGids.length;
  stdout.writeln('Converted ${cli.inputPath} -> ${cli.outPath}');
  stdout.writeln('  tiles: $width x $height = ${width * height} cells, '
      '$converted resolved, ${unmappedGids.length} unmapped gids'
      '${unmappedGids.isEmpty ? '' : ': ${(unmappedGids.toList()..sort()).join(', ')}'}');
  stdout.writeln('  spawns: ${spawns.length}, '
      'movers/doors: ${movers.length}, decor: ${decor.length}');
  for (final w in warnings) {
    stdout.writeln('  warning: $w');
  }
}

class _Cli {
  _Cli({
    required this.inputPath,
    required this.outPath,
    required this.levelId,
    required this.tileset,
    this.name,
    this.contentRoot = 'assets/content',
  });

  final String inputPath;
  final String outPath;
  final String levelId;
  final String tileset;
  final String? name;
  final String contentRoot;

  static _Cli parse(List<String> args) {
    String? input, out, levelId, name, tileset, contentRoot;
    for (var i = 0; i < args.length; i++) {
      String value(String flag) {
        if (i + 1 >= args.length) {
          stderr.writeln('missing value for $flag');
          exit(64);
        }
        return args[++i];
      }

      switch (args[i]) {
        case '--out':
          out = value('--out');
        case '--level-id':
          levelId = value('--level-id');
        case '--name':
          name = value('--name');
        case '--tileset':
          tileset = value('--tileset');
        case '--content-root':
          contentRoot = value('--content-root');
        case '-h' || '--help':
          stdout.writeln('Usage: dart run tools/tmj_to_level.dart '
              '<input.tmj.json> --out <level.json> '
              '[--level-id 2-1] [--name "My Level"] [--tileset kitchen]');
          exit(0);
        default:
          if (args[i].startsWith('-')) {
            stderr.writeln('unknown flag: ${args[i]}');
            exit(64);
          }
          input = args[i];
      }
    }
    if (input == null || out == null) {
      stderr.writeln('Usage: dart run tools/tmj_to_level.dart '
          '<input.tmj.json> --out <level.json> '
          '[--level-id 2-1] [--name "My Level"] [--tileset kitchen]');
      exit(64);
    }
    return _Cli(
      inputPath: input,
      outPath: out,
      levelId: levelId ?? '0-0',
      tileset: tileset ?? 'kitchen',
      name: name,
      contentRoot: contentRoot ?? 'assets/content',
    );
  }
}

/// The subset of the tile registry this converter needs: sprite -> tile id
/// and walkability (for spawn auto-placement).
class _TileRegistry {
  _TileRegistry._(this.tileIdBySprite, this.walkable);

  final Map<String, String> tileIdBySprite;
  final Map<String, bool> walkable;

  static _TileRegistry load(String contentRoot) {
    final bySprite = <String, String>{};
    final walkable = <String, bool>{};
    final dir = Directory('$contentRoot/tiles');
    if (!dir.existsSync()) {
      stderr.writeln('warning: no tile registry at ${dir.path}');
      return _TileRegistry._(bySprite, walkable);
    }
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    for (final file in files) {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map) continue;
      for (final t in (decoded['tiles'] as List? ?? const [])
          .whereType<Map>()) {
        final id = t['id']?.toString();
        final sprite = t['sprite']?.toString();
        if (id == null) continue;
        walkable[id] = t['walkable'] as bool? ?? false;
        if (sprite != null) bySprite.putIfAbsent(sprite, () => id);
      }
    }
    return _TileRegistry._(bySprite, walkable);
  }

  /// Sprite name -> tile id: prefer the tile whose `sprite` field matches,
  /// then a tile whose id equals the sprite name.
  String? tileIdFor(String sprite) {
    final bySprite = tileIdBySprite[sprite];
    if (bySprite != null) return bySprite;
    if (walkable.containsKey(sprite)) return sprite;
    return null;
  }

  bool isWalkable(String tileId) => walkable[tileId] ?? false;
}

/// Resolves gids to sprite names using the tileset JSON sidecars.
class _GidResolver {
  _GidResolver(Map<String, dynamic> tmj, String inputPath) {
    final tilesets = (tmj['tilesets'] as List? ?? const [])
        .whereType<Map>()
        .map((t) => t.cast<String, dynamic>())
        .toList()
      ..sort((a, b) =>
          (a['firstgid'] as int).compareTo(b['firstgid'] as int));
    final inputDir = _dirname(inputPath);
    for (final ts in tilesets) {
      final firstgid = (ts['firstgid'] as num).toInt();
      final columns = (ts['columns'] as num?)?.toInt() ?? 1;
      final image = ts['image']?.toString();
      if (image == null) continue;
      final sidecar = _findSidecar(inputDir, image);
      if (sidecar == null) {
        stderr.writeln('warning: no sidecar for tileset image $image; '
            'gids from it will be unmapped');
        continue;
      }
      final decoded = jsonDecode(sidecar.readAsStringSync());
      if (decoded is! Map) continue;
      final tiles = decoded['tiles'];
      if (tiles is! Map) continue;
      tiles.forEach((name, cell) {
        if (cell is List && cell.length >= 2) {
          final col = (cell[0] as num).toInt();
          final row = (cell[1] as num).toInt();
          _spriteByGid[firstgid + col + row * columns] = name.toString();
        }
      });
    }
  }

  final Map<int, String> _spriteByGid = {};

  String? spriteFor(int gid) => _spriteByGid[gid];

  /// The sidecar sits next to the tileset image (same path, .json extension).
  /// Falls back to `assets/images/tiles/<basename>.json` from the CWD so the
  /// tool also works when the image path is stale.
  static File? _findSidecar(String inputDir, String image) {
    final base = image.endsWith('.png')
        ? image.substring(0, image.length - 4)
        : image;
    final primary = File(_normalizePath('$inputDir/$base.json'));
    if (primary.existsSync()) return primary;
    final fallback =
        File('assets/images/tiles/${base.split('/').last}.json');
    return fallback.existsSync() ? fallback : null;
  }
}

/// Tile id -> legend char, harvested from the existing level files so new
/// levels reuse the established chars (`#` wall, `.` floor_a, ...).
Map<String, String> _knownLegendChars(String contentRoot) {
  final result = <String, String>{};
  final dir = Directory('$contentRoot/levels');
  if (!dir.existsSync()) return result;
  final files = dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! Map) continue;
    final legend = decoded['legend'];
    if (legend is! Map) continue;
    legend.forEach((ch, id) {
      if (id == 'spawn') return;
      result.putIfAbsent(id.toString(), () => ch.toString());
    });
  }
  return result;
}

Map<String, dynamic> _objectProperties(Map<String, dynamic> object) {
  final props = <String, dynamic>{};
  for (final p
      in (object['properties'] as List? ?? const []).whereType<Map>()) {
    final name = p['name']?.toString();
    if (name != null) props[name] = p['value'];
  }
  return props;
}

/// Parses a Tiled custom property like `"4,3;9,3"` into `[[4,3],[9,3]]`.
List<List<int>>? _parsePointList(Object? value) {
  if (value == null) return null;
  final points = <List<int>>[];
  for (final pair in value.toString().split(';')) {
    final parts = pair.split(',');
    if (parts.length != 2) return null;
    final x = num.tryParse(parts[0].trim());
    final y = num.tryParse(parts[1].trim());
    if (x == null || y == null) return null;
    points.add([x.toInt(), y.toInt()]);
  }
  return points.isEmpty ? null : points;
}

/// Picks the walkable row nearest the vertical middle and returns its
/// leftmost and rightmost walkable cells.
List<List<int>>? _autoPlaceSpawns(
    List<String?> tileIds, int width, int height, _TileRegistry registry) {
  bool walkableAt(int x, int y) =>
      registry.isWalkable(tileIds[y * width + x] ?? '');
  final mid = height ~/ 2;
  for (var d = 0; d < height; d++) {
    for (final y in [mid - d, mid + d]) {
      if (y < 0 || y >= height) continue;
      final xs = [for (var x = 0; x < width; x++) if (walkableAt(x, y)) x];
      if (xs.length >= 2) {
        return [
          [xs.first, y],
          [xs.last, y],
        ];
      }
    }
  }
  return null;
}

String _dirname(String path) {
  final i = path.lastIndexOf('/');
  return i < 0 ? '.' : path.substring(0, i);
}

String _normalizePath(String path) {
  final isAbsolute = path.startsWith('/');
  final out = <String>[];
  for (final part in path.split('/')) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (out.isNotEmpty) out.removeLast();
      continue;
    }
    out.add(part);
  }
  return (isAbsolute ? '/' : '') + out.join('/');
}

String _titleFromFilename(String path) {
  final base = path.split('/').last.replaceAll(RegExp(r'\.[^.]*$'), '');
  return base
      .split(RegExp(r'[_-]'))
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(' ');
}
