/// Deterministic procedural level generator for levels 4-200.
///
/// Pure Dart (engine layer). Every generated level is built from a seed
/// derived from its global level id, inside strict ranges taken from
/// [difficultyForLevel], then checked by [validateLevel]. If the
/// validator rejects a candidate, the generator retries with the next
/// deterministic seed — same id, same level, on every device, forever.
///
/// Layout model ("spine of stations"): the route climbs 2-4 sparse rows
/// of platforms connected by wall-side stair landings, so every jump
/// happens in open air with real headroom (never under the row above).
/// Traps are placed only where the jump arc, landing depth and escape
/// margins provably fit; timed traps (laser / guard / low saw / mover)
/// come with a safe waiting spot, which is also emitted as route data
/// for the playtester bot. Variants: mirrored rooms, a moving-platform
/// pit crossing, and a wall-jump shaft finale.
///
/// Jump envelope respected everywhere: mandatory gap <= 86 px and
/// ledge rise <= 73 px (limits are 90 / 82; apex ~145, travel ~200).
library;

import 'dart:math' as math;

import 'level.dart';
import 'level_validator.dart';

// ---------------------------------------------------------------------------
// Deterministic RNG (splitmix32). No dart:math Random: identical output
// on every platform and Dart version.
// ---------------------------------------------------------------------------
class Rng {
  Rng(int seed) : _state = seed & 0xFFFFFFFF;
  int _state;

  int nextInt() {
    _state = (_state + 0x9E3779B9) & 0xFFFFFFFF;
    var z = _state;
    z = ((z ^ (z >> 16)) * 0x21F0AAAD) & 0xFFFFFFFF;
    z = ((z ^ (z >> 15)) * 0x735A2D97) & 0xFFFFFFFF;
    return (z ^ (z >> 15)) & 0xFFFFFFFF;
  }

  /// Uniform in [0, 1).
  double nextDouble() => nextInt() / 4294967296.0;

  double range(double lo, double hi) => lo + nextDouble() * (hi - lo);

  int intRange(int lo, int hi) => lo + (nextDouble() * (hi - lo + 1)).floor();

  bool chance(double p) => nextDouble() < p;

  T pick<T>(List<T> items) => items[(nextDouble() * items.length).floor()];

  void shuffle<T>(List<T> items) {
    for (var i = items.length - 1; i > 0; i--) {
      final j = (nextDouble() * (i + 1)).floor();
      final tmp = items[i];
      items[i] = items[j];
      items[j] = tmp;
    }
  }
}

// ---------------------------------------------------------------------------
// Route data emitted with the geometry, consumed by the playtester bot.
// Waits are semantic (which trap, which approach direction) so mirroring
// a level only flips directions, never rewrites predicates.
// ---------------------------------------------------------------------------
enum RouteStepKind {
  go,
  waitLaser,
  waitGuard,
  waitSaw,
  waitMoverBoard,
  rideMover,
  waitPendulum,
  waitLantern,
  waitLanternFar
}

class RouteStep {
  const RouteStep.go(this.x, this.feetY,
      {this.shortHop = false, this.precise = false})
      : kind = RouteStepKind.go,
        index = -1,
        dir = 1;
  const RouteStep.wait(this.kind, this.index, this.dir)
      : x = 0,
        feetY = 0,
        shortHop = false,
        precise = false;

  final RouteStepKind kind;

  /// Target centre-x / feet-y for [RouteStepKind.go].
  final double x;
  final double feetY;

  /// Index into the level's lasers/guards/saws/movers for wait steps.
  final int index;

  /// Approach direction (+1 travelling right, -1 travelling left).
  final int dir;

  /// Tap jump instead of holding (treasure branch: low ceiling above).
  final bool shortHop;

  /// Arrive within a few px (waiting spots, branch takeoff point).
  final bool precise;

  RouteStep mirrored() => kind == RouteStepKind.go
      ? RouteStep.go(kWorldWidth - x, feetY,
          shortHop: shortHop, precise: precise)
      : RouteStep.wait(kind, index, -dir);

  @override
  String toString() => kind == RouteStepKind.go
      ? 'go(${x.toStringAsFixed(0)},${feetY.toStringAsFixed(0)})'
      : '${kind.name}[$index] dir=$dir';
}

/// One generated level plus everything needed to prove and describe it.
class GeneratedLevel {
  const GeneratedLevel({
    required this.level,
    required this.route,
    required this.seed,
    required this.attempts,
    required this.archetype,
    required this.mirrored,
  });

  final LevelDef level;
  final List<RouteStep> route;

  /// Seed that produced the accepted candidate.
  final int seed;

  /// How many candidates were tried (1 = first seed validated).
  final int attempts;

  /// 'rows', 'mover-pit' or 'shaft'.
  final String archetype;
  final bool mirrored;
}

// ---------------------------------------------------------------------------
// Worlds / themes / names. American English only.
// ---------------------------------------------------------------------------
class WorldTheme {
  const WorldTheme({
    required this.key,
    required this.name,
    required this.subtitle,
    required this.adjectives,
    required this.nouns,
    required this.treasureMaterials,
    required this.treasurePlaces,
    required this.alcoveLabels,
  });

  /// Theme key the UI maps to colours/icons.
  final String key;
  final String name;
  final String subtitle;
  final List<String> adjectives;
  final List<String> nouns;
  final List<String> treasureMaterials;
  final List<String> treasurePlaces;
  final List<String> alcoveLabels;
}

/// The ten worlds, 20 levels each. The first four keep the identity the
/// UI already ships; six new theme keys follow for the UI to style:
/// ember, tide, verdant, clockwork, frost, cosmos.
const List<WorldTheme> worldThemes = [
  WorldTheme(
    key: 'gold',
    name: 'World 1 · Golden Vaults',
    subtitle: 'Ivory halls, emerald doors, coral alarms',
    adjectives: [
      'Gilded',
      'Golden',
      'Ivory',
      'Emerald',
      'Coral',
      'Velvet',
      'Polished',
      'Sunlit',
      'Quiet',
      'Grand',
    ],
    nouns: [
      'Gallery',
      'Vault',
      'Hall',
      'Atrium',
      'Arcade',
      'Chamber',
      'Parlor',
      'Rotunda',
      'Annex',
      'Terrace',
    ],
    treasureMaterials: ['Emerald', 'Topaz', 'Opal', 'Garnet', 'Pearl'],
    treasurePlaces: [
      'First Vault',
      'Golden Hall',
      'Ivory Arcade',
      'Coral Door'
    ],
    alcoveLabels: ['Emerald alcove', 'Gilded alcove', 'Ivory alcove'],
  ),
  WorldTheme(
    key: 'crystal',
    name: 'World 2 · Crystal Caves',
    subtitle: 'Pale blue stone and glowing gems',
    adjectives: [
      'Crystal',
      'Prism',
      'Glittering',
      'Hollow',
      'Echoing',
      'Glass',
      'Pale',
      'Singing',
      'Frozen',
      'Bright',
    ],
    nouns: [
      'Cavern',
      'Grotto',
      'Chasm',
      'Gallery',
      'Hollow',
      'Vault',
      'Tunnel',
      'Cathedral',
      'Pocket',
      'Shrine',
    ],
    treasureMaterials: [
      'Sapphire',
      'Amethyst',
      'Quartz',
      'Aquamarine',
      'Beryl'
    ],
    treasurePlaces: [
      'Crystal Deep',
      'Singing Grotto',
      'Prism Hollow',
      'Pale Chasm'
    ],
    alcoveLabels: ['Crystal alcove', 'Prism alcove', 'Glowing alcove'],
  ),
  WorldTheme(
    key: 'sky',
    name: 'World 3 · Sky Fortress',
    subtitle: 'Apricot rooftops and watchtowers',
    adjectives: [
      'Apricot',
      'Breezy',
      'High',
      'Cloudy',
      'Sunset',
      'Windy',
      'Lofty',
      'Amber',
      'Open',
      'Dawn',
    ],
    nouns: [
      'Rooftop',
      'Watchtower',
      'Terrace',
      'Belfry',
      'Rampart',
      'Balcony',
      'Spire',
      'Lookout',
      'Parapet',
      'Aerium',
    ],
    treasureMaterials: ['Citrine', 'Sunstone', 'Amber', 'Moonstone', 'Peridot'],
    treasurePlaces: [
      'Sky Fortress',
      'Dawn Watchtower',
      'Apricot Roof',
      'High Belfry'
    ],
    alcoveLabels: ['Rooftop alcove', 'Sunset alcove', 'Breezy alcove'],
  ),
  WorldTheme(
    key: 'midnight',
    name: 'World 4 · Midnight Museum',
    subtitle: 'Lavender halls, lasers and art',
    adjectives: [
      'Midnight',
      'Lavender',
      'Silent',
      'Velvet',
      'Moonlit',
      'Shadowed',
      'Painted',
      'Marble',
      'Hidden',
      'Still',
    ],
    nouns: [
      'Museum',
      'Gallery',
      'Wing',
      'Hall',
      'Atrium',
      'Archive',
      'Salon',
      'Corridor',
      'Rotunda',
      'Vault',
    ],
    treasureMaterials: ['Onyx', 'Moonstone', 'Labradorite', 'Jet', 'Obsidian'],
    treasurePlaces: [
      'Midnight Wing',
      'Lavender Hall',
      'Silent Gallery',
      'Moonlit Atrium'
    ],
    alcoveLabels: ['Moonlit alcove', 'Lavender alcove', 'Silent alcove'],
  ),
  WorldTheme(
    key: 'ember',
    name: 'World 5 · Ember Foundry',
    subtitle: 'Warm iron, sparks and heavy stone',
    adjectives: [
      'Ember',
      'Iron',
      'Copper',
      'Smoky',
      'Blazing',
      'Forged',
      'Ashen',
      'Rusty',
      'Glowing',
      'Heavy',
    ],
    nouns: [
      'Foundry',
      'Forge',
      'Kiln',
      'Workshop',
      'Furnace',
      'Anvil Hall',
      'Chimney',
      'Smelter',
      'Vault',
      'Depot',
    ],
    treasureMaterials: ['Ruby', 'Fire Opal', 'Garnet', 'Carnelian', 'Hematite'],
    treasurePlaces: [
      'Ember Foundry',
      'Iron Forge',
      'Copper Kiln',
      'Blazing Depths'
    ],
    alcoveLabels: ['Ember alcove', 'Forge alcove', 'Copper alcove'],
  ),
  WorldTheme(
    key: 'tide',
    name: 'World 6 · Tidewater Relics',
    subtitle: 'Sunken galleries and patient water',
    adjectives: [
      'Sunken',
      'Tidal',
      'Salted',
      'Drowned',
      'Pearl',
      'Drifting',
      'Deep',
      'Foamy',
      'Quiet',
      'Briny',
    ],
    nouns: [
      'Gallery',
      'Harbor',
      'Cistern',
      'Vault',
      'Dock',
      'Lagoon',
      'Archive',
      'Pier',
      'Basin',
      'Reliquary',
    ],
    treasureMaterials: ['Pearl', 'Coral', 'Turquoise', 'Abalone', 'Jade'],
    treasurePlaces: [
      'Tidewater Deep',
      'Sunken Gallery',
      'Pearl Harbor',
      'Quiet Lagoon'
    ],
    alcoveLabels: ['Tidal alcove', 'Pearl alcove', 'Sunken alcove'],
  ),
  WorldTheme(
    key: 'verdant',
    name: 'World 7 · Verdant Gallery',
    subtitle: 'Glasshouse greens and climbing vines',
    adjectives: [
      'Verdant',
      'Leafy',
      'Mossy',
      'Blooming',
      'Shaded',
      'Wild',
      'Fern',
      'Overgrown',
      'Dewy',
      'Green',
    ],
    nouns: [
      'Glasshouse',
      'Conservatory',
      'Arbor',
      'Gallery',
      'Terrace',
      'Vault',
      'Courtyard',
      'Atrium',
      'Pavilion',
      'Grove',
    ],
    treasureMaterials: ['Jade', 'Peridot', 'Malachite', 'Emerald', 'Agate'],
    treasurePlaces: [
      'Verdant Gallery',
      'Glasshouse Heart',
      'Mossy Arbor',
      'Blooming Court'
    ],
    alcoveLabels: ['Verdant alcove', 'Leafy alcove', 'Mossy alcove'],
  ),
  WorldTheme(
    key: 'clockwork',
    name: 'World 8 · Clockwork Keep',
    subtitle: 'Brass gears and punctual guards',
    adjectives: [
      'Brass',
      'Ticking',
      'Wound',
      'Precise',
      'Geared',
      'Punctual',
      'Copper',
      'Turning',
      'Patient',
      'Grand',
    ],
    nouns: [
      'Keep',
      'Clocktower',
      'Workshop',
      'Vault',
      'Gallery',
      'Engine Room',
      'Turret',
      'Archive',
      'Chamber',
      'Observatory',
    ],
    treasureMaterials: ['Brass Heart', 'Ruby', 'Topaz', 'Sapphire', 'Garnet'],
    treasurePlaces: [
      'Clockwork Keep',
      'Ticking Tower',
      'Brass Engine',
      'Punctual Vault'
    ],
    alcoveLabels: ['Brass alcove', 'Ticking alcove', 'Geared alcove'],
  ),
  WorldTheme(
    key: 'frost',
    name: 'World 9 · Frostbound Archive',
    subtitle: 'Blue ice, white stone, careful steps',
    adjectives: [
      'Frostbound',
      'Frozen',
      'Icy',
      'White',
      'Silent',
      'Glacial',
      'Pale',
      'Winter',
      'Crystal',
      'Still',
    ],
    nouns: [
      'Archive',
      'Vault',
      'Gallery',
      'Library',
      'Hall',
      'Chamber',
      'Keep',
      'Atrium',
      'Storehouse',
      'Shrine',
    ],
    treasureMaterials: ['Diamond', 'Sapphire', 'Aquamarine', 'Opal', 'Quartz'],
    treasurePlaces: [
      'Frostbound Archive',
      'Glacial Vault',
      'Winter Library',
      'White Shrine'
    ],
    alcoveLabels: ['Frosty alcove', 'Icy alcove', 'White alcove'],
  ),
  WorldTheme(
    key: 'cosmos',
    name: 'World 10 · Cosmic Crown',
    subtitle: 'Starlight treasury at the top of the world',
    adjectives: [
      'Cosmic',
      'Starlit',
      'Astral',
      'Celestial',
      'Radiant',
      'Infinite',
      'Golden',
      'Silent',
      'Grand',
      'Final',
    ],
    nouns: [
      'Crown',
      'Treasury',
      'Observatory',
      'Vault',
      'Throne Room',
      'Gallery',
      'Sanctum',
      'Atrium',
      'Pinnacle',
      'Heart',
    ],
    treasureMaterials: [
      'Star Ruby',
      'Diamond',
      'Celestial Opal',
      'Sapphire',
      'Emerald'
    ],
    treasurePlaces: [
      'Cosmic Crown',
      'Starlit Treasury',
      'Astral Sanctum',
      'Final Pinnacle'
    ],
    alcoveLabels: ['Starlit alcove', 'Cosmic alcove', 'Astral alcove'],
  ),
];

