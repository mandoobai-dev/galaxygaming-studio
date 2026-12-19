/// A deterministic playtester bot.
///
/// It drives the pure-Dart engine with the same [Input] a human produces:
/// run toward a waypoint, jump gaps / spikes / saws / guards reactively,
/// wall-jump when sliding in a shaft, wait at safe spots for timed traps,
/// and ride moving platforms. If this bot finishes a level, a human can.
library;

// ignore_for_file: avoid_relative_lib_imports

import '../../lib/engine/level.dart';
import '../../lib/engine/level_generator.dart';
import '../../lib/engine/levels.dart';
import '../../lib/engine/world.dart';

enum BotStepKind { go, waitUntil, rideUntil }

class BotStep {
  const BotStep.go(this.x, this.feetY,
      {this.shortHop = false, this.lowArc = false, this.precise = false})
      : kind = BotStepKind.go,
        predicate = null,
        label = '';
  const BotStep.waitUntil(this.predicate, this.label)
      : kind = BotStepKind.waitUntil,
        x = 0,
        feetY = 0,
        shortHop = false,
        lowArc = false,
        precise = false;
  const BotStep.rideUntil(this.predicate, this.label)
      : kind = BotStepKind.rideUntil,
        x = 0,
        feetY = 0,
        shortHop = false,
        lowArc = false,
        precise = false;

  final BotStepKind kind;
  final double x;
  final double feetY;
  final bool Function(World w)? predicate;
  final String label;

  /// Tap jump instead of holding (low ceilings).
  final bool shortHop;

  /// Generated rooms stack rows ~120px apart, so arcs stay low
  /// (~66px apex) to clear the row above. Hand-built rooms keep the
  /// original higher arc their routes were plotted with.
  final bool lowArc;

  /// Arrive within a few px instead of the usual tolerance.
  final bool precise;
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

/// Skill tiers for difficulty measurement. The perfect bot proves
/// fairness (zero deaths); weaker bots show whether a human at that
/// level feels challenge without a wall. Delay is input latency in
/// ticks; jumpHoldScale shortens jump holds; waitScale shrinks the
/// safety margin waited for at timed traps.
enum BotSkill {
  beginner(delayTicks: 8, jumpHoldScale: 0.9, waitScale: 0.6),
  intermediate(delayTicks: 4, jumpHoldScale: 0.96, waitScale: 0.85),
  expert(delayTicks: 0, jumpHoldScale: 0.99, waitScale: 1.0),
  perfect(delayTicks: 0, jumpHoldScale: 1.0, waitScale: 1.0);

