/// Explicit level validator + difficulty profile for the 200-level game.
///
/// Pure Dart (engine layer). The generator builds a candidate level and
/// this validator independently rejects anything impossible or unfair:
/// out-of-room geometry, mandatory gaps/ledges beyond a safe jump,
/// unsafe spawn/exit, geometrically unreachable treasure/gold/checkpoints,
/// traps that close the path (no safe window / no landing room), and
/// entity counts outside the difficulty profile for that level id.
///
/// Jump envelope (measured from world.dart tuning): apex ~145 px,
/// full-speed travel ~200 px. Mandatory moves are kept well inside it:
/// gap <= 90 px, ledge rise <= 82 px.
library;

import 'dart:math' as math;

import 'level.dart';

/// Hard safety limits shared by every level, hand-built or generated.
abstract final class LevelLimits {
  static const double maxMandatoryGap = 90;
  static const double maxMandatoryRise = 82;
  static const double maxSpikeStrip = 88;
  static const double minLaserOffWindow = 1.1;
  static const double maxSawPatrolSpeed = 155;
  static const double maxMoverSpeed = 195;
  static const double minFallerShake = 0.38;
  static const double minCrumbleShake = 0.45;
}

/// Difficulty ranges for one level id. The generator aims inside these
/// ranges; the validator enforces them.
class DifficultyProfile {
  const DifficultyProfile({
    required this.levelId,
    required this.world,
    required this.indexInWorld,
    required this.t,
    required this.keystone,
    required this.rowsMin,
    required this.rowsMax,
    required this.gapMin,
    required this.gapMax,
    required this.trapTarget,
    required this.trapMin,
    required this.trapMax,
    required this.goldTarget,
    required this.goldMin,
    required this.goldMax,
    required this.treasures,
    required this.checkpointsMin,
    required this.checkpointsMax,
    required this.guardSpeedMax,
    required this.sawPeriodMin,
    required this.unlockCrumbling,
    required this.unlockMover,
    required this.unlockLaser,
    required this.unlockFaller,
    required this.unlockGuard,
  });

  final int levelId;

  /// 1..10.
  final int world;

  /// 1..20 inside the world.
  final int indexInWorld;

  /// Overall progress 0..1 across the 200 levels.
  final double t;

  /// Every 10th level: richer and harder on purpose.
  final bool keystone;

  final int rowsMin;
  final int rowsMax;
  final double gapMin;
  final double gapMax;

  /// Total trap entities (spikes+saws+lasers+fallers+guards+movers+
  /// crumbling platforms).
  final int trapTarget;
  final int trapMin;
  final int trapMax;

  final int goldTarget;
  final int goldMin;
  final int goldMax;

  /// Exact hidden-treasure count (2 on keystone levels, else 1).
  final int treasures;
  final int checkpointsMin;
  final int checkpointsMax;

  final double guardSpeedMax;
  final double sawPeriodMin;

  /// Gradual trap introduction across the generated levels. Spikes and
  /// saws are available from level 4 (taught in hand-built level 1);
  /// the rest unlock one by one through world 1.
  final bool unlockCrumbling;
  final bool unlockMover;
  final bool unlockLaser;
  final bool unlockFaller;
  final bool unlockGuard;
}