const List<String> _keystoneAdjectives = [
  'Grand',
  'Royal',
  'Keystone',
  'Crowned',
  'Sealed',
  'Supreme',
];

/// Deterministic unique level names: adjective+noun combinations per
/// world, shuffled by a world seed, dealt out in level order. Keystone
/// levels (every 10th) get a grander adjective so they read as events.
final Map<int, String> _levelNames = _buildLevelNames();

Map<int, String> _buildLevelNames() {
  final names = <int, String>{};
  const handNames = {1: 'Training Vault', 2: 'Trap Room', 3: 'Master Vault'};
  names.addAll(handNames);
  final used = handNames.values.toSet();
  for (var w = 0; w < worldThemes.length; w++) {
    final theme = worldThemes[w];
    final combos = <String>[
      for (final a in theme.adjectives)
        for (final n in theme.nouns) '$a $n',
    ];
    Rng(0xA11CE + w * 131).shuffle(combos);
    var cursor = 0;
    String nextName(bool keystone) {
      while (cursor < combos.length) {
        var candidate = combos[cursor++];
        if (keystone) {
          final noun = candidate.split(' ').last;
          final adj = _keystoneAdjectives[
              (w * 2 + cursor) % _keystoneAdjectives.length];
          candidate = '$adj $noun';
        }
        if (used.add(candidate)) return candidate;
      }
      throw StateError('ran out of names for world ${w + 1}');
    }

    for (var i = 1; i <= 20; i++) {
      final id = w * 20 + i;
      if (id <= 3) continue;
      names[id] = nextName(id % 10 == 0);
    }
  }
  return names;
}

/// The display name for any level id 1..200.
String levelNameFor(int levelId) => _levelNames[levelId]!;

String _treasureNameFor(int levelId, int ordinal) {
  final theme = worldThemes[(levelId - 1) ~/ 20];
  final combos = <String>[
    for (final m in theme.treasureMaterials)
      for (final p in theme.treasurePlaces) '$m of the $p',
    for (final m in theme.treasureMaterials)
      for (final p in theme.treasurePlaces) '$p $m',
  ];
  Rng(0x7EA5 + ((levelId - 1) ~/ 20) * 977).shuffle(combos);
  final index = ((levelId - 1) % 20) * 2 + ordinal;
  return combos[index % combos.length];
}

// ---------------------------------------------------------------------------
// Builder internals
// ---------------------------------------------------------------------------
class _Retry implements Exception {
  const _Retry(this.reason);
  final String reason;
  @override
  String toString() => reason;
}

/// One platform on the route spine, in travel order.
class _St {
  _St({
    required this.x,
    required this.w,
    required this.top,
    required this.row,
    required this.dir,
    required this.gapBefore,
  });

  final double x;
  final double w;
  final double top;
  final int row;

  /// Travel direction across this station (+1 right, -1 left).
  final int dir;

  /// Edge-to-edge gap from the previous station (12 for stair turns).
  final double gapBefore;

  bool isSpawn = false;
  bool isEntry = false;
  bool isExit = false;
  bool isStair = false;
  bool noTrap = false;
  bool branchHost = false;
  bool checkpointHere = false;
  bool isBoarding = false;
  bool isLanding = false;
  bool crumbling = false;

  String? trapKind;
  int trapIndex = -1;
  double stopX = 0;

  /// Trap zone in from-entry coordinates, for gold placement.
  double trapZoneFrom = -1;
  double trapZoneTo = -1;
  double? exitPointOverride;

  double get right => x + w;
  double get centerX => x + w / 2;
  double get thickness => top >= 492 ? 48 : 16;
  Aabb get box => Aabb(x, top, w, thickness);
  double get entryEdge => dir > 0 ? x : right;
  double fromEntry(double d) => entryEdge + dir * d;
  double get exitPointX =>
      exitPointOverride ?? fromEntry(math.min(w * 0.72, w - 36));

  /// Clear depth at the entry edge: a short-hop gap jump travels
  /// ~142 px from a takeoff ~20 px before the edge, so the landing
  /// depth is ~122-gapBefore; traps start beyond that plus margin.
  double get entryClear => (146 - gapBefore).clamp(68, 100).toDouble();
}

class _Branch {
  const _Branch(this.host, this.box);
  final _St host;
  final Aabb box;
  double get centerX => box.centerX;
  double get top => box.top;
}

class _Candidate {
  const _Candidate(this.level, this.route, this.archetype, this.mirrored);
  final LevelDef level;
  final List<RouteStep> route;
  final String archetype;
  final bool mirrored;
}

List<_St> _partitionRow({
  required double spanLeft,
  required double spanRight,
  required double top,
  required int row,
  required int dir,
  required int n,
  required double firstGapBefore,
  required Rng rng,
  required DifficultyProfile profile,
  double firstMin = 138,
  double lastMin = 138,
}) {
  final spanW = spanRight - spanLeft;
  var gaps = [
    for (var i = 0; i < n - 1; i++) rng.range(profile.gapMin, profile.gapMax)
  ];
  final mins = <double>[
    for (var i = 0; i < n; i++)
      i == 0 ? firstMin : (i == n - 1 ? lastMin : 100),
  ];
  final sumMin = mins.fold(0.0, (a, b) => a + b);
  var sumGaps = gaps.fold(0.0, (a, b) => a + b);
  if (sumMin + sumGaps > spanW) {
    // Shrink gaps toward the safe minimum before giving up.
    final scale = (spanW - sumMin) / sumGaps;
    if (scale < 0.55) throw const _Retry('row does not fit');
    gaps = [for (final g in gaps) math.max(46, g * scale)];
    sumGaps = gaps.fold(0.0, (a, b) => a + b);
  }
  // One wide middle station per row hosts the demanding traps
  // (guard / low saw patrols); the rest stay varied.
  final wideIdx = n >= 3 ? rng.intRange(1, n - 2) : -1;
  final weights = <double>[
    for (var i = 0; i < n; i++)
      i == wideIdx
          ? rng.range(2.8, 3.6)
          : (i == 0 || i == n - 1)
              ? rng.range(0.7, 1.0)
              : rng.range(0.55, 0.9),
  ];
  final extra = spanW - sumGaps - sumMin;
  final sumWeights = weights.fold(0.0, (a, b) => a + b);
  var widths = [
    for (var i = 0; i < n; i++) mins[i] + extra * weights[i] / sumWeights,
  ];
  // Cap very long floors, hand the excess to the others.
  for (var pass = 0; pass < 3; pass++) {
    var excess = 0.0;
    for (var i = 0; i < n; i++) {
      if (widths[i] > 340) {
        excess += widths[i] - 340;
        widths[i] = 340;
      }
    }
    if (excess <= 0) break;
    final room = widths.where((w) => w < 340).length;
    if (room == 0) break;
    for (var i = 0; i < n; i++) {
      if (widths[i] < 340) widths[i] += excess / room;
    }
  }

  final stations = <_St>[];
  var u = 0.0; // travel-axis cursor
  for (var i = 0; i < n; i++) {
    final x = dir > 0 ? spanLeft + u : spanRight - u - widths[i];
    stations.add(_St(
      x: x,
      w: widths[i],
      top: top,
      row: row,
      dir: dir,
      gapBefore: i == 0 ? firstGapBefore : gaps[i - 1],
    ));
    u += widths[i] + (i < n - 1 ? gaps[i] : 0);
  }
  return stations;
}

