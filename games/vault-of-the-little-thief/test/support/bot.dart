/// A deterministic playtester bot.
///
/// It drives the pure-Dart engine with the same [Input] a human produces:
/// run toward a waypoint, jump gaps / spikes / saws / guards reactively,
/// wall-jump when sliding in a shaft, wait at safe spots for timed traps,
/// and ride moving platforms. If this bot finishes a level, a human can.
library;

// ignore_for_file: avoid_relative_lib_imports

import '../../lib/engine/level.dart';
import '../../lib/engine/levels.dart';
import '../../lib/engine/world.dart';

enum BotStepKind { go, waitUntil, rideUntil }

class BotStep {
  const BotStep.go(this.x, this.feetY, {this.shortHop = false})
      : kind = BotStepKind.go,
        predicate = null,
        label = '';
  const BotStep.waitUntil(this.predicate, this.label)
      : kind = BotStepKind.waitUntil,
        x = 0,
        feetY = 0,
        shortHop = false;
  const BotStep.rideUntil(this.predicate, this.label)
      : kind = BotStepKind.rideUntil,
        x = 0,
        feetY = 0,
        shortHop = false;

  final BotStepKind kind;
  final double x;
  final double feetY;
  final bool Function(World w)? predicate;
  final String label;

  /// Tap jump instead of holding (low ceilings).
  final bool shortHop;
}

class BotResult {
  BotResult({
    required this.completed,
    required this.seconds,
    required this.deaths,
    required this.gold,
    required this.treasures,
    required this.failureReason,
    required this.trace,
  });
  final bool completed;
  final double seconds;
  final int deaths;
  final int gold;
  final int treasures;
  final String failureReason;
  final List<String> trace;

  @override
  String toString() => completed
      ? 'COMPLETED in ${seconds.toStringAsFixed(1)}s, deaths=$deaths, '
          'gold=$gold, treasures=$treasures'
      : 'FAILED ($failureReason) after ${seconds.toStringAsFixed(1)}s, '
          'deaths=$deaths, gold=$gold';
}

class Bot {
  Bot(this.steps);
  final List<BotStep> steps;

  int _stepIndex = 0;
  double _stepTime = 0;
  double _jumpHoldUntil = -1;
  bool _jumpWasHeld = false;
  bool _pressJumpThisTick = false;
  int _climbDir = 1;

  BotStep? get _step => _stepIndex < steps.length ? steps[_stepIndex] : null;

  /// Produce one tick of input for [w].
  Input decide(World w) {
    _pressJumpThisTick = false;
    final step = _step;
    if (step == null || w.completed || w.dead) {
      return const Input();
    }
    _stepTime += World.fixedDt;

    var left = false;
    var right = false;

    switch (step.kind) {
      case BotStepKind.waitUntil:
        if (step.predicate!(w)) _advance();
        return _finish(w, left: false, right: false);
      case BotStepKind.rideUntil:
        if (step.predicate!(w)) {
          _advance();
          return decide(w);
        }
        // Stay centred on the moving platform while riding.
        if (w.standingMover != null) {
          final m = w.moverBox(w.standingMover!);
          final dx = m.centerX - w.centerX;
          if (dx < -8) left = true;
          if (dx > 8) right = true;
        }
        return _finish(w, left: left, right: right);
      case BotStepKind.go:
        final dx = step.x - w.centerX;
        final dy = step.feetY - w.feetY; // negative = target is higher
        if (dx.abs() < 15 && dy.abs() < 42) {
          _advance();
          return decide(w);
        }
        if (dx < -7) left = true;
        if (dx > 7) right = true;
        final dir = dx >= 0 ? 1 : -1;
        // Target is below us and roughly aligned: walk to the nearest
        // platform edge and drop down.
        if (w.grounded && dy > 42 && dx.abs() <= 130) {
          final edgeDir = _nearestEdgeDir(w);
          left = edgeDir < 0;
          right = edgeDir > 0;
        }

        // In a narrow shaft with the target far above: run to a wall
        // first, then climb by alternating wall-jumps.
        final inShaft =
            dy < -60 && _wallDistance(w, -1) < 74 && _wallDistance(w, 1) < 74;
        if (inShaft && w.grounded) {
          final toLeft = _wallDistance(w, -1);
          final toRight = _wallDistance(w, 1);
          final wallSide = toLeft < toRight ? -1 : 1;
          left = wallSide < 0;
          right = wallSide > 0;
          if ((wallSide < 0 ? toLeft : toRight) < 24) {
            _climbDir = wallSide;
            _pressJumpThisTick = true;
            _jumpHoldUntil = w.time + 0.34;
          }
          return _finish(w, left: left, right: right);
        }
        if (inShaft && !w.grounded) {
          left = _climbDir < 0;
          right = _climbDir > 0;
        }
        // Wall-jump whenever sliding down a shaft wall.
        if (!w.grounded && w.wallDir != 0 && w.vy > -50 && dy < -24) {
          _climbDir = -w.wallDir;
          left = _climbDir < 0;
          right = _climbDir > 0;
          _pressJumpThisTick = true;
          _jumpHoldUntil = w.time + 0.26;
        } else if (w.grounded) {
          final targetHigher = dy < -26 && dx.abs() < 155;
          if (targetHigher ||
              _gapAhead(w, dir) ||
              _obstacleAhead(w, dir) ||
              _spikesAhead(w, dir) ||
              _sawAhead(w, dir) ||
              _guardAhead(w, dir)) {
            _pressJumpThisTick = true;
            // Same-level hops (gaps, spikes, guards) use a short tap so
            // the arc stays low; climbing jumps hold for full height.
            _jumpHoldUntil =
                w.time + (step.shortHop ? 0.09 : (dy > -30 ? 0.17 : 0.34));
          }
        }
        return _finish(w, left: left, right: right);
    }
  }

