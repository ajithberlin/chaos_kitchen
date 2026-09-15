/// Static definition of a level (GDD 5.3): ASCII layout, order pool,
/// duration, scoring thresholds, hazard configuration.
class LevelDef {
  const LevelDef({
    required this.id,
    required this.name,
    required this.map,
    required this.orderPool,
    required this.duration,
    required this.starThresholds,
    required this.orderIntervalStart,
    required this.orderIntervalEnd,
    this.tileset = 'kitchen',
    this.fireEnabled = false,
    this.fireStartTime = 0,
    this.isBoss = false,
    this.bossRushTime = 150,
  });

  final String id; // e.g. '1-1'
  final String name;

  /// Logical tileset family used by the level's art bundle.
  final String tileset;

  /// ASCII map; every row must be the same length. See LevelLoader for chars.
  final List<String> map;

  /// Recipe ids available in the weighted order pool.
  final List<String> orderPool;

  /// Level time in seconds.
  final double duration;

  /// [one, two, three] star score thresholds.
  final List<int> starThresholds;

  /// Seconds between order spawns; lerps start -> end across the level.
  final double orderIntervalStart;
  final double orderIntervalEnd;

  final bool fireEnabled;

  /// Seconds into the level before fires can start.
  final double fireStartTime;

  final bool isBoss;

  /// Boss: after this many seconds the order rate doubles.
  final double bossRushTime;

  int starsFor(int score) {
    if (score >= starThresholds[2]) return 3;
    if (score >= starThresholds[1]) return 2;
    if (score >= starThresholds[0]) return 1;
    return 0;
  }
}

/// World 1: levels 1-1 .. 1-6 and 1-Boss.
///
/// Map legend:
///   '#' wall        '.' floor_a     ',' floor_b
///   'C' counter     'B' cutting board  'S' stove   'K' sink
///   'T' tomato crate 'P' patty crate  'U' bun crate
///   'L' plate stack 'W' serving window 'X' trash bin
///   'R' ramen crate  'Y' sushi crate  'Q' pizza crate  'D' dish rack
///   'p' plating counter  'c' serving cloche  'a' sauce tray
///   'E' coffee machine  'F' latte bar  'M' milkshake blender  'H' matcha bar
///   '1' P1 spawn    '2' P2 spawn
/// Café décor chars (1-6): G register, N menu, V pastry case, J shelf,
/// O table, h chair, b booth, q plant, l pendant lamp, r fridge, o oven,
/// i ice bin, t staff door, A café door, d window, g coffee bags.
class Levels {
  static const _mapA = [
    '################',
    '#..............#',
    '#.T....CC....L.#',
    '#.B....CC....W.#',
    '#......CC......#',
    '#.1..........2.#',
    '#......CC......#',
    '#.P....CC....X.#',
    '#.U....SS....K.#',
    '################',
  ];

  static const _mapB = [
    '################',
    '#.T..C.....L.W.#',
    '#....C..........',
    '#.B..C..SS...K.#',
    '#....C..........',
    '#.1.C......C.2.#',
    '#....C......C..#',
    '#.P..C..CC..X..#',
    '#.U.....CC...B.#',
    '################',
  ];

  static const _mapC = [
    '################',
    '#.T.B....C..L.W#',
    '#.........,....#',
    '#.C.C.....C....#',
    '#.1....SS...K..#',
    '#..........,..2#',
    '#.C.C.....C....#',
    '#....,....C..B.#',
    '#.P.U....CC.X..#',
    '################',
  ];

  static const _mapD = [
    '################',
    '#R....C....Y..W#',
    '#.....C..CC....#',
    '#.D...C........#',
    '#.....C..CC....#',
    '#.1..........2.#',
    '#.....C..CC....#',
    '#.....C........#',
    '#X....Q........#',
    '################',
  ];

  static const _mapCafe = [
    '########################',
    '#...N..J...V...J...W...#',
    '#..GCCCCCCCCCCCCCCCC...#',
    '#..E.F.M.H..B..K.SL....#',
    '#......................#',
    '#..T..P..U..D..R.Yc..a..#',
    '#....C...C...C...p.....#',
    '#...1.........2........#',
    '#..O..h.....O..h..O....#',
    '#..h........h....h.....#',
    '#..O..h.....b....q.....#',
    '#......J....g.....J....#',
    '#..r...o...i...l...d...#',
    '#..t.......A...........#',
    '#..Q...........X.......#',
    '########################',
  ];

  static const List<LevelDef> world1 = [
    LevelDef(
      id: '1-1',
      name: 'First Shift',
      map: _mapA,
      orderPool: ['salad', 'burger'],
      duration: 150,
      starThresholds: [100, 220, 360],
      orderIntervalStart: 14,
      orderIntervalEnd: 9,
    ),
    LevelDef(
      id: '1-2',
      name: 'Lunch Rush',
      map: _mapA,
      orderPool: ['salad', 'burger', 'deluxe'],
      duration: 180,
      starThresholds: [180, 340, 520],
      orderIntervalStart: 12,
      orderIntervalEnd: 8,
    ),
    LevelDef(
      id: '1-3',
      name: 'Hot Kitchen',
      map: _mapB,
      orderPool: ['salad', 'burger', 'deluxe'],
      duration: 180,
      starThresholds: [200, 380, 560],
      orderIntervalStart: 12,
      orderIntervalEnd: 7,
      fireEnabled: true,
      fireStartTime: 60,
    ),
    LevelDef(
      id: '1-4',
      name: 'Double Shift',
      map: _mapC,
      orderPool: ['salad', 'burger', 'deluxe'],
      duration: 200,
      starThresholds: [240, 440, 660],
      orderIntervalStart: 10,
      orderIntervalEnd: 6,
      fireEnabled: true,
      fireStartTime: 40,
    ),
    LevelDef(
      id: '1-5',
      name: 'Dishes Kitchen',
      map: _mapD,
      orderPool: ['ramen', 'sushi', 'pizza'],
      duration: 170,
      starThresholds: [180, 340, 520],
      orderIntervalStart: 11,
      orderIntervalEnd: 7,
    ),
    LevelDef(
      id: '1-6',
      name: 'Café Service',
      map: _mapCafe,
      orderPool: [
        'coffee',
        'latte',
        'milkshake',
        'matcha_latte',
        'ramen',
        'sushi',
        'pizza',
      ],
      duration: 170,
      starThresholds: [180, 340, 520],
      orderIntervalStart: 11,
      orderIntervalEnd: 7,
      tileset: 'cafe',
    ),
    LevelDef(
      id: '1-Boss',
      name: 'Dinner Inferno',
      map: _mapC,
      orderPool: ['salad', 'burger', 'deluxe'],
      duration: 210,
      starThresholds: [320, 560, 820],
      orderIntervalStart: 10,
      orderIntervalEnd: 6,
      fireEnabled: true,
      fireStartTime: 30,
      isBoss: true,
      bossRushTime: 150,
    ),
  ];
}