bool _rectHitsStations(Aabb rect, List<_St> stations, {_St? except}) {
  for (final st in stations) {
    if (identical(st, except)) continue;
    if (rect.overlaps(st.box)) return true;
  }
  return false;
}

_Branch? _pickBranch(List<_St> stations, List<_Branch> existing, Rng rng) {
  _Branch? best;
  var bestScore = -1e9;
  for (var i = 0; i < stations.length; i++) {
    final st = stations[i];
    if (st.isExit || st.isStair || st.branchHost || st.checkpointHere) {
      continue;
    }
    // A branch over the last station before a stair would bonk the
    // climb jump that starts underneath it.
    if (i + 1 < stations.length && stations[i + 1].isStair) continue;
    if (st.w < 172) continue;
    final bx = st.dir > 0 ? st.x + st.w - 96 : st.x + 16;
    final btop = st.top - 52;
    if (btop < 64 || bx < 20 || bx + 80 > 940) continue;
    final box = Aabb(bx, btop, 80, 16);
    final playerZone = Aabb(bx + 8, btop - 38, 64, 38);
    if (_rectHitsStations(box.shrink(-2, -2), stations, except: st)) {
      continue;
    }
    if (_rectHitsStations(playerZone, stations, except: st)) continue;
    if (existing.any((b) => b.box.overlaps(box.shrink(-30, -30)))) continue;
    // Prefer higher rows (treasure near the end), some randomness.
    final score = st.row * 10 +
        rng.range(0, 5) -
        (st.isEntry ? 3 : 0) -
        (st.isSpawn ? 6 : 0);
    if (score > bestScore) {
      bestScore = score;
      best = _Branch(st, box);
    }
  }
  return best;
}

const List<String> _subtitleTemplates = [
  'Mind the alarms, little thief',
  'Gold first, glory second',
  'Quiet feet, quick hands',
  'Every shadow hides a prize',
  'The guards are already nervous',
  'In, out, and nobody saw a thing',
  'A fine night for a small burglary',
  'Watch your step and mind the shine',
];

const List<String> _keystoneSubtitles = [
  'Keystone vault - richer, meaner, prouder',
  'Keystone vault - the good stuff is here',
  'Keystone vault - bring your best sneaking',
];

const Map<String, List<String>> _hintTemplates = {
  'shaft': [
    'Wall-jump up the shaft: bounce between the walls to climb.',
    'The way up is the shaft. Jump, slide, jump again.',
  ],
  'mover': [
    'Ride the platform over the pit. Wait for it at the edge.',
    'The platform does the walking here. Board it, ride it, hop off.',
  ],
  'laser': [
    'Laser beams blink before they burn - cross while dark.',
    'Wait for the beam to sleep, then dash through.',
  ],
  'guard': [
    'Time the guard, then jump clean over him.',
    'Guards never look up. A well-timed leap does wonders.',
  ],
  'faller': [
    'Heavy stone hangs overhead. Keep moving under it.',
    'If the ceiling shakes, do not stop to admire it.',
  ],
  'crumbling': [
    'Cracked platforms crumble underfoot. Keep your feet moving.',
    'That floor will not hold you for long. Cross it quickly.',
  ],
  'saw': [
    'Saws patrol their little roads. Jump them or slip under.',
    'Mind the blades - they keep a steady rhythm.',
  ],
  'spikes': [
    'Spikes below, gold above. Jump the strips cleanly.',
    'A short hop clears the spikes. A long one clears the room.',
  ],
  'default': [
    'Grab the gold, find the hidden treasure, reach the chest.',
    'Hold jump to leap higher, tap for a short hop.',
  ],
};