  const BotSkill({
    required this.delayTicks,
    required this.jumpHoldScale,
    required this.waitScale,
  });
  final int delayTicks;
  final double jumpHoldScale;
  final double waitScale;
}

class Bot {
  Bot(this.steps, {this.skill = BotSkill.perfect});
  final List<BotStep> steps;
  final BotSkill skill;
  final List<Input> _inputQueue = [];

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
        if (dx.abs() < (step.precise ? 6 : 15) && dy.abs() < 42) {
          _advance();
          return decide(w);
        }
        if (_pendulumBlocking(w, dx >= 0 ? 1 : -1)) {
          return _finish(w, left: false, right: false);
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
            _jumpHoldUntil = w.time + 0.34 * skill.jumpHoldScale;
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
          _jumpHoldUntil = w.time + 0.26 * skill.jumpHoldScale;
        } else if (w.grounded) {
          final targetHigher = dy < -26 && dx.abs() < (step.lowArc ? 144 : 155);
          // Proof-batch rooms (world 1) use longer hops over hazards;
          // legacy generated rooms keep the arc they were tuned with.
          final proofRoom = w.level.id <= 20;
          final bigHop = proofRoom &&
              (_sawAhead(w, dir) ||
                  _guardAhead(w, dir) ||
                  _lanternAhead(w, dir));
          final trapHop = _spikesAhead(w, dir) ||
                  _sawAhead(w, dir) ||
                  _guardAhead(w, dir) ||
                  _lanternAhead(w, dir);
          // Target roughly below: walk off the edge and drop (treasure
          // branch return) instead of gap-jumping back onto the ledge.
          final dropping = step.lowArc && dy > 42 && dx.abs() <= 76;
          if (!dropping &&
              (targetHigher ||
                  trapHop ||
                  _gapAhead(w, dir) ||
                  (dx.abs() >= 40 && _obstacleAhead(w, dir) && !_pendulumNear(w, dir)))) {
            _pressJumpThisTick = true;
            _jumpHoldUntil = w.time +
                (step.shortHop
                        ? (step.lowArc ? 0.055 : 0.09)
                        : dy <= -30
                            ? 0.34
                            : bigHop
                                ? 0.21
                                : trapHop && proofRoom
                                    ? 0.15
                                    : step.lowArc
                                        ? 0.055
                                        : 0.17) *
                    skill.jumpHoldScale;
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

  bool _lanternAhead(World w, int dir) {
    for (final l in w.lanterns) {
      if (l.chasing) continue;
      final ahead = (l.x - w.centerX) * dir;
      if (ahead > 16 && ahead < 92 && (l.def.feetY - w.feetY).abs() < 34) {
        return true;
      }
    }
    return false;
  }

  bool _pendulumNear(World w, int dir) {
    for (final pen in w.level.pendulums) {
      final c = pen.centerAt(w.time);
      final ahead = (c.x - w.centerX) * dir;
      if (ahead > 0 && ahead < 130 && c.y + pen.r > w.feetY - 70) return true;
    }
    return false;
  }

  /// Blade low in the corridor ahead and swinging toward us: wait.
  bool _pendulumBlocking(World w, int dir) {
    for (final pen in w.level.pendulums) {
      final c = pen.centerAt(w.time);
      final ahead = (c.x - w.centerX) * dir;
      final lowEnough = c.y + pen.r > w.feetY - 52 && c.y - pen.r < w.feetY;
      final farSide = (c.x - pen.pivotX) * dir > pen.length * 0.3 &&
          pen.angularVelocityAt(w.time) * dir > 0;
      final outsideSweep =
          (w.centerX - pen.pivotX).abs() > pen.length * 0.62 + 46;
      if (ahead > 40 && ahead < 175 && lowEnough && !farSide && outsideSweep) {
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
      _inputQueue.add(decide(w));
      final input = _inputQueue.length > skill.delayTicks
          ? _inputQueue.removeAt(0)
          : const Input();
      w.step(input);
      for (final e in w.drainEvents()) {
        if (e.type == GameEventType.death) {
          trace.add('DEATH ${e.label} t=${w.time.toStringAsFixed(2)} '
              'step=$_stepIndex pos=(${w.centerX.toStringAsFixed(0)},${w.feetY.toStringAsFixed(0)})');
        }
      }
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

/// Translate a generated route (semantic wait steps emitted with the
/// geometry) into bot steps with live predicates.
List<BotStep> _generatedRoute(LevelDef level, BotSkill skill) {
  final route = generateLevel(level.id).route;
  return [
    for (final step in route)
      switch (step.kind) {
        RouteStepKind.go => BotStep.go(step.x, step.feetY,
            shortHop: step.shortHop, lowArc: true, precise: step.precise),
        RouteStepKind.waitLaser => BotStep.waitUntil(
            (w) =>
                !level.lasers[step.index].isOn(w.time) &&
                level.lasers[step.index].secondsUntilOn(w.time) > 1.05 * skill.waitScale,
            'laser ${step.index} off with time to cross'),
        RouteStepKind.waitGuard => BotStep.waitUntil((w) {
            final g = w.guards[step.index];
            return step.dir > 0
                ? g.x > g.def.maxX - 20 && g.dir < 0
                : g.x < g.def.minX + 20 && g.dir > 0;
          }, 'guard ${step.index} at far end, walking toward bot'),
        RouteStepKind.waitSaw => BotStep.waitUntil((w) {
            final saw = level.saws[step.index];
            final c = saw.centerAt(w.time);
            return step.dir > 0
                ? c.x > saw.cx + saw.dx - 18
                : c.x < saw.cx + 18;
          }, 'saw ${step.index} at far end of patrol'),
        RouteStepKind.waitMoverBoard => BotStep.waitUntil((w) {
            final def = level.movers[step.index];
            final box = w.moverBox(step.index);
            // Near the boarding edge and still approaching it (or
            // turning), not already leaving: boarding jump is short.
            if (def.dy != 0) {
              return step.dir > 0
                  ? box.y > def.y - 20
                  : box.y < def.y + def.dy + 20;
            }
            final nextX = def.boxAt(w.time + 0.05).x;
            return step.dir > 0
                ? box.x < def.x + 18 && nextX <= box.x + 2
                : box.x > def.x + def.dx - 18 && nextX >= box.x - 2;
          }, 'mover ${step.index} at boarding edge'),
        RouteStepKind.waitPendulum => BotStep.waitUntil((w) {
            final pen = level.pendulums[step.index];
            final c = pen.centerAt(w.time);
            // Blade swung to the far side: dash through the doorway.
            final away = pen.angularVelocityAt(w.time) * step.dir > 0;
            return away &&
                (step.dir > 0
                    ? c.x > pen.pivotX + pen.length * 0.3 * skill.waitScale
                    : c.x < pen.pivotX - pen.length * 0.3 * skill.waitScale);
          }, 'pendulum ${step.index} swung away'),
        RouteStepKind.waitLantern => BotStep.waitUntil((w) {
            final l = w.lanterns[step.index];
            // Lantern at the near end of his patrol walking away from
            // the bot: follow behind the cone (dir>0 approach).
            return step.dir > 0
                ? l.x < l.def.minX + 46 && l.dir > 0 && !l.patrolPaused
                : l.x > l.def.maxX - 46 && l.dir < 0 && !l.patrolPaused;
          }, 'lantern ${step.index} walking away'),
        RouteStepKind.waitLanternFar => BotStep.waitUntil((w) {
            final l = w.lanterns[step.index];
            return l.x > l.def.maxX - 70 && l.dir > 0 && !l.patrolPaused;
          }, 'lantern ${step.index} far, back turned'),
        RouteStepKind.rideMover => BotStep.rideUntil((w) {
            final def = level.movers[step.index];
            final box = w.moverBox(step.index);
            if (def.dy != 0) {
              return step.dir > 0
                  ? box.y < def.y + def.dy + 20
                  : box.y > def.y - 20;
            }
            return step.dir > 0
                ? box.x > def.x + def.dx - 18
                : box.x < def.x + 18;
          }, 'mover ${step.index} at far edge'),
      },
  ];
}

/// Hand-plotted routes for levels 1-3, generated routes for 4-200:
/// the way a playtester would walk each room.
List<BotStep> routeFor(LevelDef level, {BotSkill skill = BotSkill.perfect}) {
  if (level.id >= 4) return _generatedRoute(level, skill);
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

BotResult runBotOn(LevelDef level, {BotSkill skill = BotSkill.perfect}) {
  final world = World(level);
  return Bot(routeFor(level, skill: skill), skill: skill)
      .run(world, maxSeconds: skill == BotSkill.perfect ? 90 : 150);
}

/// Convenience for tests / the CLI probe.
List<BotResult> runBotOnAllLevels() => allLevels.map(runBotOn).toList();