  Input _finish(World w, {required bool left, required bool right}) {
    final held = w.time < _jumpHoldUntil;
    final input = Input(
      left: left,
      right: right,
      jumpPressed: _pressJumpThisTick,
      jumpReleased: _jumpWasHeld && !held,
      jumpHeld: held,
    );
    _jumpWasHeld = held;
    return input;
  }

  void _advance() {
    _stepIndex++;
    _stepTime = 0;
  }

  double _wallDistance(World w, int dir) {
    for (var d = 14.0; d < 120; d += 6) {
      if (_solidAt(w, w.centerX + dir * d, w.feetY - 96)) return d;
    }
    return 999;
  }

  /// Direction of the nearest edge of the platform under our feet.
  int _nearestEdgeDir(World w) {
    for (final p in w.level.platforms) {
      if (p.box.containsPoint(w.centerX, w.feetY + 4)) {
        final toLeft = w.centerX - p.box.left;
        final toRight = p.box.right - w.centerX;
        return toLeft < toRight ? -1 : 1;
      }
    }
    return w.facing;
  }

  bool _solidAt(World w, double x, double y) {
    for (final p in w.level.platforms) {
      if (p.box.containsPoint(x, y)) return true;
    }
    for (var i = 0; i < w.level.movers.length; i++) {
      if (w.moverBox(i).containsPoint(x, y)) return true;
    }
    for (final c in w.crumbling) {
      if (c.isSolid && c.box.containsPoint(x, y)) return true;
    }
    return false;
  }

  /// No floor just ahead-below while the target is further on: jump the gap.
  bool _gapAhead(World w, int dir) {
    final probeX = w.centerX + dir * 22;
    return !_solidAt(w, probeX, w.feetY + 8) &&
        !_solidAt(w, probeX, w.feetY + 34);
  }

  bool _obstacleAhead(World w, int dir) =>
      _solidAt(w, w.centerX + dir * 30, w.feetY - 14) &&
      _solidAt(w, w.centerX + dir * 30, w.feetY - 34);

  bool _spikesAhead(World w, int dir) {
    for (final s in w.level.spikes) {
      final ahead =
          dir > 0 ? (s.box.left - w.centerX) : (w.centerX - s.box.right);
      if (ahead > 6 && ahead < 52 && (s.box.bottom - w.feetY).abs() < 30) {
        return true;
      }
    }
    return false;
  }

  bool _sawAhead(World w, int dir) {
    for (final saw in w.level.saws) {
      final c = saw.centerAt(w.time);
      final ahead = (c.x - w.centerX) * dir;
      if (ahead > 18 && ahead < 74 && (c.y - w.centerY).abs() < 44) {
        return true;
      }
    }
    return false;
  }

  bool _guardAhead(World w, int dir) {
    for (final g in w.guards) {
      final ahead = (g.x - w.centerX) * dir;
      if (ahead > 16 && ahead < 66 && (g.def.feetY - w.feetY).abs() < 30) {
        return true;
      }
    }
    return false;
  }