_Candidate _buildCandidate(int id, DifficultyProfile profile, Rng rng) {
  final theme = worldThemes[profile.world - 1];
  final mirrored = rng.chance(0.5);

  // ---- archetype ---------------------------------------------------------
  final shaft = !profile.keystone &&
      id >= 24 &&
      profile.trapTarget <= 4 &&
      rng.chance(0.16);
  final moverPit = !shaft && profile.unlockMover && rng.chance(0.26);
  final archetype = shaft ? 'shaft' : (moverPit ? 'mover-pit' : 'rows');

  final rows = shaft
      ? 1
      : profile.keystone
          ? profile.rowsMax
          : rng.intRange(profile.rowsMin, profile.rowsMax);
  final spacing = switch (rows) {
    2 => rng.range(146, 158),
    3 => rng.range(140, 150),
    4 => rng.range(118, 124),
    _ => 144.0,
  };

  final stations = <_St>[];
  final platforms = <PlatformDef>[
    const PlatformDef(Aabb(0, 0, 16, kWorldHeight)),
    const PlatformDef(Aabb(kWorldWidth - 16, 0, 16, kWorldHeight)),
    const PlatformDef(Aabb(0, 0, kWorldWidth, 16)),
  ];
  final movers = <MovingPlatformDef>[];
  final spikes = <SpikeDef>[];
  var trapCount = 0;

  // Bottom-row gaps that can host pit spikes to fill the trap budget.
  final pitGaps = <({double left, double width})>[];
  double? moverPitLeft;
  double shaftTop = 0;

  if (shaft) {
    shaftTop = rng.range(140, 176);
    final rowStations = _partitionRow(
      spanLeft: 16,
      spanRight: 944,
      top: 492,
      row: 0,
      dir: 1,
      n: 3,
      firstGapBefore: 0,
      rng: rng,
      profile: profile,
    );
    rowStations.first.isSpawn = true;
    rowStations.last.checkpointHere = true;
    rowStations.last.noTrap = true;
    stations.addAll(rowStations);
    // Shaft walls + exit platform (proven proportions from level 2).
    platforms.add(PlatformDef(Aabb(856, shaftTop, 18, 412 - shaftTop)));
    platforms.add(PlatformDef(Aabb(700, shaftTop, 174, 18)));
  } else {
    for (var row = 0; row < rows; row++) {
      final dir = row.isEven ? 1 : -1;
      final top = 492 - row * spacing;
      final isLast = row == rows - 1;
      final double spanLeft;
      final double spanRight;
      if (rows == 1) {
        spanLeft = 16;
        spanRight = 944;
      } else if (dir > 0) {
        spanLeft = row == 0 ? 16 : 132;
        spanRight = isLast ? 944 : 828;
      } else {
        spanLeft = isLast ? 16 : 132;
        spanRight = 828;
      }
      final spanW = spanRight - spanLeft;

      if (row == 0 && moverPit) {
        final px = rng.range(292, 380);
        moverPitLeft = px;
        final leftStations = _partitionRow(
          spanLeft: 16,
          spanRight: px,
          top: top,
          row: row,
          dir: 1,
          n: 2,
          firstGapBefore: 0,
          rng: rng,
          profile: profile,
        );
        leftStations.first.isSpawn = true;
        leftStations.last.isBoarding = true;
        leftStations.last.noTrap = true;
        leftStations.last.exitPointOverride = px - 24;
        final rightStations = _partitionRow(
          spanLeft: px + 300,
          spanRight: spanRight,
          top: top,
          row: row,
          dir: 1,
          n: spanRight - (px + 300) >= 330 ? 2 : 1,
          firstGapBefore: 300,
          rng: rng,
          profile: profile,
          firstMin: 150,
        );
        rightStations.first.isLanding = true;
        rightStations.first.noTrap = true;
        if (isLast) rightStations.last.isExit = true;
        stations.addAll([...leftStations, ...rightStations]);
        movers.add(MovingPlatformDef(
          x: px + 25,
          y: 436,
          w: 86,
          dx: 175,
          period: rng.range(4.3, 5.0),
          phase: rng.range(0, 4),
        ));
        platforms.add(PlatformDef(Aabb(px, 532, 300, 8)));
        spikes.add(SpikeDef(Aabb(px + 12, 516, 276, 16)));
        trapCount += 2; // mover + pit spikes
      } else {
        final n = spanW >= 780 && rng.chance(0.38 - 0.22 * profile.t) ? 4 : 3;
        final rowStations = _partitionRow(
          spanLeft: spanLeft,
          spanRight: spanRight,
          top: top,
          row: row,
          dir: dir,
          n: n,
          firstGapBefore: row == 0 ? 0 : 12,
          rng: rng,
          profile: profile,
        );
        if (row == 0) rowStations.first.isSpawn = true;
        if (row > 0) rowStations.first.isEntry = true;
        if (isLast) rowStations.last.isExit = true;
        stations.addAll(rowStations);
      }

      if (!isLast) {
        // Stair landing against the turn wall, halfway to the next row.
        final stair = _St(
          x: dir > 0 ? 840 : 16,
          w: 104,
          top: top - spacing / 2,
          row: row,
          dir: dir,
          gapBefore: 12,
        )
          ..isStair = true
          ..noTrap = true
          ..exitPointOverride = dir > 0 ? 932 : 28;
        stations.add(stair);
      }
    }
  }

  // Pit floors under bottom-row gaps (falling in is a climb-out, and
  // the pit can host a spike strip when the budget needs one).
  for (var i = 0; i + 1 < stations.length; i++) {
    final a = stations[i];
    final b = stations[i + 1];
    if (a.row == 0 &&
        b.row == 0 &&
        !a.isStair &&
        !b.isStair &&
        a.top == 492 &&
        b.top == 492 &&
        b.gapBefore >= 44 &&
        b.gapBefore <= 100) {
      final gapLeft = a.dir > 0 ? a.right : b.right;
      platforms.add(PlatformDef(Aabb(gapLeft, 532, b.gapBefore, 8)));
      pitGaps.add((left: gapLeft, width: b.gapBefore));
    }
  }

  // ---- treasure branches ---------------------------------------------------
  final branches = <_Branch>[];
  final branchCount = profile.treasures;
  for (var i = 0; i < branchCount; i++) {
    final branch = _pickBranch(stations, branches, rng);
    if (branch == null) throw const _Retry('no treasure branch fits');
    branch.host.branchHost = true;
    branch.host.noTrap = true;
    branches.add(branch);
  }

  // ---- checkpoints -----------------------------------------------------------
  if (!shaft) {
    final entryStations = stations.where((s) => s.isEntry).toList();
    if (entryStations.isNotEmpty) {
      entryStations.first.checkpointHere = true;
    } else {
      // Single-row traverse: checkpoint on a middle station.
      final mid = stations[stations.length ~/ 2];
      mid.checkpointHere = true;
      mid.noTrap = true;
    }
    final wantSecond =
        profile.keystone || (profile.world >= 6 && rng.chance(0.6));
    if (wantSecond) {
      _St? second;
      if (entryStations.length > 1) {
        second = entryStations.last;
      } else {
        final candidates = stations
            .where((s) =>
                !s.isSpawn &&
                !s.isExit &&
                !s.isStair &&
                !s.checkpointHere &&
                !s.branchHost)
            .toList();
        if (candidates.isNotEmpty) {
          second = candidates[candidates.length ~/ 2];
          second.noTrap = true;
        }
      }
      if (second != null) second.checkpointHere = true;
    }
  }
  final checkpointStations = stations.where((s) => s.checkpointHere).toList();
  if (checkpointStations.length < profile.checkpointsMin) {
    throw const _Retry('not enough checkpoints');
  }

  // ---- traps -----------------------------------------------------------------
  final saws = <SawDef>[];
  final lasers = <LaserDef>[];
  final fallers = <FallingDef>[];
  final guards = <GuardDef>[];
  final crumbling = <CrumblingPlatformDef>[];
  final used = <String, int>{};
  final caps = <String, int>{
    'spikes': 2,
    'sawLow': 2,
    'sawHigh': 2,
    'guard': 2,
    'laser': 2,
    'faller': profile.keystone ? 2 : 1,
    'crumbling': 1,
  };

  bool columnClear(Aabb rect, _St host) =>
      !_rectHitsStations(rect, stations, except: host) &&
      !branches.any((b) => rect.overlaps(b.box));

  // Each placer returns true when the trap fits this station.
  bool placeSpikes(_St st) {
    final strip = rng.range(42, 56);
    if (st.w < st.entryClear + strip + 76) return false;
    final slack = st.w - st.entryClear - strip - 76;
    final from = st.entryClear + rng.range(0, slack * 0.5);
    final left = st.dir > 0 ? st.fromEntry(from) : st.fromEntry(from + strip);
    spikes.add(SpikeDef(Aabb(left, st.top - 16, strip, 16)));
    st.trapKind = 'spikes';
    st.trapIndex = spikes.length - 1;
    st.trapZoneFrom = from;
    st.trapZoneTo = from + strip;
    return true;
  }

  bool placeSawLow(_St st) {
    final startCenter = st.entryClear + 58;
    final dx = rng.range(40, 110);
    if (st.w < startCenter + dx + 84) return false;
    final farCenter = startCenter + dx;
    final cx = st.dir > 0 ? st.fromEntry(startCenter) : st.fromEntry(farCenter);
    saws.add(SawDef(
      cx: cx,
      cy: st.top - 30,
      r: rng.range(18, 22),
      dx: dx,
      period: rng.range(profile.sawPeriodMin, profile.sawPeriodMin + 0.9),
      phase: rng.range(0, 3),
    ));
    st.trapKind = 'sawLow';
    st.trapIndex = saws.length - 1;
    st.stopX = st.fromEntry(st.entryClear - 20);
    st.trapZoneFrom = startCenter - 24;
    st.trapZoneTo = farCenter + 24;
    return true;
  }

  bool placeSawHigh(_St st) {
    // Patrol must clear the gap-landing depth at the entry edge and
    // the gap-jump arc at the exit edge: the bot runs under this saw,
    // but its jump arcs at both ends pass through saw height.
    var patrolFrom = st.entryClear + 52;
    if (st.trapKind != null) {
      // Second trap on a wide station: patrol beyond the first zone.
      patrolFrom = math.max(patrolFrom, st.trapZoneTo + 34);
    }
    final patrolTo = st.w - 84;
    if (patrolTo - patrolFrom < 36) return false;
    final rect = Aabb(st.x + 26, st.top - 108, st.w - 52, 52);
    if (!columnClear(rect, st)) return false;
    final dx = rng.range(36, math.min(110, patrolTo - patrolFrom));
    final startCenter = patrolFrom + rng.range(0, patrolTo - patrolFrom - dx);
    final cx =
        st.dir > 0 ? st.fromEntry(startCenter) : st.fromEntry(startCenter + dx);
    saws.add(SawDef(
      cx: cx,
      cy: st.top - 82,
      r: rng.range(17, 20),
      dx: dx,
      period: rng.range(profile.sawPeriodMin, profile.sawPeriodMin + 0.9),
      phase: rng.range(0, 3),
    ));
    if (st.trapKind == null) {
      st.trapKind = 'sawHigh';
      st.trapIndex = saws.length - 1;
      st.trapZoneFrom = startCenter - 22;
      st.trapZoneTo = startCenter + dx + 22;
    }
    return true;
  }

  bool placeGuard(_St st) {
    final minCenter = st.entryClear + 34;
    final patrol = rng.range(56, 120);
    if (st.w < minCenter + patrol + 88) return false;
    final farCenter = minCenter + patrol;
    final a = st.fromEntry(minCenter);
    final b = st.fromEntry(farCenter);
    guards.add(GuardDef(
      startX: b,
      feetY: st.top,
      minX: math.min(a, b),
      maxX: math.max(a, b),
      speed: rng.range(profile.guardSpeedMax - 14, profile.guardSpeedMax),
      startDir: -st.dir,
    ));
    st.trapKind = 'guard';
    st.trapIndex = guards.length - 1;
    st.stopX = st.fromEntry(st.entryClear - 20);
    st.trapZoneFrom = minCenter - 18;
    st.trapZoneTo = farCenter + 18;
    return true;
  }

  bool placeLaser(_St st) {
    final beamFrom = st.entryClear + 78;
    if (st.w < beamFrom + 66) return false;
    final beamAt = rng.range(beamFrom, st.w - 66);
    final beamX = st.fromEntry(beamAt);
    final rect = Aabb(beamX - 8, st.top - 108, 16, 108);
    if (!columnClear(rect, st)) return false;
    final period = rng.range(2.9, 3.5);
    lasers.add(LaserDef(
      x1: beamX,
      y1: st.top - 104,
      x2: beamX,
      y2: st.top,
      period: period,
      onDuration: period - rng.range(1.35, 1.7),
      phase: rng.range(0, period),
    ));
    st.trapKind = 'laser';
    st.trapIndex = lasers.length - 1;
    st.stopX = beamX - st.dir * 52;
    st.trapZoneFrom = beamAt - 18;
    st.trapZoneTo = beamAt + 18;
    return true;
  }

  bool placeFaller(_St st) {
    var centerFrom = st.entryClear + 70;
    if (st.trapKind != null) {
      centerFrom = math.max(centerFrom, st.trapZoneTo + 76);
    }
    if (st.w < centerFrom + 88) return false;
    final centerAt = rng.range(centerFrom, st.w - 88);
    final cx = st.fromEntry(centerAt);
    if (st.top < 186) return false;
    final rect = Aabb(cx - 22, st.top - 176, 44, 176);
    if (!columnClear(rect, st)) return false;
    fallers.add(FallingDef(
      x: cx - 22,
      y: st.top - 170,
      w: 44,
      h: 44,
      landY: st.top - 44,
      shakeTime: rng.range(0.45, 0.6),
    ));
    if (st.trapKind == null) {
      st.trapKind = 'faller';
      st.trapIndex = fallers.length - 1;
      st.trapZoneFrom = centerAt - 30;
      st.trapZoneTo = centerAt + 30;
    }
    return true;
  }

  bool placeCrumbling(_St st) {
    if (st.w < 100 || st.w > 158) return false;
    crumbling.add(CrumblingPlatformDef(
      x: st.x,
      y: st.top,
      w: st.w,
      shakeTime: rng.range(0.6, 0.8),
    ));
    st.crumbling = true;
    st.trapKind = 'crumbling';
    st.trapIndex = crumbling.length - 1;
    st.trapZoneFrom = 0;
    st.trapZoneTo = st.w;
    return true;
  }

  final placers = <String, bool Function(_St)>{
    'spikes': placeSpikes,
    'sawLow': placeSawLow,
    'sawHigh': placeSawHigh,
    'guard': placeGuard,
    'laser': placeLaser,
    'faller': placeFaller,
    'crumbling': placeCrumbling,
  };
  bool unlocked(String kind) => switch (kind) {
        'crumbling' => profile.unlockCrumbling,
        'laser' => profile.unlockLaser,
        'faller' => profile.unlockFaller,
        'guard' => profile.unlockGuard,
        _ => true, // spikes and saws from the start
      };
  double weightOf(String kind, _St st) {
    final base = switch (kind) {
      'spikes' => 1.6,
      'sawLow' => 2.6,
      'sawHigh' => 2.0,
      'guard' => 2.6,
      'laser' => 2.8,
      'faller' => 6.0,
      'crumbling' => 1.2,
      _ => 1.0,
    };
    // Wide stations are precious: steer them toward patrol traps.
    final wideBonus =
        (kind == 'guard' || kind == 'sawLow') && st.w > 270 ? 1.8 : 1.0;
    return base * wideBonus / (1 + (used[kind] ?? 0));
  }

  final slots = stations
      .where((s) =>
          !s.isStair &&
          !s.noTrap &&
          // Spawn / entry / exit stations only host a high saw to run
          // under, and never on a checkpoint station.
          ((!s.isSpawn && !s.isEntry && !s.isExit) || !s.checkpointHere))
      .toList()
    ..sort(
        (a, b) => (b.w + rng.range(0, 60)).compareTo(a.w + rng.range(0, 60)));

  var budget = profile.trapTarget - trapCount;
  for (final st in slots) {
    if (budget <= 0) break;
    final kinds = placers.keys
        .where((k) =>
            unlocked(k) &&
            (used[k] ?? 0) < caps[k]! &&
            ((!st.isSpawn && !st.isEntry && !st.isExit) || k == 'sawHigh'))
        .toList();
    // Weighted order, then first placer that fits wins.
    kinds.sort((a, b) => (weightOf(b, st) * rng.range(0.4, 1.6))
        .compareTo(weightOf(a, st) * rng.range(0.4, 1.6)));
    for (final kind in kinds) {
      if (placers[kind]!(st)) {
        used[kind] = (used[kind] ?? 0) + 1;
        trapCount++;
        budget--;
        break;
      }
    }
  }

  // Wide stations in late levels may carry a second, passive trap:
  // a high saw beyond the first trap's zone (route unchanged).
  if (budget > 0 && (used['sawHigh'] ?? 0) < caps['sawHigh']!) {
    for (final st in slots) {
      if (budget <= 0) break;
      if (st.trapKind == null || st.trapKind == 'sawHigh') continue;
      if (st.trapKind == 'crumbling' || st.trapKind == 'faller') continue;
      if (st.w < 260) continue;
      if (placeSawHigh(st)) {
        used['sawHigh'] = (used['sawHigh'] ?? 0) + 1;
        trapCount++;
        budget--;
      }
    }
  }

  if (budget > 0 &&
      profile.unlockFaller &&
      (used['faller'] ?? 0) < caps['faller']!) {
    for (final st in slots) {
      if (budget <= 0) break;
      if (st.trapKind == null || st.trapKind == 'crumbling') continue;
      if (st.w < 280) continue;
      if (placeFaller(st)) {
        used['faller'] = (used['faller'] ?? 0) + 1;
        trapCount++;
        budget--;
      }
    }
  }

  // One pit-spike strip may fill the last budget slot; anything more
  // would let pit spikes crowd out the real trap variety, so the
  // candidate retries with the next seed instead.
  if (budget > 0 && pitGaps.isNotEmpty) {
    final pits = [...pitGaps];
    rng.shuffle(pits);
    var added = 0;
    for (final pit in pits) {
      // Fill only up to the profile minimum (or the final slot):
      // pit spikes must not crowd out trap variety.
      if (added >= 2 || (used['spikes'] ?? 0) >= 3) break;
      if (trapCount >= profile.trapMin &&
          budget != 1 &&
          !profile.keystone &&
          !shaft) {
        break;
      }
      spikes.add(SpikeDef(Aabb(pit.left + 8, 518, pit.width - 16, 14)));
      trapCount++;
      budget--;
      added++;
      used['spikes'] = (used['spikes'] ?? 0) + 1;
    }
  }
  if (trapCount < profile.trapMin) {
    throw _Retry('only $trapCount traps fit, need ${profile.trapMin}');
  }
  final distinctKinds =
      used.keys.where((k) => used[k]! > 0).length + (moverPit ? 1 : 0);
  if (!shaft && profile.trapTarget >= 3 && distinctKinds < 2) {
    throw const _Retry('trap variety too low');
  }

  // ---- station platforms (crumbling stations are not static) -------------
  for (final st in stations) {
    if (!st.crumbling) platforms.add(PlatformDef(st.box));
  }
  for (final branch in branches) {
    platforms.add(PlatformDef(branch.box));
  }

  // ---- gold ------------------------------------------------------------------
  final goldCandidates = <({double order, double x, double y, int priority})>[];
  void addGold(double order, double x, double y, {int priority = 0}) {
    if (x < 24 || x > 936 || y < 30 || y > 520) return;
    goldCandidates.add((order: order, x: x, y: y, priority: priority));
  }

  for (var i = 0; i < stations.length; i++) {
    final st = stations[i];
    for (final frac in [0.28, 0.52, 0.76]) {
      final from = st.w * frac;
      if (from > st.trapZoneFrom - 14 && from < st.trapZoneTo + 14) {
        continue;
      }
      addGold(i + frac, st.fromEntry(from), st.top - 26);
    }
    if (st.trapKind == 'spikes') {
      final mid = (st.trapZoneFrom + st.trapZoneTo) / 2;
      addGold(i + 0.45, st.fromEntry(mid - 18), st.top - 88, priority: 2);
      addGold(i + 0.58, st.fromEntry(mid + 18), st.top - 88, priority: 2);
    }
    if (i + 1 < stations.length) {
      final next = stations[i + 1];
      final gapMidX = (st.fromEntry(st.w) + next.entryEdge) / 2;
      if (st.row == next.row && !next.isStair && !st.isStair) {
        addGold(i + 0.92, gapMidX, st.top - 96, priority: 2);
      } else {
        addGold(i + 0.92, gapMidX, next.top - 36, priority: 1);
      }
    }
  }
  for (final branch in branches) {
    final hostIdx = stations.indexOf(branch.host);
    addGold(hostIdx + 0.62, branch.centerX - 30, branch.top - 26);
    addGold(hostIdx + 0.7, branch.centerX + 30, branch.top - 26);
  }
  if (shaft) {
    for (final y in [400.0, 312.0, 224.0]) {
      if (y > shaftTop + 56) addGold(90 + y / 1000, 909, y, priority: 1);
    }
  }
  if (moverPitLeft != null) {
    addGold(1.5, moverPitLeft + 110, 400, priority: 1);
    addGold(1.6, moverPitLeft + 190, 400, priority: 1);
  }

  goldCandidates.sort((a, b) => a.order.compareTo(b.order));
  final deduped = <({double order, double x, double y, int priority})>[];
  for (final c in goldCandidates) {
    final clash =
        deduped.any((d) => (d.x - c.x).abs() < 26 && (d.y - c.y).abs() < 26);
    if (!clash) deduped.add(c);
  }
  if (deduped.length < profile.goldMin) {
    throw const _Retry('not enough gold spots');
  }
  // Prefer gold on the walking route (station lines, treasure branch)
  // over arc gold, so most of it is collectable on a clean run.
  final onRoute = deduped.where((c) => c.priority == 0).toList();
  final pool = onRoute.length >= profile.goldTarget ? onRoute : deduped;
  final goldCount = math.min(profile.goldTarget, pool.length);
  final gold = <GoldDef>[];
  for (var i = 0; i < goldCount; i++) {
    final idx =
        goldCount == 1 ? 0 : (i * (pool.length - 1) / (goldCount - 1)).round();
    gold.add(GoldDef(pool[idx].x, pool[idx].y));
  }

  // ---- exit / spawn ------------------------------------------------------------
  final spawnStation = stations.firstWhere((s) => s.isSpawn);
  final double exitCenterX;
  final double exitFeetY;
  final Aabb exitBox;
  if (shaft) {
    exitCenterX = 738;
    exitFeetY = shaftTop;
    exitBox = Aabb(712, shaftTop - 52, 52, 52);
  } else {
    final exitStation = stations.firstWhere((s) => s.isExit);
    exitCenterX = exitStation.fromEntry(exitStation.w - 34);
    exitFeetY = exitStation.top;
    exitBox = Aabb(exitCenterX - 26, exitFeetY - 52, 52, 52);
  }

  // ---- route ---------------------------------------------------------------------
  final route = <RouteStep>[];
  for (var i = 0; i < stations.length; i++) {
    final st = stations[i];
    if (st.isSpawn) continue;
    final branch = branches.where((b) => identical(b.host, st)).firstOrNull;
    if (branch != null) {
      // Take off ~110px from the branch centre so one short hop lands
      // on the branch instead of dropping underneath it.
      route.add(RouteStep.go(st.fromEntry(math.max(24, st.w - 181)), st.top,
          precise: true));
      route.add(RouteStep.go(branch.centerX, branch.top, shortHop: true));
      route.add(RouteStep.go(st.exitPointX, st.top));
    } else if (st.isExit) {
      route.add(RouteStep.go(exitCenterX, st.top));
    } else if (st.trapKind == 'laser') {
      route.add(RouteStep.go(st.stopX, st.top, precise: true));
      route.add(RouteStep.wait(RouteStepKind.waitLaser, st.trapIndex, st.dir));
      route.add(RouteStep.go(st.exitPointX, st.top));
    } else if (st.trapKind == 'guard' || st.trapKind == 'sawLow') {
      route.add(RouteStep.go(st.stopX, st.top, precise: true));
      route.add(RouteStep.wait(
          st.trapKind == 'guard'
              ? RouteStepKind.waitGuard
              : RouteStepKind.waitSaw,
          st.trapIndex,
          st.dir));
      // Aim well past the patrol: stopping inside it is fatal. The
      // next station's own waypoint takes over from there.
      final next = i + 1 < stations.length ? stations[i + 1] : null;
      if (next != null && next.isStair) {
        route.add(RouteStep.go(st.exitPointX, st.top));
      } else if (next != null && next.branchHost) {
        // Land ready for the treasure-branch takeoff.
        route.add(RouteStep.go(
            next.fromEntry(math.max(24, next.w - 181)), next.top,
            precise: true));
      } else {
        route.add(RouteStep.go(
            st.fromEntry(math.min(st.w - 36, st.trapZoneTo + 150)), st.top));
      }
    } else if (st.trapKind == 'crumbling') {
      // Never stop on a crumbling platform: aim past it.
      final next = stations[i + 1];
      if (next.isExit) {
        route.add(RouteStep.go(exitCenterX, next.top));
      } else if (next.isStair) {
        route.add(RouteStep.go(next.exitPointX, next.top));
      } else {
        route.add(RouteStep.go(next.fromEntry(44), next.top));
      }
    } else {
      route.add(RouteStep.go(st.exitPointX, st.top));
    }
    if (st.isBoarding) {
      route.add(const RouteStep.wait(RouteStepKind.waitMoverBoard, 0, 1));
      route.add(RouteStep.go(moverPitLeft! + 68, 436, shortHop: true));
      route.add(const RouteStep.wait(RouteStepKind.rideMover, 0, 1));
    }
  }
  if (shaft) {
    route.add(const RouteStep.go(909, 492));
    route.add(RouteStep.go(909, shaftTop));
    route.add(RouteStep.go(exitCenterX, shaftTop));
  }

  // ---- text ------------------------------------------------------------------------
  final feature = shaft
      ? 'shaft'
      : moverPit
          ? 'mover'
          : [
              'laser',
              'guard',
              'faller',
              'crumbling',
              'sawLow',
              'sawHigh',
              'spikes'
            ].firstWhere((k) => (used[k] ?? 0) > 0, orElse: () => 'default');
  final hintKind =
      feature == 'sawLow' || feature == 'sawHigh' ? 'saw' : feature;
  final level = LevelDef(
    id: id,
    name: levelNameFor(id),
    subtitle: profile.keystone
        ? rng.pick(_keystoneSubtitles)
        : rng.pick(_subtitleTemplates),
    hint: rng.pick(_hintTemplates[hintKind]!),
    spawnX: spawnStation.fromEntry(46),
    spawnFeetY: spawnStation.top,
    platforms: platforms,
    movers: movers,
    saws: saws,
    spikes: spikes,
    lasers: lasers,
    fallers: fallers,
    guards: guards,
    gold: gold,
    treasures: [
      for (var i = 0; i < branches.length; i++)
        TreasureDef(
            branches[i].centerX, branches[i].top - 30, _treasureNameFor(id, i)),
    ],
    checkpoints: [
      for (final st in checkpointStations) CheckpointDef(st.centerX, st.top),
    ],
    crumbling: crumbling,
    secrets: [
      for (final branch in branches)
        SecretAlcoveDef(
          x: branch.box.x - 6,
          y: math.max(18, branch.top - 92),
          w: 92,
          h: branch.top - math.max(18, branch.top - 92),
          label: theme.alcoveLabels[
              (id + branches.indexOf(branch)) % theme.alcoveLabels.length],
        ),
    ],
    exit: ExitDef(exitBox),
  );

  if (!mirrored) return _Candidate(level, route, archetype, false);
  return _Candidate(
    _mirrorLevel(level),
    [for (final step in route) step.mirrored()],
    archetype,
    true,
  );
}

