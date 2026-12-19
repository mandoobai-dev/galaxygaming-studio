/// The three hand-built vault rooms. Pure Dart (engine layer).
///
/// Design notes (all coordinates in the 960x540 room):
///  * Jump apex is ~145 px and a full-speed jump travels ~200 px, so every
///    mandatory gap is <= 90 px wide and every mandatory ledge <= 82 px up:
///    challenging to time, never pixel-perfect.
///  * Level 1 teaches: run, tunnel, gap, spikes, saw, stairs, treasure
///    detour. Level 2 adds: moving platform, timed laser, guard, falling
///    block, wall-jump shaft. Level 3 combines everything, zig-zagging
///    back across the top of the room.
library;

import 'level.dart';

PlatformDef _p(double x, double y, double w, double h) =>
    PlatformDef(Aabb(x, y, w, h));

/// Outer shell shared by every room: side walls + ceiling.
List<PlatformDef> _shell() => [
      _p(0, 0, 16, kWorldHeight),
      _p(kWorldWidth - 16, 0, 16, kWorldHeight),
      _p(0, 0, kWorldWidth, 16),
    ];

final LevelDef level1 = LevelDef(
  id: 1,
  name: 'Training Vault',
  subtitle: 'Learn the ropes, little thief',
  hint: 'Move with arrows or buttons. Hold jump to leap higher, '
      'tap for a short hop. Grab the gold, reach the chest!',
  spawnX: 62,
  spawnFeetY: 492,
  platforms: [
    ..._shell(),
    _p(0, 492, 300, 48), // left floor
    _p(300, 532, 80, 8), // pit floor under the gap
    _p(380, 492, 580, 48), // right floor
    _p(150, 430, 130, 18), // tunnel roof (44 px headroom)
    _p(300, 366, 100, 18), // treasure approach
    _p(36, 288, 110, 18), // treasure ledge
    _p(560, 420, 120, 18), // stair 1
    _p(700, 348, 120, 18), // stair 2
    _p(820, 276, 140, 18), // chest platform
  ],
  spikes: const [
    SpikeDef(Aabb(308, 518, 64, 14)), // in the pit
    SpikeDef(Aabb(462, 476, 72, 16)), // on the right floor
  ],
  saws: const [
    SawDef(cx: 640, cy: 462, r: 22, dx: 130, period: 3.6),
  ],
  checkpoints: const [CheckpointDef(412, 492)],
  gold: const [
    GoldDef(188, 466), GoldDef(242, 466), // tunnel
    GoldDef(318, 428), GoldDef(340, 410), GoldDef(362, 428), // gap arc
    GoldDef(478, 426), GoldDef(498, 410), GoldDef(518, 426), // spike arc
    GoldDef(705, 466), // guarded by the saw
    GoldDef(620, 390), GoldDef(760, 318), GoldDef(848, 246), // stairs
  ],
  treasures: const [TreasureDef(92, 258, 'Emerald of the First Vault')],
  secrets: const [
    SecretAlcoveDef(x: 34, y: 190, w: 118, h: 98, label: 'Emerald alcove'),
  ],
  exit: const ExitDef(Aabb(872, 224, 52, 52)),
);

final LevelDef level2 = LevelDef(
  id: 2,
  name: 'Trap Room',
  subtitle: 'Beams, blades and a watchful guard',
  hint: 'Ride the platform over the spikes. Laser beams blink before '
      'they burn — cross while dark. Wall-jump up the shaft!',
  spawnX: 62,
  spawnFeetY: 492,
  platforms: [
    ..._shell(),
    _p(0, 492, 220, 48), // left floor
    _p(220, 532, 300, 8), // spike-pit floor
    _p(520, 492, 440, 48), // right floor
    _p(578, 430, 92, 18), // treasure tunnel roof (clear of the landing)
    _p(672, 352, 36, 28), // laser emitter block
    _p(856, 150, 18, 262), // shaft left wall (entry underneath)
    _p(700, 150, 156, 18), // chest platform (meets shaft wall top)
  ],
  movers: const [
    MovingPlatformDef(x: 245, y: 428, w: 86, dx: 175, period: 4.6),
  ],
  spikes: const [SpikeDef(Aabb(230, 516, 280, 16))],
  lasers: const [
    LaserDef(x1: 690, y1: 380, x2: 690, y2: 492, period: 2.6, onDuration: 1.45),
  ],
  fallers: const [
    FallingDef(x: 752, y: 286, w: 44, h: 44, landY: 448),
  ],
  guards: const [
    GuardDef(
        startX: 800, feetY: 492, minX: 735, maxX: 838, speed: 72, startDir: -1),
  ],
  checkpoints: const [CheckpointDef(534, 492)],
  gold: const [
    GoldDef(300, 390), GoldDef(388, 390), GoldDef(472, 428), // over the pit
    GoldDef(508, 338), // crumbling shortcut
    GoldDef(598, 466), // treasure tunnel
    GoldDef(656, 466), GoldDef(724, 466), // around the laser
    GoldDef(909, 382), GoldDef(909, 292), GoldDef(909, 206), // shaft
    GoldDef(812, 120), // chest platform
  ],
  treasures: const [TreasureDef(638, 466, 'Ruby of the Trap Room')],
  crumbling: const [
    // Optional shortcut from the mover landing to the tunnel roof.
    CrumblingPlatformDef(x: 462, y: 366, w: 92),
  ],
  secrets: const [
    SecretAlcoveDef(x: 574, y: 404, w: 100, h: 88, label: 'Ruby alcove'),
  ],
  exit: const ExitDef(Aabb(722, 98, 52, 52)),
);