/// The difficulty curve for [levelId] (1..200).
///
/// Hand-built levels 1-3 get a lenient profile (they are the tutorial);
/// generated levels 4-200 ramp traps, gaps, guard speed and gold, with
/// a clear step up on every keystone level (10, 20, ..., 200).
DifficultyProfile difficultyForLevel(int levelId) {
  final world = (levelId - 1) ~/ 20 + 1;
  final indexInWorld = (levelId - 1) % 20 + 1;
  final t = (levelId - 1) / 199;
  final keystone = levelId % 10 == 0;
  if (levelId <= 3) {
    return DifficultyProfile(
      levelId: levelId,
      world: world,
      indexInWorld: indexInWorld,
      t: t,
      keystone: false,
      rowsMin: 1,
      rowsMax: 3,
      gapMin: 40,
      gapMax: LevelLimits.maxMandatoryGap,
      trapTarget: 4,
      trapMin: 0,
      trapMax: 12,
      goldTarget: 12,
      goldMin: 10,
      goldMax: 24,
      treasures: 1,
      checkpointsMin: 1,
      checkpointsMax: 2,
      guardSpeedMax: 110,
      sawPeriodMin: 2.6,
      unlockCrumbling: true,
      unlockMover: true,
      unlockLaser: true,
      unlockFaller: true,
      unlockGuard: true,
    );
  }
  final rowsMin = world >= 8 ? 3 : 2;
  final rowsMax = world >= 5 ? 4 : 3;
  final trapTarget = math.min(7, 2 + (t * 5).round() + (keystone ? 1 : 0));
  final goldTarget = 10 + (t * 6).round() + (keystone ? 6 : 0);
  return DifficultyProfile(
    levelId: levelId,
    world: world,
    indexInWorld: indexInWorld,
    t: t,
    keystone: keystone,
    rowsMin: rowsMin,
    rowsMax: rowsMax,
    gapMin: 54 + 14 * t,
    gapMax: 72 + 14 * t, // <= 86, inside the 90 safe limit
    trapTarget: trapTarget,
    trapMin: math.max(1, trapTarget - 2),
    trapMax: trapTarget + 2,
    goldTarget: goldTarget,
    goldMin: goldTarget - 2,
    goldMax: goldTarget + 3,
    treasures: keystone ? 2 : 1,
    checkpointsMin: keystone ? 2 : 1,
    checkpointsMax: 2,
    guardSpeedMax: 62 + 38 * t, // 62..100 px/s
    sawPeriodMin: 3.7 - 0.9 * t, // patrols get brisker, never frantic
    unlockCrumbling: levelId >= 6,
    unlockMover: levelId >= 8,
    unlockLaser: levelId >= 12,
    unlockFaller: levelId >= 16,
    unlockGuard: levelId >= 20,
  );
}

/// A standable surface used by the reachability graph.
class _Surface {
  const _Surface(this.left, this.right, this.top, this.label);
  final double left;
  final double right;
  final double top;
  final String label;
  double get width => right - left;
}

List<_Surface> _surfacesOf(LevelDef level) {
  final out = <_Surface>[];
  for (final p in level.platforms) {
    final b = p.box;
    // Standable tops only: skip walls, ceiling and small emitter blocks.
    if (b.w >= 44 && b.h <= 64 && b.top >= 24) {
      out.add(_Surface(b.left, b.right, b.top, 'platform $b'));
    }
  }
  for (final m in level.movers) {
    final left = math.min(m.x, m.x + m.dx);
    final right = math.max(m.x + m.w, m.x + m.dx + m.w);
    final top = math.min(m.y, m.y + m.dy);
    out.add(_Surface(left, right, top, 'mover'));
  }
  for (final c in level.crumbling) {
    out.add(_Surface(c.x, c.x + c.w, c.y, 'crumbling'));
  }
  return out;
}

/// Vertical wall pairs that form a wall-jump shaft, as
/// (innerLeft, innerRight, overlapTop, overlapBottom).
List<({double left, double right, double top, double bottom})> _shaftsOf(
    LevelDef level) {
  final walls = <Aabb>[
    for (final p in level.platforms)
      if (p.box.h >= 120 && p.box.w <= 44) p.box,
  ];
  final out = <({double left, double right, double top, double bottom})>[];
  for (var i = 0; i < walls.length; i++) {
    for (var j = 0; j < walls.length; j++) {
      if (i == j) continue;
      final a = walls[i];
      final b = walls[j];
      final innerLeft = a.right;
      final innerRight = b.left;
      final gap = innerRight - innerLeft;
      if (gap < 52 || gap > 160) continue;
      final top = math.max(a.top, b.top);
      final bottom = math.min(a.bottom, b.bottom);
      if (bottom - top >= 140) {
        out.add((left: innerLeft, right: innerRight, top: top, bottom: bottom));
      }
    }
  }
  return out;
}

bool _canJump(_Surface a, _Surface b, {bool lenient = false}) {
  final gap = math.max(0.0, math.max(b.left - a.right, a.left - b.right));
  final rise = a.top - b.top; // positive: b is higher
  if (rise > LevelLimits.maxMandatoryRise) return false;
  // Optional detours (treasure/gold) may use the full jump envelope;
  // the mandatory path stays inside the safe gap limit.
  final maxGap = lenient ? 175.0 : LevelLimits.maxMandatoryGap;
  if (rise > 0) {
    // Jumping up onto a platform that hangs over the takeoff spot needs
    // an exposed side to jump from, not a ceiling bonk.
    final overlap = math.min(a.right, b.right) - math.max(a.left, b.left);
    if (overlap > 0) {
      final exposed = math.max(b.left - a.left, a.right - b.right);
      if (exposed < 30) return false;
    }
    return gap <= maxGap;
  }
  // Flat or dropping: falling buys horizontal distance.
  final drop = -rise;
  return gap <= maxGap + math.min(130.0, drop * 0.45);
}

