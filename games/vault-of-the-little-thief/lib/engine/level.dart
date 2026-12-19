/// Pure-Dart level definitions for Vault of the Little Thief.
///
/// No Flutter imports anywhere in `lib/engine/` — the whole simulation is
/// deterministic and unit-testable headlessly.
///
/// Coordinates: logical pixels, origin top-left, y grows downward.
/// Every level is a single vault room of [kWorldWidth] x [kWorldHeight].
library;

import 'dart:math' as math;

const double kWorldWidth = 960;
const double kWorldHeight = 540;

/// Smooth ping-pong in [0, 1]: 0 -> 1 -> 0 over [period] seconds.
/// Used for moving platforms and patrolling saws so motion is a pure
/// function of world time (deterministic, reset-proof).
double pingPong(double time, double period, double phase) {
  final u = ((time + phase) % period) / period;
  return 0.5 - 0.5 * math.cos(u * 2 * math.pi);
}

/// Axis-aligned bounding box.
class Aabb {
  const Aabb(this.x, this.y, this.w, this.h);
  final double x;
  final double y;
  final double w;
  final double h;

  double get left => x;
  double get right => x + w;
  double get top => y;
  double get bottom => y + h;
  double get centerX => x + w / 2;
  double get centerY => y + h / 2;

  bool overlaps(Aabb o) =>
      left < o.right && right > o.left && top < o.bottom && bottom > o.top;

  Aabb shrink(double dx, double dy) =>
      Aabb(x + dx, y + dy, w - 2 * dx, h - 2 * dy);

  Aabb translate(double dx, double dy) => Aabb(x + dx, y + dy, w, h);

  bool containsPoint(double px, double py) =>
      px >= left && px <= right && py >= top && py <= bottom;

  @override
  String toString() => 'Aabb($x,$y,$w,$h)';
}

/// A static solid platform / wall / floor slab.
class PlatformDef {
  const PlatformDef(this.box);
  final Aabb box;
}

/// A platform that travels between (x, y) and (x + dx, y + dy) and
/// carries the player standing on it.
class MovingPlatformDef {
  const MovingPlatformDef({
    required this.x,
    required this.y,
    required this.w,
    this.h = 16,
    this.dx = 0,
    this.dy = 0,
    required this.period,
    this.phase = 0,
  });
  final double x;
  final double y;
  final double w;
  final double h;
  final double dx;
  final double dy;
  final double period;
  final double phase;

  Aabb boxAt(double time) {
    final t = pingPong(time, period, phase);
    return Aabb(x + dx * t, y + dy * t, w, h);
  }
}

/// A spinning saw blade patrolling between its centre and centre+(dx, dy).
class SawDef {
  const SawDef({
    required this.cx,
    required this.cy,
    this.r = 22,
    this.dx = 0,
    this.dy = 0,
    this.period = 3.2,
    this.phase = 0,
  });
  final double cx;
  final double cy;
  final double r;
  final double dx;
  final double dy;
  final double period;
  final double phase;

  ({double x, double y}) centerAt(double time) {
    final t = pingPong(time, period, phase);
    return (x: cx + dx * t, y: cy + dy * t);
  }
}

/// A bed of spikes. Lethal on touch (with a forgiving shrunken hitbox).
class SpikeDef {
  const SpikeDef(this.box);
  final Aabb box;
}

/// A timed laser beam between two points. On for [onDuration] of every
/// [period] seconds; blinks as a warning shortly before switching on.
class LaserDef {
  const LaserDef({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    this.period = 2.6,
    this.onDuration = 1.5,
    this.phase = 0,
  });
  final double x1;
  final double y1;
  final double x2;
  final double y2;
  final double period;
  final double onDuration;
  final double phase;

  double cycleTime(double time) => (time + phase) % period;
  bool isOn(double time) => cycleTime(time) < onDuration;

  /// True during the 0.4 s before the beam switches on (warning blink).
  bool isWarning(double time) {
    final c = cycleTime(time);
    return c >= period - 0.4;
  }

  /// Seconds until the beam switches on (0 while on).
  double secondsUntilOn(double time) {
    final c = cycleTime(time);
    return c < onDuration ? 0 : period - c;
  }

  /// Seconds of safe (off) time remaining (0 while on).
  double secondsUntilOffEnds(double time) => secondsUntilOn(time);
}

/// A heavy block hanging from the ceiling. When the thief walks under it,
/// it shakes, then drops. Lethal only while falling fast. Resets itself.
class FallingDef {
  const FallingDef({
    required this.x,
    required this.y,
    this.w = 44,
    this.h = 44,
    required this.landY,
    this.shakeTime = 0.45,
    this.landedTime = 1.6,
  });

  /// Top-left of the hanging block.
  final double x;
  final double y;
  final double w;
  final double h;

  /// Y of the block's top when it has landed (floorTop - h).
  final double landY;
  final double shakeTime;
  final double landedTime;
}

/// A patrolling guard. Touching him is fatal; jump over or time it.
class GuardDef {
  const GuardDef({
    required this.startX,
    required this.feetY,
    required this.minX,
    required this.maxX,
    this.speed = 70,
    this.startDir = 1,
  });
  final double startX;
  final double feetY;
  final double minX;
  final double maxX;
  final double speed;
  final int startDir;
}

/// A platform that shakes while stood on, drops away, then resets.
/// Introduced in level 2 as an optional shortcut and combined with
/// other traps in level 3, so new hazards arrive gradually.
class CrumblingPlatformDef {
  const CrumblingPlatformDef({
    required this.x,
    required this.y,
    required this.w,
    this.h = 16,
    this.shakeTime = 0.55,
    this.resetTime = 2.2,
  });
  final double x;
  final double y;
  final double w;
  final double h;
  final double shakeTime;
  final double resetTime;
  Aabb get box => Aabb(x, y, w, h);
}