final LevelDef level3 = LevelDef(
  id: 3,
  name: 'Master Vault',
  subtitle: 'Everything at once. Breathe, then move.',
  hint: 'Saws, beams, guards and falling stone — combine everything '
      'you learned. The crown jewel waits at the top.',
  spawnX: 62,
  spawnFeetY: 492,
  platforms: [
    ..._shell(),
    _p(0, 492, 240, 48), // floor A
    _p(128, 408, 92, 16), // treasure approach
    _p(16, 326, 96, 16), // treasure ledge
    _p(240, 532, 190, 8), // spike-pit floor
    _p(430, 492, 362, 48), // floor B (runs under the shaft)
    _p(690, 150, 18, 270), // shaft left wall (entry underneath)
    _p(792, 150, 18, 342), // shaft right wall
    _p(520, 150, 170, 18), // top platform 1 (meets shaft wall top)
    _p(449, 16, 32, 14), // laser emitter block
    _p(300, 150, 130, 18), // top platform 2
    _p(340, 88, 52, 16), // tunnel roof over platform 2 (mouth + landing clear)
    _p(40, 150, 190, 18), // chest platform
  ],
  movers: const [
    MovingPlatformDef(x: 258, y: 425, w: 82, dx: 92, period: 4.2),
  ],
  saws: const [
    SawDef(cx: 425, cy: 295, r: 20, dy: 125, period: 3.4), // guards the landing
    SawDef(cx: 565, cy: 116, r: 20, dx: 80, period: 3.0), // top platform
  ],
  spikes: const [SpikeDef(Aabb(248, 516, 174, 16))],
  lasers: const [
    LaserDef(
        x1: 465,
        y1: 30,
        x2: 465,
        y2: 150,
        period: 2.8,
        onDuration: 1.5,
        phase: 0.7),
  ],
  fallers: const [
    FallingDef(x: 652, y: 286, w: 42, h: 44, landY: 448),
  ],
  guards: const [
    GuardDef(
        startX: 620, feetY: 492, minX: 505, maxX: 645, speed: 86, startDir: -1),
    GuardDef(
        startX: 186, feetY: 150, minX: 132, maxX: 186, speed: 56, startDir: -1),
  ],
  checkpoints: const [
    CheckpointDef(452, 492),
    CheckpointDef(362, 150),
  ],
  gold: const [
    GoldDef(186, 378), // treasure approach
    GoldDef(300, 386), GoldDef(392, 386), // over the pit
    GoldDef(480, 466), GoldDef(575, 466), // floor B
    GoldDef(538, 328), // crumbling bridge
    GoldDef(750, 362), GoldDef(750, 262), // shaft
    GoldDef(605, 76), // saw jump arc
    GoldDef(475, 100), // laser gap arc
    GoldDef(366, 122), GoldDef(410, 122), // tunnel mouth
    GoldDef(122, 122), // chest platform, guard's nose
  ],
  treasures: const [TreasureDef(60, 296, 'Crown Jewel of the Master Vault')],
  crumbling: const [
    // Optional bridge over the floor guard toward the shaft.
    CrumblingPlatformDef(x: 492, y: 356, w: 92),
  ],
  secrets: const [
    SecretAlcoveDef(x: 14, y: 238, w: 102, h: 88, label: 'Crown alcove'),
  ],
  exit: const ExitDef(Aabb(58, 98, 52, 52)),
);

final List<LevelDef> allLevels = [level1, level2, level3];

/// A themed world grouping levels. Structure is ready to scale toward
/// 200 levels: add level ids to a world (or new worlds) and the world /
/// level-select screens, progressive locking and saved progress (keyed by
/// global level id) keep working unchanged.
class WorldDef {
  const WorldDef({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.theme,
    required this.levelIds,
    required this.plannedLevels,
  });

  final int id;
  final String name;
  final String subtitle;

  /// Theme key the UI maps to colours/icons (gold, crystal, sky, midnight).
  final String theme;

  /// Playable level ids in this world (global, 1-based).
  final List<int> levelIds;

  /// Levels planned for this world on the road to 200.
  final int plannedLevels;

  bool get isPlayable => levelIds.isNotEmpty;
  List<LevelDef> get levels => [for (final id in levelIds) allLevels[id - 1]];
}

const List<WorldDef> allWorlds = [
  WorldDef(
    id: 1,
    name: 'World 1 · Golden Vaults',
    subtitle: 'Ivory halls, emerald doors, coral alarms',
    theme: 'gold',
    levelIds: [1, 2, 3],
    plannedLevels: 20,
  ),
  WorldDef(
    id: 2,
    name: 'World 2 · Crystal Caves',
    subtitle: 'Coming soon — pale blue stone and glowing gems',
    theme: 'crystal',
    levelIds: [],
    plannedLevels: 20,
  ),
  WorldDef(
    id: 3,
    name: 'World 3 · Sky Fortress',
    subtitle: 'Coming soon — apricot rooftops and watchtowers',
    theme: 'sky',
    levelIds: [],
    plannedLevels: 20,
  ),
  WorldDef(
    id: 4,
    name: 'World 4 · Midnight Museum',
    subtitle: 'Coming soon — lavender halls, lasers and art',
    theme: 'midnight',
    levelIds: [],
    plannedLevels: 20,
  ),
];

/// The world containing [levelId] (falls back to the first world).
WorldDef worldForLevel(int levelId) => allWorlds.firstWhere(
      (w) => w.levelIds.contains(levelId),
      orElse: () => allWorlds.first,
    );