/// Reachable surfaces from spawn, via jump edges and wall-jump shafts.
Set<_Surface> _reachableSurfaces(LevelDef level, List<_Surface> surfaces,
    {bool lenient = false}) {
  final shafts = _shaftsOf(level);
  final reached = <_Surface>{};
  final queue = <_Surface>[];
  for (final s in surfaces) {
    if ((s.top - level.spawnFeetY).abs() <= 4 &&
        level.spawnX >= s.left - 4 &&
        level.spawnX <= s.right + 4) {
      if (reached.add(s)) queue.add(s);
    }
  }
  while (queue.isNotEmpty) {
    final a = queue.removeLast();
    for (final b in surfaces) {
      if (reached.contains(b)) continue;
      var ok = _canJump(a, b, lenient: lenient);
      if (!ok) {
        // Spring pad on surface a launches ~290px up and ~240px across.
        for (final pad in level.springs) {
          final onA = (pad.box.bottom - a.top).abs() <= 6 &&
              pad.box.centerX >= a.left - 4 &&
              pad.box.centerX <= a.right + 4;
          final rise = a.top - b.top;
          final across = (b.left - pad.box.centerX).abs() < 340 ||
              (b.right - pad.box.centerX).abs() < 340;
          if (onA && rise > 40 && rise <= 300 && across) {
            ok = true;
            break;
          }
        }
      }
      if (!ok) {
        // Wall-jump shaft: enter low, leave high (or the reverse).
        for (final sh in shafts) {
          final aTouches = a.right >= sh.left - 56 && a.left <= sh.right + 56;
          final bTouches = b.right >= sh.left - 56 && b.left <= sh.right + 56;
          if (!aTouches || !bTouches) continue;
          final aLow = a.top >= sh.bottom - 96;
          final bHigh = b.top <= sh.top + 24;
          final aHigh = a.top <= sh.top + 24;
          final bLow = b.top >= sh.bottom - 96;
          if ((aLow && bHigh) || (aHigh && bLow)) {
            ok = true;
            break;
          }
        }
      }
      if (ok && reached.add(b)) queue.add(b);
    }
  }
  return reached;
}

bool _insideRoom(double x, double y) =>
    x >= 0 && x <= kWorldWidth && y >= 0 && y <= kWorldHeight;

bool _boxInsideRoom(Aabb b) =>
    b.left >= 0 &&
    b.right <= kWorldWidth &&
    b.top >= 0 &&
    b.bottom <= kWorldHeight;

/// Game text is American English only: no Arabic script, no control
/// characters. (Typographic punctuation like an em dash is fine.)
bool _isEnglishText(String s) =>
    s.isNotEmpty &&
    s.runes.every((c) =>
        c >= 32 &&
        !(c >= 0x0600 && c <= 0x06FF) &&
        !(c >= 0x0750 && c <= 0x077F));