/// A quiet museum alcove hiding a treasure or bonus gold. The arch and
/// keyhole are visual language only; the reward stays reachable.
class SecretAlcoveDef {
  const SecretAlcoveDef({
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.label,
  });
  final double x;
  final double y;
  final double w;
  final double h;
  final String label;
  Aabb get box => Aabb(x, y, w, h);
}

/// A spring pad: stepping on it launches the thief upward. New in the
/// variety proof batch (world 1 rebuild). Safe by design: it never
/// kills, it only relocates — the danger is where you land.
class SpringPadDef {
  const SpringPadDef({required this.x, required this.y, this.w = 46, this.power = 1080});
  /// Top-left of the pad; [y] is the surface it sits on minus pad height.
  final double x;
  final double y;
  final double w;
  final double power;
  Aabb get box => Aabb(x, y, w, 14);
}

/// A pendulum blade swinging from a ceiling pivot. Lethal circle with a
/// painted warning arc; the swing is a pure function of world time and
/// always leaves a safe window at each end of the arc.
class PendulumDef {
  const PendulumDef({
    required this.pivotX,
    required this.pivotY,
    required this.length,
    this.r = 24,
    this.swing = 0.85,
    this.period = 2.8,
    this.phase = 0,
  });
  final double pivotX;
  final double pivotY;
  final double length;
  final double r;

  /// Max swing angle in radians from vertical.
  final double swing;
  final double period;
  final double phase;

  double angleAt(double time) =>
      swing * math.sin(2 * math.pi * (time + phase) / period);

  ({double x, double y}) centerAt(double time) {
    final a = angleAt(time);
    return (x: pivotX + length * math.sin(a), y: pivotY + length * math.cos(a));
  }

  /// Angular velocity sign: >0 swinging toward +x.
  double angularVelocityAt(double time) =>
      swing * (2 * math.pi / period) * math.cos(2 * math.pi * (time + phase) / period);
}

/// A lantern guard: patrols like a guard, but carries a vision cone.
/// If the thief stays in the cone it fills an alert meter, then the
/// guard chases. Break line of sight and he gives up and returns.
/// The world-end Warden is a lantern guard with [isWarden] set: wider
/// cone, faster chase, and he guards the key — steal it, never fight.
class LanternGuardDef {
  const LanternGuardDef({
    required this.startX,
    required this.feetY,
    required this.minX,
    required this.maxX,
    this.speed = 58,
    this.chaseSpeed = 148,
    this.vision = 190,
    this.startDir = 1,
    this.isWarden = false,
  });
  final double startX;
  final double feetY;
  final double minX;
  final double maxX;
  final double speed;
  final double chaseSpeed;
  final double vision;
  final int startDir;
  final bool isWarden;
}

/// A brass key. Collecting it opens every [DoorDef] in the level.
class KeyDef {
  const KeyDef(this.cx, this.cy);
  final double cx;
  final double cy;
}

/// A locked vault door: solid until the key is collected, then it
/// slides open and stays open.
class DoorDef {
  const DoorDef(this.box);
  final Aabb box;
}

class GoldDef {
  const GoldDef(this.cx, this.cy);
  final double cx;
  final double cy;
}

/// A hidden treasure (gem / relic). Worth more than gold, usually tucked
/// somewhere awkward.
class TreasureDef {
  const TreasureDef(this.cx, this.cy, this.name);
  final double cx;
  final double cy;
  final String name;
}

class CheckpointDef {
  const CheckpointDef(this.x, this.feetY);
  final double x;
  final double feetY;
}

/// The treasure chest / exit door. Touching it completes the level.
class ExitDef {
  const ExitDef(this.box);
  final Aabb box;
}

class LevelDef {
  const LevelDef({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.hint,
    required this.spawnX,
    required this.spawnFeetY,
    required this.platforms,
    required this.exit,
    this.movers = const [],
    this.saws = const [],
    this.spikes = const [],
    this.lasers = const [],
    this.fallers = const [],
    this.guards = const [],
    this.gold = const [],
    this.treasures = const [],
    this.checkpoints = const [],
    this.crumbling = const [],
    this.secrets = const [],
    this.springs = const [],
    this.pendulums = const [],
    this.lanterns = const [],
    this.keys = const [],
    this.doors = const [],
    this.pattern = '',
  });

  final int id;
  final String name;
  final String subtitle;
  final String hint;

  /// Player spawn: centre-x and feet-y.
  final double spawnX;
  final double spawnFeetY;

  final List<PlatformDef> platforms;
  final List<MovingPlatformDef> movers;
  final List<SawDef> saws;
  final List<SpikeDef> spikes;
  final List<LaserDef> lasers;
  final List<FallingDef> fallers;
  final List<GuardDef> guards;
  final List<GoldDef> gold;
  final List<TreasureDef> treasures;
  final List<CheckpointDef> checkpoints;
  final List<CrumblingPlatformDef> crumbling;
  final List<SecretAlcoveDef> secrets;
  final List<SpringPadDef> springs;
  final List<PendulumDef> pendulums;
  final List<LanternGuardDef> lanterns;
  final List<KeyDef> keys;
  final List<DoorDef> doors;

  /// Level-pattern tag ('spring-teach', 'key-return', 'warden-finale'...)
  /// used by the variety metrics; empty for legacy generated rooms.
  final String pattern;
  final ExitDef exit;

  int get totalGold => gold.length;
  int get totalTreasures => treasures.length;
}