Aabb _mirrorBox(Aabb b) => Aabb(kWorldWidth - (b.x + b.w), b.y, b.w, b.h);

LevelDef _mirrorLevel(LevelDef l) => LevelDef(
      id: l.id,
      name: l.name,
      subtitle: l.subtitle,
      hint: l.hint,
      spawnX: kWorldWidth - l.spawnX,
      spawnFeetY: l.spawnFeetY,
      platforms: [for (final p in l.platforms) PlatformDef(_mirrorBox(p.box))],
      movers: [
        for (final m in l.movers)
          MovingPlatformDef(
            x: kWorldWidth - (m.x + m.dx + m.w),
            y: m.y,
            w: m.w,
            h: m.h,
            dx: m.dx,
            dy: m.dy,
            period: m.period,
            phase: m.phase + m.period / 2,
          ),
      ],
      saws: [
        for (final s in l.saws)
          SawDef(
            cx: kWorldWidth - (s.cx + s.dx),
            cy: s.cy,
            r: s.r,
            dx: s.dx,
            dy: s.dy,
            period: s.period,
            phase: s.phase + s.period / 2,
          ),
      ],
      spikes: [for (final s in l.spikes) SpikeDef(_mirrorBox(s.box))],
      lasers: [
        for (final laser in l.lasers)
          LaserDef(
            x1: kWorldWidth - laser.x1,
            y1: laser.y1,
            x2: kWorldWidth - laser.x2,
            y2: laser.y2,
            period: laser.period,
            onDuration: laser.onDuration,
            phase: laser.phase,
          ),
      ],
      fallers: [
        for (final f in l.fallers)
          FallingDef(
            x: kWorldWidth - (f.x + f.w),
            y: f.y,
            w: f.w,
            h: f.h,
            landY: f.landY,
            shakeTime: f.shakeTime,
            landedTime: f.landedTime,
          ),
      ],
      guards: [
        for (final g in l.guards)
          GuardDef(
            startX: kWorldWidth - g.startX,
            feetY: g.feetY,
            minX: kWorldWidth - g.maxX,
            maxX: kWorldWidth - g.minX,
            speed: g.speed,
            startDir: -g.startDir,
          ),
      ],
      gold: [for (final g in l.gold) GoldDef(kWorldWidth - g.cx, g.cy)],
      treasures: [
        for (final t in l.treasures)
          TreasureDef(kWorldWidth - t.cx, t.cy, t.name),
      ],
      checkpoints: [
        for (final c in l.checkpoints)
          CheckpointDef(kWorldWidth - c.x, c.feetY),
      ],
      crumbling: [
        for (final c in l.crumbling)
          CrumblingPlatformDef(
            x: kWorldWidth - (c.x + c.w),
            y: c.y,
            w: c.w,
            h: c.h,
            shakeTime: c.shakeTime,
            resetTime: c.resetTime,
          ),
      ],
      secrets: [
        for (final s in l.secrets)
          SecretAlcoveDef(
            x: kWorldWidth - (s.x + s.w),
            y: s.y,
            w: s.w,
            h: s.h,
            label: s.label,
          ),
      ],
      exit: ExitDef(_mirrorBox(l.exit.box)),
    );