/// Validate [level] against the safety rules and its difficulty profile.
/// Returns human-readable violations; an empty list means the level is
/// geometrically fair. (The playtester bot is the final proof.)
List<String> validateLevel(LevelDef level, {DifficultyProfile? profile}) {
  final p = profile ?? difficultyForLevel(level.id);
  final v = <String>[];
  void fail(String msg) => v.add('level ${level.id}: $msg');

  // ---- text: American English only, printable ASCII -------------------
  for (final (label, text) in [
    ('name', level.name),
    ('subtitle', level.subtitle),
    ('hint', level.hint),
    for (final t in level.treasures) ('treasure name', t.name),
    for (final s in level.secrets) ('secret label', s.label),
  ]) {
    if (!_isEnglishText(text)) {
      fail('$label is not English text: "$text"');
    }
  }

  // ---- room bounds ------------------------------------------------------
  for (final plat in level.platforms) {
    if (!_boxInsideRoom(plat.box)) fail('platform outside room: ${plat.box}');
  }
  for (final m in level.movers) {
    final box0 = m.boxAt(0);
    final box1 = Aabb(m.x + m.dx, m.y + m.dy, m.w, m.h);
    if (!_boxInsideRoom(box0) || !_boxInsideRoom(box1)) {
      fail('mover travels outside room');
    }
    if (m.period < 3.4) fail('mover period ${m.period} too fast');
    final speed = math.pi * math.sqrt(m.dx * m.dx + m.dy * m.dy) / m.period;
    if (speed > LevelLimits.maxMoverSpeed) {
      fail('mover speed ${speed.toStringAsFixed(0)} too fast');
    }
  }
  for (final c in level.crumbling) {
    if (!_boxInsideRoom(c.box)) fail('crumbling platform outside room');
    if (c.w < 72) fail('crumbling platform too narrow: ${c.w}');
    if (c.shakeTime < LevelLimits.minCrumbleShake) {
      fail('crumbling shake ${c.shakeTime} too short to cross');
    }
  }
  for (final s in level.secrets) {
    if (!_boxInsideRoom(s.box)) fail('secret alcove outside room: ${s.box}');
  }
  if (!_boxInsideRoom(level.exit.box)) fail('exit outside room');
  if (!_insideRoom(level.spawnX, level.spawnFeetY)) {
    fail('spawn outside room');
  }
  for (final g in level.gold) {
    if (!_insideRoom(g.cx, g.cy)) fail('gold outside room');
  }
  for (final t in level.treasures) {
    if (!_insideRoom(t.cx, t.cy)) fail('treasure outside room');
  }

  // ---- reachability graph ------------------------------------------------
  final surfaces = _surfacesOf(level);
  final reached = _reachableSurfaces(level, surfaces);
  if (reached.isEmpty) fail('spawn is not standing on any surface');

  final reachedLenient = _reachableSurfaces(level, surfaces, lenient: true);
  bool nearReached(double cx, double cy,
      {double above = 130,
      double below = 16,
      double side = 80,
      bool lenient = false}) {
    for (final s in lenient ? reachedLenient : reached) {
      if (cx >= s.left - side &&
          cx <= s.right + side &&
          cy >= s.top - above &&
          cy <= s.top + below) {
        return true;
      }
    }
    // Inside a spring launch arc counts as reachable space.
    for (final pad in level.springs) {
      if (cx >= pad.box.left - 60 &&
          cx <= pad.box.right + 340 &&
          cy >= pad.box.top - 310 &&
          cy <= pad.box.bottom + 10) {
        return true;
      }
    }
    // Inside a wall-jump shaft counts as reachable space.
    for (final sh in _shaftsOf(level)) {
      if (cx >= sh.left - 20 &&
          cx <= sh.right + 20 &&
          cy >= sh.top - 40 &&
          cy <= sh.bottom + 60) {
        return true;
      }
    }
    return false;
  }

  // Exit must stand on / beside a reachable surface.
  if (!nearReached(level.exit.box.centerX, level.exit.box.bottom,
      above: 8, below: 64, side: 70)) {
    fail('exit is not reachable from spawn');
  }
  // Every treasure geometrically reachable. Optional detours may use
  // the full jump envelope (travel ~200px), unlike the mandatory path.
  for (final t in level.treasures) {
    if (!nearReached(t.cx, t.cy, above: 150, side: 170, lenient: true)) {
      fail('treasure "${t.name}" is not reachable');
    }
  }
  // Every gold coin reachable (jump arc above a reachable surface).
  for (final g in level.gold) {
    if (!nearReached(g.cx, g.cy,
        above: 150, below: 20, side: 90, lenient: true)) {
      fail('gold at (${g.cx}, ${g.cy}) is not reachable');
    }
  }
  // Checkpoints on reachable surfaces.
  for (final c in level.checkpoints) {
    final ok = reached.any(
        (s) => (s.top - c.feetY).abs() <= 4 && c.x >= s.left && c.x <= s.right);
    if (!ok) fail('checkpoint at ${c.x} is not on a reachable surface');
  }
  // Movers and crumbling platforms are path elements: they must be
  // reachable, and each mover extreme must dock near a real surface.
  for (final s in surfaces) {
    if ((s.label == 'mover' || s.label == 'crumbling') &&
        !reached.contains(s)) {
      fail('${s.label} surface is not reachable');
    }
  }
  for (final m in level.movers) {
    for (final end in [0.0, 1.0]) {
      final dock = _Surface(
          m.x + m.dx * end, m.x + m.dx * end + m.w, m.y + m.dy * end, 'dock');
      final ok = surfaces.any((s) =>
          s.label.startsWith('platform') &&
          (_canJump(s, dock) || _canJump(dock, s)));
      if (!ok) fail('mover does not dock near a platform at end $end');
    }
  }

  // ---- spawn / exit / checkpoint safety ---------------------------------
  final safePoints = <(String, double, double)>[
    ('spawn', level.spawnX, level.spawnFeetY),
    ('exit', level.exit.box.centerX, level.exit.box.bottom),
    for (final c in level.checkpoints) ('checkpoint', c.x, c.feetY),
  ];
  void checkSafe(String what, double trapX, double trapFeetY, double radius) {
    for (final (label, x, feetY) in safePoints) {
      if ((feetY - trapFeetY).abs() < 70 && (x - trapX).abs() < radius) {
        fail('$what threatens the $label');
      }
    }
  }

  // Spawn and exit must not be embedded in a solid.
  for (final plat in level.platforms) {
    final b = plat.box;
    final spawnBox = Aabb(level.spawnX - 13, level.spawnFeetY - 36, 26, 36);
    if (spawnBox.overlaps(b)) fail('spawn embedded in platform $b');
    if (level.exit.box.shrink(6, 6).overlaps(b)) {
      fail('exit embedded in platform $b');
    }
  }

  // ---- traps never close the path ----------------------------------------
  for (final s in level.spikes) {
    if (!_boxInsideRoom(s.box)) fail('spikes outside room');
    // Spikes sit on a surface with landing room (or hug a pit edge).
    // A wide strip is only fair inside a pit below the main path
    // (host surface near the room floor), where the route passes over
    // it on a platform / mover instead of jumping the strip itself.
    final host = surfaces.where((sf) =>
        (sf.top - s.box.bottom).abs() <= 6 &&
        s.box.centerX >= sf.left - 4 &&
        s.box.centerX <= sf.right + 4);
    if (host.isEmpty) {
      fail('spikes at ${s.box} do not sit on a surface');
    } else if (s.box.w > LevelLimits.maxSpikeStrip && host.first.top < 516) {
      fail('spike strip ${s.box.w} too wide to jump');
    } else if (s.box.w <= LevelLimits.maxSpikeStrip) {
      final sf = host.first;
      final leftClear = s.box.left - sf.left;
      final rightClear = sf.right - s.box.right;
      final hugsEdge = leftClear <= 22 || rightClear <= 22;
      if (!hugsEdge && (leftClear < 36 || rightClear < 36)) {
        fail('spike strip leaves no landing room on its surface');
      }
    }
    checkSafe('spikes', s.box.centerX, s.box.bottom, 64);
  }
  for (final saw in level.saws) {
    if (saw.r < 14 || saw.r > 26) fail('saw radius ${saw.r} out of range');
    if (saw.period < p.sawPeriodMin - 0.35) {
      fail('saw period ${saw.period} below profile minimum');
    }
    final dist = math.sqrt(saw.dx * saw.dx + saw.dy * saw.dy);
    final speed = math.pi * dist / saw.period;
    if (speed > LevelLimits.maxSawPatrolSpeed) {
      fail('saw patrol speed ${speed.toStringAsFixed(0)} too fast');
    }
    final minX = math.min(saw.cx, saw.cx + saw.dx) - saw.r;
    final maxX = math.max(saw.cx, saw.cx + saw.dx) + saw.r;
    final minY = math.min(saw.cy, saw.cy + saw.dy) - saw.r;
    final maxY = math.max(saw.cy, saw.cy + saw.dy) + saw.r;
    if (minX < 0 || maxX > kWorldWidth || minY < 0 || maxY > kWorldHeight) {
      fail('saw patrol leaves the room');
    }
    checkSafe('saw', saw.cx + saw.dx / 2, saw.cy + 30, dist / 2 + saw.r + 40);
  }
  for (final laser in level.lasers) {
    if (!_insideRoom(laser.x1, laser.y1) || !_insideRoom(laser.x2, laser.y2)) {
      fail('laser endpoint outside room');
    }
    final off = laser.period - laser.onDuration;
    if (off < LevelLimits.minLaserOffWindow) {
      fail('laser off window ${off.toStringAsFixed(2)}s too short to cross');
    }
    if (laser.onDuration < 0.7) fail('laser on duration too short to read');
    checkSafe('laser', laser.x1, math.max(laser.y1, laser.y2), 46);
  }
  for (final f in level.fallers) {
    if (f.shakeTime < LevelLimits.minFallerShake) {
      fail('falling block shake ${f.shakeTime} too short to escape');
    }
    if (f.y < 16 || f.x < 0 || f.x + f.w > kWorldWidth) {
      fail('falling block outside room');
    }
    final landFeet = f.landY + f.h;
    final host = surfaces.any((sf) =>
        (sf.top - landFeet).abs() <= 6 &&
        f.x + f.w / 2 >= sf.left &&
        f.x + f.w / 2 <= sf.right);
    if (!host) fail('falling block does not land on a surface');
    if (f.landY - (f.y + f.h) < 56) {
      fail('falling block hangs too low to walk under');
    }
    checkSafe('falling block', f.x + f.w / 2, landFeet, 66);
  }
  for (final g in level.guards) {
    if (g.speed > p.guardSpeedMax + 6) {
      fail('guard speed ${g.speed} above profile maximum');
    }
    if (g.maxX - g.minX < 48) fail('guard patrol too short to time');
    final host = surfaces.any((sf) =>
        (sf.top - g.feetY).abs() <= 4 &&
        g.minX >= sf.left + 8 &&
        g.maxX <= sf.right - 8);
    if (!host) fail('guard patrol is not contained on one surface');
    for (final (label, x, feetY) in safePoints) {
      if ((feetY - g.feetY).abs() < 70 && x > g.minX - 44 && x < g.maxX + 44) {
        fail('guard patrol threatens the $label');
      }
    }
  }

  // ---- counts vs difficulty profile ---------------------------------------
  final trapTotal = level.spikes.length +
      level.saws.length +
      level.lasers.length +
      level.fallers.length +
      level.guards.length +
      level.movers.length +
      level.crumbling.length +
      level.pendulums.length +
      level.lanterns.length;
  final proofPattern = level.pattern.isNotEmpty && level.id <= 20;
  if (!proofPattern && (trapTotal < p.trapMin || trapTotal > p.trapMax)) {
    fail('trap count $trapTotal outside [${p.trapMin}, ${p.trapMax}]');
  }
  if (level.guards.length > 3) fail('too many guards');
  if (level.lasers.length > 3) fail('too many lasers');
  if (level.fallers.length > 3) fail('too many falling blocks');
  if (level.movers.length > 2) fail('too many moving platforms');
  if (level.saws.length > 4) fail('too many saws');
  if (level.spikes.length > 5) fail('too many spike strips');
  if (!proofPattern && level.crumbling.length > 3) {
    fail('too many crumbling platforms');
  }
  if (level.id >= 4) {
    if (!p.unlockCrumbling && level.crumbling.isNotEmpty) {
      fail('crumbling platform before its unlock level');
    }
    if (!p.unlockMover && level.movers.isNotEmpty) {
      fail('moving platform before its unlock level');
    }
    if (!p.unlockLaser && level.lasers.isNotEmpty) {
      fail('laser before its unlock level');
    }
    if (!p.unlockFaller && level.fallers.isNotEmpty) {
      fail('falling block before its unlock level');
    }
    if (!p.unlockGuard && level.guards.isNotEmpty) {
      fail('guard before its unlock level');
    }
  }
  if (!proofPattern &&
      (level.totalGold < p.goldMin || level.totalGold > p.goldMax)) {
    fail('gold count ${level.totalGold} outside [${p.goldMin}, ${p.goldMax}]');
  }
  if (level.totalTreasures != p.treasures) {
    fail('treasure count ${level.totalTreasures} != ${p.treasures}');
  }
  if (!proofPattern &&
      (level.checkpoints.length < p.checkpointsMin ||
          level.checkpoints.length > p.checkpointsMax)) {
    fail('checkpoint count ${level.checkpoints.length} outside '
        '[${p.checkpointsMin}, ${p.checkpointsMax}]');
  }
  if (level.secrets.isEmpty) fail('no secret alcove');

  return v;
}