  /// Run [w] until the level completes, the route ends, or [maxSeconds]
  /// of simulation time pass. Records a coarse trace for debugging.
  BotResult run(World w, {double maxSeconds = 90}) {
    final trace = <String>[];
    var nextTrace = 0.0;
    while (!w.completed && w.time < maxSeconds) {
      final input = decide(w);
      w.step(input);
      if (w.time >= nextTrace) {
        nextTrace += 0.5;
        trace.add('t=${w.time.toStringAsFixed(1)} step=$_stepIndex '
            'pos=(${w.centerX.toStringAsFixed(0)},${w.feetY.toStringAsFixed(0)}) '
            'v=(${w.vx.toStringAsFixed(0)},${w.vy.toStringAsFixed(0)}) '
            'gnd=${w.grounded} wall=${w.wallDir} gold=${w.goldCount} '
            'deaths=${w.deaths}');
      }
      if (_stepTime > 25) {
        return BotResult(
          completed: false,
          seconds: w.time,
          deaths: w.deaths,
          gold: w.goldCount,
          treasures: w.treasureCount,
          failureReason: 'step $_stepIndex timed out '
              '(${_step?.label ?? 'go ${_step?.x},${_step?.feetY}'}) '
              'at (${w.centerX.toStringAsFixed(0)},${w.feetY.toStringAsFixed(0)})',
          trace: trace,
        );
      }
    }
    return BotResult(
      completed: w.completed,
      seconds: w.time,
      deaths: w.deaths,
      gold: w.goldCount,
      treasures: w.treasureCount,
      failureReason: w.completed ? '' : 'route ended / time out',
      trace: trace,
    );
  }
}

/// Hand-plotted routes, the way a playtester would walk each room.
List<BotStep> routeFor(LevelDef level) {
  switch (level.id) {
    case 1:
      return [
        // Treasure detour first: slab roof -> approach -> ledge.
        const BotStep.go(215, 430),
        const BotStep.go(350, 366),
        const BotStep.go(92, 288),
        // Drop back down and sneak through the tunnel.
        const BotStep.go(62, 492),
        const BotStep.go(262, 492),
        // Jump the pit, hop the spikes, climb the stairs to the chest.
        const BotStep.go(412, 492),
        const BotStep.go(545, 492),
        const BotStep.go(620, 420),
        const BotStep.go(760, 348),
        const BotStep.go(898, 276),
      ];
    case 2:
      return [
        const BotStep.go(196, 492),
        BotStep.waitUntil(
            (w) => w.moverBox(0).x < 262, 'mover at boarding edge'),
        const BotStep.go(288, 428),
        BotStep.rideUntil((w) => w.moverBox(0).x > 404, 'mover at far edge'),
        // Land, sneak through the treasure tunnel, wait out the laser.
        const BotStep.go(600, 492),
        const BotStep.go(662, 492),
        BotStep.waitUntil(
            (w) =>
                !level.lasers[0].isOn(w.time) &&
                level.lasers[0].secondsUntilOn(w.time) > 0.95,
            'laser off with time to cross'),
        const BotStep.go(712, 492),
        BotStep.waitUntil((w) => w.guards[0].x > 815 && w.guards[0].dir < 0,
            'guard turned, walking right'),
        // Dash past the falling block and the guard into the shaft.
        const BotStep.go(909, 492),
        // Wall-jump the shaft, then left onto the chest platform.
        const BotStep.go(909, 150),
        const BotStep.go(748, 150),
      ];
    case 3:
      return [
        // Treasure detour.
        const BotStep.go(174, 408),
        const BotStep.go(60, 326),
        const BotStep.go(226, 492),
        BotStep.waitUntil(
            (w) => w.moverBox(0).x < 268, 'mover at boarding edge'),
        const BotStep.go(320, 425),
        BotStep.rideUntil(
            (w) =>
                w.moverBox(0).x > 336 && level.saws[0].centerAt(w.time).y > 368,
            'mover at far edge, landing saw low'),
        const BotStep.go(468, 492),
        BotStep.waitUntil((w) => w.guards[0].x < 552 && w.guards[0].dir > 0,
            'floor guard turned, walking right'),
        // Floor B: past the guard and under the falling block, into shaft.
        const BotStep.go(750, 492),
        const BotStep.go(750, 150),
        // Top platform: wait for the saw to drift left, then run under it.
        const BotStep.go(680, 150),
        BotStep.waitUntil((w) {
          final c = level.saws[1].centerAt(w.time);
          return c.x < 592;
        }, 'top saw drifted left'),
        const BotStep.go(536, 150),
        BotStep.waitUntil(
            (w) =>
                !level.lasers[0].isOn(w.time) &&
                level.lasers[0].secondsUntilOn(w.time) > 1.05,
            'laser off with time to jump the gap'),
        // Through the tunnel, then time the chest guard.
        const BotStep.go(362, 150),
        BotStep.waitUntil((w) => w.guards[1].x > 182 && w.guards[1].dir < 0,
            'chest guard walking away'),
        const BotStep.go(84, 150, shortHop: true),
      ];
    default:
      return const [];
  }
}

BotResult runBotOn(LevelDef level) {
  final world = World(level);
  return Bot(routeFor(level)).run(world);
}

/// Convenience for tests / the CLI probe.
List<BotResult> runBotOnAllLevels() => allLevels.map(runBotOn).toList();