// ---------------------------------------------------------------------------
// Variety proof batch: world 1 (levels 4-20) rebuilt with distinct
// patterns. Levels 1-3 stay hand-built; worlds 2-10 stay legacy until
// Ibrahim judges this batch. New mechanics introduced gradually:
// spring pad (4, safe teach), pendulum blade (5, timing teach),
// lantern guard (6, stealth teach), key + door (7), then combinations,
// and a no-combat Warden finale at 20 (steal his key, never fight).
// Every pattern differs from its neighbours; routes are emitted with
// the geometry so the bot proves each room completable with zero deaths.
// ---------------------------------------------------------------------------

class _PB {
  final platforms = <PlatformDef>[
    const PlatformDef(Aabb(0, 0, 16, kWorldHeight)),
    const PlatformDef(Aabb(kWorldWidth - 16, 0, 16, kWorldHeight)),
    const PlatformDef(Aabb(0, 0, kWorldWidth, 16)),
  ];
  final movers = <MovingPlatformDef>[];
  final saws = <SawDef>[];
  final spikes = <SpikeDef>[];
  final lasers = <LaserDef>[];
  final fallers = <FallingDef>[];
  final guards = <GuardDef>[];
  final gold = <GoldDef>[];
  final treasures = <TreasureDef>[];
  final checkpoints = <CheckpointDef>[];
  final crumbling = <CrumblingPlatformDef>[];
  final secrets = <SecretAlcoveDef>[];
  final springs = <SpringPadDef>[];
  final pendulums = <PendulumDef>[];
  final lanterns = <LanternGuardDef>[];
  final keys = <KeyDef>[];
  final doors = <DoorDef>[];

  void plat(double x, double y, double w, [double h = 18]) =>
      platforms.add(PlatformDef(Aabb(x, y, w, h)));
  void floor([double x = 0, double w = kWorldWidth]) =>
      plat(x, 492, w, 48);
  void pitFloor(double x, double w) {
    plat(x, 532, w, 8);
    spikes.add(SpikeDef(Aabb(x + 6, 516, w - 12, 16)));
  }

  void goldLine(double x, double y, int n, [double gap = 34]) {
    for (var i = 0; i < n; i++) {
      gold.add(GoldDef(x + i * gap, y));
    }
  }

  void goldArc(double cx, double baseY) {
    gold.add(GoldDef(cx - 34, baseY));
    gold.add(GoldDef(cx, baseY - 26));
    gold.add(GoldDef(cx + 34, baseY));
  }

  GeneratedLevel done(
    int id,
    String name,
    String pattern,
    String hint,
    double spawnX,
    double spawnFeetY,
    Aabb exit,
    List<RouteStep> route,
  ) {
    // Shipped-content standards: a secret alcove in every room, at
    // least 10 gold (15 on keystones), 2 checkpoints on keystones.
    if (secrets.isEmpty && treasures.isNotEmpty) {
      final t = treasures.first;
      secrets.add(SecretAlcoveDef(
          x: (t.cx - 54).clamp(18, kWorldWidth - 126),
          y: (t.cy - 66).clamp(18, kWorldHeight - 114),
          w: 108,
          h: 96,
          label: 'Hidden alcove'));
    }
    final goldFloor = id % 10 == 0 ? 15 : 10;
    var padX = exit.centerX - 220;
    while (gold.length < goldFloor && padX < exit.centerX + 60) {
      gold.add(GoldDef(padX, exit.bottom - 18));
      padX += 36;
    }
    if (id % 10 == 0 && checkpoints.length < 2) {
      checkpoints.add(CheckpointDef(exit.centerX - 90, exit.bottom));
    }
    final level = LevelDef(
      id: id,
      name: name,
      subtitle: 'Golden Vaults - ${pattern.replaceAll('-', ' ')}',
      hint: hint,
      spawnX: spawnX,
      spawnFeetY: spawnFeetY,
      platforms: platforms,
      movers: movers,
      saws: saws,
      spikes: spikes,
      lasers: lasers,
      fallers: fallers,
      guards: guards,
      gold: gold,
      treasures: treasures,
      checkpoints: checkpoints,
      crumbling: crumbling,
      secrets: secrets,
      springs: springs,
      pendulums: pendulums,
      lanterns: lanterns,
      keys: keys,
      doors: doors,
      pattern: pattern,
      exit: ExitDef(exit),
    );
    return GeneratedLevel(
      level: level,
      route: route,
      seed: 0xB001 + id,
      attempts: 1,
      archetype: pattern,
      mirrored: false,
    );
  }
}

RouteStep _go(double x, double feetY, {bool precise = false}) =>
    RouteStep.go(x, feetY, precise: precise);
RouteStep _waitPendulum(int index, int dir) =>
    RouteStep.wait(RouteStepKind.waitPendulum, index, dir);
RouteStep _waitLantern(int index, int dir) =>
    RouteStep.wait(RouteStepKind.waitLantern, index, dir);
RouteStep _waitLanternFar(int index) =>
    RouteStep.wait(RouteStepKind.waitLanternFar, index, 1);
RouteStep _waitLaser(int index, int dir) =>
    RouteStep.wait(RouteStepKind.waitLaser, index, dir);
RouteStep _waitMover(int index, int dir) =>
    RouteStep.wait(RouteStepKind.waitMoverBoard, index, dir);
RouteStep _rideMover(int index, int dir) =>
    RouteStep.wait(RouteStepKind.rideMover, index, dir);

GeneratedLevel _proofLevel(int id) {
  final b = _PB();
  switch (id) {
    case 4: // spring-teach: safe bounce to the chest ledge
      b.floor(0, 540);
      b.plat(580, 300, 380);
      b.springs.add(const SpringPadDef(x: 472, y: 478));
      b.spikes.add(const SpikeDef(Aabb(250, 476, 56, 16)));
      b.checkpoints.add(const CheckpointDef(640, 300));
      b.goldArc(495, 400);
      b.goldLine(660, 272, 4);
      b.treasures.add(const TreasureDef(618, 268, 'Topaz of the Spring Gallery'));
      b.secrets.add(const SecretAlcoveDef(x: 584, y: 202, w: 110, h: 98, label: 'Topaz alcove'));
      return b.done(id, 'Spring Gallery', 'spring-teach',
          'Step on the coral spring pad and steer onto the ledge.',
          62, 492, const Aabb(872, 248, 52, 52),
          [_go(618, 300), _go(880, 300)]);
    case 5: // pendulum-teach: timed dash through a guarded doorway
      b.floor();
      b.plat(460, 150, 18, 250); // doorway wall, gap below y400
      b.pendulums.add(const PendulumDef(pivotX: 469, pivotY: 150, length: 300, swing: 0.6, period: 4.4));
      b.plat(120, 400, 130);
      b.plat(700, 400, 130);
      b.checkpoints.add(const CheckpointDef(560, 492));
      b.goldLine(150, 464, 3);
      b.goldArc(469, 470);
      b.goldLine(720, 372, 3);
      b.treasures.add(const TreasureDef(765, 368, 'Opal of the Pendulum Hall'));
      return b.done(id, 'Pendulum Hall', 'pendulum-teach',
          'The blade guards the doorway. Wait for it to swing away, then dash.',
          62, 492, const Aabb(872, 440, 52, 52),
          [_go(238, 492, precise: true), _waitPendulum(0, 1), _go(765, 400), _go(720, 492), _go(880, 492)]);
    case 6: // lantern-teach: follow behind the vision cone
      b.saws.add(const SawDef(cx: 225, cy: 462, r: 20, dx: 85, period: 5.0));
      b.floor();
      b.plat(120, 420, 140);
      b.plat(300, 340, 120);
      b.lanterns.add(const LanternGuardDef(startX: 800, feetY: 492, minX: 560, maxX: 820, speed: 54, chaseSpeed: 148, vision: 188, startDir: -1));
      b.plat(672, 446, 90);
      b.plat(790, 400, 130);
      b.checkpoints.add(const CheckpointDef(452, 492));
      b.goldLine(140, 392, 3);
      b.goldLine(320, 312, 3);
      b.goldArc(690, 372);
      b.treasures.add(const TreasureDef(360, 308, 'Pearl of the Lantern Watch'));
      b.secrets.add(const SecretAlcoveDef(x: 306, y: 244, w: 108, h: 96, label: 'Pearl alcove'));
      return b.done(id, 'Lantern Watch', 'lantern-teach',
          'Stay out of the lantern light. Follow behind him, then slip past.',
          62, 492, const Aabb(872, 348, 52, 52),
          [_go(185, 420), _go(360, 340), _go(355, 492, precise: true), _waitLantern(0, 1), _go(720, 400), _go(880, 400)]);
    case 7: // key-return: climb for the key, come back to the door
      b.pendulums.add(const PendulumDef(pivotX: 760, pivotY: 300, length: 150, swing: 0.6, period: 4.8));
      b.floor();
      b.plat(170, 420, 130);
      b.plat(340, 348, 130);
      b.plat(510, 276, 150);
      b.keys.add(const KeyDef(585, 240));
      b.doors.add(const DoorDef(Aabb(824, 392, 22, 100)));
      b.spikes.add(const SpikeDef(Aabb(660, 476, 76, 16)));
      b.checkpoints.add(const CheckpointDef(782, 492));
      b.goldLine(200, 402, 3);
      b.goldLine(375, 330, 3);
      b.goldArc(698, 402);
      b.treasures.add(const TreasureDef(545, 240, 'Garnet of the Brass Key'));
      return b.done(id, 'The Brass Key', 'key-return',
          'The chest door is locked. Climb for the brass key first.',
          62, 492, const Aabb(872, 440, 52, 52),
          [_go(235, 420), _go(405, 348), _go(545, 276), _go(585, 276), _go(760, 492), _go(720, 492), _go(880, 492)]);
    case 8: // platform-ride: vertical then horizontal movers over spikes
      b.floor(0, 240);
      b.pitFloor(240, 480);
      b.floor(720, 240);
      b.plat(250, 420, 110);
      b.movers.add(const MovingPlatformDef(x: 400, y: 420, w: 86, dx: 220, period: 5.2));
      b.plat(716, 362, 90);
      b.plat(760, 300, 200);
      b.checkpoints.add(const CheckpointDef(760, 492));
      b.goldArc(480, 400);
      b.goldLine(700, 245, 4, 50);
      b.treasures.add(const TreasureDef(800, 268, 'Emerald of the Sky Ride'));
      return b.done(id, 'Sky Ride', 'platform-ride',
          'Ride the lifts across the spike pit. Patience pays.',
          62, 492, const Aabb(872, 248, 52, 52),
          [
            _go(305, 420, precise: true),
            _waitMover(0, 1),
            _go(443, 420),
            _rideMover(0, 1),
            _go(700, 300, precise: true),
            _go(880, 300),
          ]);
    case 9: // crumble-floor: keep moving across dropping stones
      b.saws.add(const SawDef(cx: 482, cy: 462, r: 20, dx: 120, period: 5.8));
      b.floor(0, 220);
      b.pitFloor(220, 520);
      b.floor(740, 220);
      for (var i = 0; i < 5; i++) {
        b.crumbling.add(CrumblingPlatformDef(x: 238 + i * 102, y: 420, w: 88, shakeTime: 0.85));
      }
      b.checkpoints.add(const CheckpointDef(770, 492));
      b.goldLine(282, 402, 3, 204);
      b.goldLine(384, 368, 3, 204);
      b.treasures.add(const TreasureDef(482, 384, 'Topaz of the Dropping Stones'));
      return b.done(id, 'Dropping Stones', 'crumble-floor',
          'The stones drop if you linger. Keep moving, little thief.',
          62, 492, const Aabb(872, 440, 52, 52),
          [_go(282, 420), _go(486, 420), _go(690, 420), _go(800, 492), _go(880, 492)]);
    case 10: // keystone: spring + pendulum combined
      b.floor(0, 460);
      b.plat(500, 310, 460);
      b.springs.add(const SpringPadDef(x: 392, y: 478));
      b.plat(720, 120, 18, 120); // doorway wall, gap below
      b.pendulums.add(const PendulumDef(pivotX: 729, pivotY: 120, length: 160, swing: 0.6, period: 5.2));
      b.checkpoints.add(const CheckpointDef(560, 310));
      b.goldArc(415, 400);
      b.goldLine(540, 282, 3);
      b.goldArc(729, 286);
      b.treasures.add(const TreasureDef(545, 272, 'Opal of the Spring Keystone'));
      b.treasures.add(const TreasureDef(860, 272, 'Garnet of the Spring Keystone'));
      return b.done(id, 'Spring Keystone', 'keystone-combo',
          'Spring up, then time the blade on the ledge.',
          62, 492, const Aabb(872, 258, 52, 52),
          [_go(560, 310, precise: true), _waitPendulum(0, 1), _go(880, 310)]);
    case 11: // chase: get spotted on purpose, spring away
      b.floor();
      b.plat(640, 300, 320);
      b.springs.add(const SpringPadDef(x: 556, y: 478));
      b.lanterns.add(const LanternGuardDef(startX: 430, feetY: 492, minX: 330, maxX: 520, speed: 62, chaseSpeed: 146, vision: 198, startDir: -1));
      b.checkpoints.add(const CheckpointDef(700, 300));
      b.goldLine(180, 464, 3);
      b.goldArc(579, 400);
      b.goldLine(700, 272, 3);
      b.treasures.add(const TreasureDef(680, 268, 'Pearl of the Lantern Chase'));
      return b.done(id, 'Lantern Chase', 'chase-escape',
          'He will spot you. Outrun the light and spring to safety.',
          62, 492, const Aabb(872, 248, 52, 52),
          [_go(700, 340), _go(880, 300)]);
    case 12: // timing corridor: laser, pendulum doorway, saw
      b.floor();
      b.lasers.add(const LaserDef(x1: 330, y1: 380, x2: 330, y2: 492, period: 2.6, onDuration: 1.4));
      b.plat(330, 352, 36, 28);
      b.plat(560, 150, 18, 250);
      b.pendulums.add(const PendulumDef(pivotX: 569, pivotY: 150, length: 300, swing: 0.6, period: 4.4));
      b.saws.add(const SawDef(cx: 730, cy: 462, r: 22, dx: 85, period: 5.6));
      b.plat(716, 398, 150); // ledge over the wide saw patrol
      b.checkpoints.add(const CheckpointDef(640, 492));
      b.goldArc(569, 470);
      b.goldLine(640, 464, 3);
      b.goldLine(740, 370, 3);
      b.treasures.add(const TreasureDef(150, 392, 'Emerald of the Timing Corridor'));
      b.plat(110, 420, 90, 14);
      return b.done(id, 'Timing Corridor', 'timing-corridor',
          'Beam, blade and saw: one rhythm at a time.',
          62, 492, const Aabb(872, 440, 52, 52),
          [
            _go(150, 420),
            _go(255, 492, precise: true),
            _waitLaser(0, 1),
            _go(392, 492, precise: true),
            _waitPendulum(0, 1),
            _go(790, 398),
            _go(880, 492),
          ]);
    case 13: // vertical climb: spring into a wall-jump shaft
      b.crumbling.add(const CrumblingPlatformDef(x: 760, y: 220, w: 90, shakeTime: 0.9));
      b.floor();
      b.plat(560, 260, 18, 170); // shaft left wall, entry below
      b.plat(690, 150, 18, 342); // shaft right wall
      b.plat(708, 150, 252, 18); // chest platform
      b.springs.add(const SpringPadDef(x: 596, y: 478));
      b.spikes.add(const SpikeDef(Aabb(312, 476, 56, 16)));
      b.checkpoints.add(const CheckpointDef(620, 492));
      b.goldArc(340, 440);
      b.gold.add(const GoldDef(634, 380));
      b.gold.add(const GoldDef(634, 280));
      b.goldLine(760, 122, 3);
      b.treasures.add(const TreasureDef(745, 112, 'Topaz of the High Shaft'));
      return b.done(id, 'The High Shaft', 'vertical-climb',
          'Spring into the shaft, then wall-jump to the top.',
          62, 492, const Aabb(872, 98, 52, 52),
          [_go(470, 492), _go(619, 492), _go(634, 150), _go(880, 150)]);
    case 14: // stealth: two lanterns, opposite patrols, safe alcove
      b.spikes.add(const SpikeDef(Aabb(250, 476, 56, 16)));
      b.floor();
      b.plat(110, 400, 120); // shelter ledge above first patrol
      b.plat(430, 420, 110); // shelter ledge between patrols
      b.lanterns.add(const LanternGuardDef(startX: 300, feetY: 492, minX: 240, maxX: 400, speed: 58, chaseSpeed: 154, vision: 202, startDir: 1));
      b.lanterns.add(const LanternGuardDef(startX: 760, feetY: 492, minX: 620, maxX: 830, speed: 50, chaseSpeed: 150, vision: 180, startDir: -1));
      b.plat(600, 420, 90);
      b.plat(720, 380, 130);
      b.checkpoints.add(const CheckpointDef(485, 420));
      b.goldLine(450, 392, 3);
      b.goldArc(320, 462);
      b.goldArc(725, 362);
      b.treasures.add(const TreasureDef(485, 388, 'Opal of the Quiet Patrol'));
      b.secrets.add(const SecretAlcoveDef(x: 434, y: 324, w: 102, h: 96, label: 'Opal alcove'));
      return b.done(id, 'Quiet Patrol', 'stealth-patrols',
          'Two lanterns, one quiet ledge. Move when backs are turned.',
          62, 492, const Aabb(872, 440, 52, 52),
          [
            _go(170, 400, precise: true),
            _waitLantern(0, 1),
            _go(485, 420),
            _waitLantern(1, 1),
            _go(785, 380),
            _go(905, 492),
          ]);
    case 15: // treasure-risk: easy main path, guarded optional treasure
      b.floor();
      b.plat(360, 400, 240);
      b.pendulums.add(const PendulumDef(pivotX: 480, pivotY: 180, length: 172, swing: 0.6, period: 4.8));
      b.springs.add(const SpringPadDef(x: 252, y: 478));
      b.spikes.add(const SpikeDef(Aabb(718, 476, 44, 16)));
      b.checkpoints.add(const CheckpointDef(640, 492));
      b.goldArc(736, 440);
      b.goldLine(400, 372, 3);
      b.treasures.add(const TreasureDef(480, 362, 'Garnet of the Risky Alcove'));
      b.secrets.add(const SecretAlcoveDef(x: 424, y: 300, w: 112, h: 100, label: 'Garnet alcove'));
      return b.done(id, 'Risky Alcove', 'treasure-risk',
          'The chest is easy. The garnet under the blade is not.',
          62, 492, const Aabb(872, 440, 52, 52),
          [_go(205, 492, precise: true), _waitPendulum(0, 1), _go(400, 400, precise: true), _waitPendulum(0, 1), _go(480, 400), _go(640, 492), _go(720, 492), _go(880, 492)]);
    case 16: // faller gauntlet: falling blocks and spikes
      b.floor();
      b.fallers.add(const FallingDef(x: 330, y: 300, landY: 448));
      b.fallers.add(const FallingDef(x: 560, y: 300, landY: 448));
      b.fallers.add(const FallingDef(x: 760, y: 300, landY: 448));
      b.spikes.add(const SpikeDef(Aabb(440, 476, 72, 16)));
      b.spikes.add(const SpikeDef(Aabb(650, 476, 64, 16)));
      b.checkpoints.add(const CheckpointDef(250, 492));
      b.goldArc(352, 464);
      b.goldArc(476, 464);
      b.goldArc(582, 464);
      b.treasures.add(const TreasureDef(150, 392, 'Pearl of the Falling Stones'));
      b.plat(110, 420, 90, 14);
      return b.done(id, 'Falling Stones', 'faller-gauntlet',
          'Stone shakes before it drops. Bait it, then run.',
          62, 492, const Aabb(872, 440, 52, 52),
          [_go(150, 420), _go(720, 492), _go(880, 492)]);
    case 17: // sky-ride: springs and a mover across the pit
      b.floor(0, 220);
      b.pitFloor(220, 520);
      b.floor(740, 220);
      b.plat(330, 360, 130);
      b.springs.add(const SpringPadDef(x: 168, y: 478));
      b.movers.add(const MovingPlatformDef(x: 520, y: 360, w: 86, dx: 150, period: 4.6));
      b.plat(760, 300, 200);
      b.checkpoints.add(const CheckpointDef(395, 360));
      b.goldArc(250, 300);
      b.goldLine(700, 245, 4, 50);
      b.treasures.add(const TreasureDef(395, 328, 'Emerald of the Sky Springs'));
      return b.done(id, 'Sky Springs', 'sky-ride',
          'Spring, land, ride. The pit is wide but the sky is yours.',
          62, 492, const Aabb(872, 248, 52, 52),
          [
            _go(443, 360, precise: true),
            _waitMover(0, 1),
            _go(563, 360),
            _rideMover(0, 1),
            _go(720, 300, precise: true),
            _go(880, 300),
          ]);
    case 18: // key under watch: lantern guards the key ledge
      b.saws.add(const SawDef(cx: 170, cy: 462, r: 20, dx: 85, period: 5.8));
      b.floor();
      b.plat(300, 420, 140);
      b.plat(500, 348, 300);
      b.keys.add(const KeyDef(740, 312));
      b.lanterns.add(const LanternGuardDef(startX: 620, feetY: 348, minX: 540, maxX: 690, speed: 60, chaseSpeed: 156, vision: 180, startDir: 1));
      b.doors.add(const DoorDef(Aabb(824, 392, 22, 100)));
      b.checkpoints.add(const CheckpointDef(370, 420));
      b.goldLine(320, 392, 3);
      b.goldLine(540, 320, 3);
      b.treasures.add(const TreasureDef(545, 312, 'Topaz of the Watched Key'));
      return b.done(id, 'The Watched Key', 'key-under-watch',
          'The key sits in lantern light. Steal it behind his back.',
          62, 492, const Aabb(872, 440, 52, 52),
          [
            _go(370, 420),
            _waitLantern(0, -1),
            _go(740, 348),
            _go(720, 492),
            _go(880, 492),
          ]);
    case 19: // synthesis: spring, pendulum, lantern, key and door
      b.floor(0, 420);
      b.plat(460, 310, 500);
      b.springs.add(const SpringPadDef(x: 332, y: 478));
      b.plat(640, 120, 18, 120);
      b.pendulums.add(const PendulumDef(pivotX: 649, pivotY: 120, length: 160, swing: 0.6, period: 5.2));
      b.keys.add(const KeyDef(790, 274));
      b.lanterns.add(const LanternGuardDef(startX: 865, feetY: 310, minX: 812, maxX: 878, speed: 56, chaseSpeed: 150, vision: 168, startDir: -1));
      b.doors.add(const DoorDef(Aabb(880, 218, 20, 92)));
      b.checkpoints.add(const CheckpointDef(520, 310));
      b.goldArc(355, 400);
      b.goldLine(490, 282, 3);
      b.treasures.add(const TreasureDef(520, 272, 'Opal of the Grand Synthesis'));
      return b.done(id, 'Grand Synthesis', 'synthesis',
          'Everything you learned, one room. Breathe, then move.',
          62, 492, const Aabb(900, 258, 44, 52),
          [
            _go(355, 492),
            _go(500, 310, precise: true),
            _waitPendulum(0, 1),
            _go(790, 310),
            _go(920, 310),
          ]);
    case 20: // warden finale: steal the Warden's key, spring to the door
      b.floor();
      b.plat(620, 340, 340);
      b.springs.add(const SpringPadDef(x: 500, y: 478));
      b.keys.add(const KeyDef(470, 456));
      b.lanterns.add(const LanternGuardDef(startX: 470, feetY: 492, minX: 360, maxX: 560, speed: 60, chaseSpeed: 156, vision: 212, startDir: 1, isWarden: true));
      b.plat(760, 150, 18, 110);
      b.pendulums.add(const PendulumDef(pivotX: 769, pivotY: 150, length: 160, swing: 0.6, period: 5.2));
      b.doors.add(const DoorDef(Aabb(856, 248, 20, 92)));
      b.plat(110, 400, 130);
      b.checkpoints.add(const CheckpointDef(620, 340));
      b.goldLine(150, 464, 3);
      b.goldArc(563, 400);
      b.goldLine(650, 312, 3);
      b.treasures.add(const TreasureDef(660, 308, 'Crown Jewel of the Warden'));
      b.treasures.add(const TreasureDef(905, 308, 'Grand Keystone of Golden Vaults'));
      b.secrets.add(const SecretAlcoveDef(x: 618, y: 202, w: 104, h: 98, label: 'Warden alcove'));
      return b.done(id, 'The Warden of Keys', 'warden-finale',
          'Steal the key from the Warden\'s watch. Never fight him — outwit him.',
          62, 492, const Aabb(900, 288, 44, 52),
          [
            _go(175, 400, precise: true),
            _waitLanternFar(0),
            _go(470, 492),
            _go(523, 492, precise: true),
            _go(655, 340, precise: true),
            _waitPendulum(0, 1),
            _go(920, 340),
          ]);
    default:
      throw ArgumentError.value(id, 'id', 'proof levels are 4..20');
  }
}

// ---------------------------------------------------------------------------
// Public entry point: deterministic seed + validator retry loop.
// ---------------------------------------------------------------------------
final Map<int, GeneratedLevel> _cache = {};

/// Generate level [id] (4..200). Deterministic: the same id always
/// produces the identical level, route and seed. Candidates that fail
/// [validateLevel] are retried with the next seed in the sequence.
GeneratedLevel generateLevel(int id) {
  if (id < 4 || id > 200) {
    throw ArgumentError.value(id, 'id', 'generated levels are 4..200');
  }
  final cached = _cache[id];
  if (cached != null) return cached;
  // Variety proof batch: world 1 (4-20) rebuilt with distinct patterns.
  if (id <= 20) {
    final proof = _proofLevel(id);
    _cache[id] = proof;
    return proof;
  }
  final profile = difficultyForLevel(id);
  final baseSeed = (0x5EED0000 + id * 7919) & 0xFFFFFFFF;
  var lastFailure = 'no attempts';
  for (var attempt = 0; attempt < 128; attempt++) {
    final seed = (baseSeed + attempt * 104729) & 0xFFFFFFFF;
    try {
      final candidate = _buildCandidate(id, profile, Rng(seed));
      final violations = validateLevel(candidate.level, profile: profile);
      if (violations.isEmpty) {
        final generated = GeneratedLevel(
          level: candidate.level,
          route: candidate.route,
          seed: seed,
          attempts: attempt + 1,
          archetype: candidate.archetype,
          mirrored: candidate.mirrored,
        );
        _cache[id] = generated;
        return generated;
      }
      lastFailure = violations.join('; ');
    } on _Retry catch (e) {
      lastFailure = e.reason;
    }
  }
  throw StateError('could not generate a valid level $id: $lastFailure');
}
