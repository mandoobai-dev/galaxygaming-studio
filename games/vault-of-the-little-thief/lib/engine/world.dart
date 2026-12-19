/// Deterministic fixed-step physics + game rules for
/// Vault of the Little Thief. Pure Dart, no Flutter imports.
///
/// The simulation advances in fixed sub-steps of [World.fixedDt] seconds,
/// so the same input sequence always produces the same result — that is
/// what lets the test-suite bot prove every level is completable.
library;

import 'dart:math' as math;

import 'level.dart';

/// One tick of player intent. [jumpPressed] / [jumpReleased] are edges
/// (true for exactly one tick); [jumpHeld] is the current button state.
class Input {
  const Input({
    this.left = false,
    this.right = false,
    this.jumpPressed = false,
    this.jumpReleased = false,
    this.jumpHeld = false,
  });

  final bool left;
  final bool right;
  final bool jumpPressed;
  final bool jumpReleased;
  final bool jumpHeld;

  static const Input none = Input();
}

enum GameEventType {
  jump,
  wallJump,
  land,
  gold,
  treasure,
  checkpoint,
  death,
  respawn,
  complete,
  fallerDrop,
  fallerLand,
  crumbleShake,
  crumbleDrop,
  shieldSaved,
  spring,
  key,
  doorOpen,
  alert,
}

class GameEvent {
  const GameEvent(this.type, {this.x = 0, this.y = 0, this.label = ''});
  final GameEventType type;
  final double x;
  final double y;
  final String label;
}

enum FallerState { idle, shaking, falling, landed, resetting }

class FallerRuntime {
  FallerRuntime(this.def) : y = def.y;
  final FallingDef def;
  double y;
  double vy = 0;
  double timer = 0;
  FallerState state = FallerState.idle;

  Aabb get box => Aabb(def.x, y, def.w, def.h);
  bool get isLethal => state == FallerState.falling && vy > 220;

  void reset() {
    y = def.y;
    vy = 0;
    timer = 0;
    state = FallerState.idle;
  }
}

enum CrumbleState { solid, shaking, gone }

class CrumbleRuntime {
  CrumbleRuntime(this.def);
  final CrumblingPlatformDef def;
  CrumbleState state = CrumbleState.solid;
  double timer = 0;
  bool get isSolid => state != CrumbleState.gone;
  Aabb get box => def.box;
  void reset() {
    state = CrumbleState.solid;
    timer = 0;
  }
}

class _Solid {
  const _Solid(this.box, {this.moverIndex, this.crumbleIndex});
  final Aabb box;
  final int? moverIndex;
  final int? crumbleIndex;
}

class GuardRuntime {
  GuardRuntime(this.def)
      : x = def.startX,
        dir = def.startDir;
  final GuardDef def;

  /// Centre-x of the guard.
  double x;
  int dir;

  static const double width = 30;
  static const double height = 46;

  Aabb get box => Aabb(x - width / 2, def.feetY - height, width, height);

  void reset() {
    x = def.startX;
    dir = def.startDir;
  }

  void update(double dt) {
    x += dir * def.speed * dt;
    if (x >= def.maxX) {
      x = def.maxX;
      dir = -1;
    } else if (x <= def.minX) {
      x = def.minX;
      dir = 1;
    }
  }
}

enum LanternState { patrol, chase, investigate, returnToPost }

/// Runtime for [LanternGuardDef]: patrol with a look-around pause at
/// each end, vision cone blocked by walls, distance-scaled alert,
/// chase, short memory of the thief's last seen place, investigate
/// that place, then a smart return. Deterministic fixed-step.
/// Fair by design: the cone and alert meter are readable, chase
/// speed stays well below the thief's run speed, and hiding behind
/// a wall or above/below his floor band always breaks sight.
class LanternRuntime {
  LanternRuntime(this.def)
      : x = def.startX,
        dir = def.startDir;
  final LanternGuardDef def;
  double x;
  int dir;
  LanternState state = LanternState.patrol;

  /// 0..1; full means spotted and chasing.
  double alert = 0;
  double _loseSight = 0;
  bool _alertEmitted = false;
  double _patrolPause = 0;
  double _investigateTimer = 0;

  /// Short memory: where the thief was last actually seen.
  double lastSeenX = 0;
  bool hasMemory = false;

  static const double width = 32;
  static const double height = 48;
  Aabb get box => Aabb(x - width / 2, def.feetY - height, width, height);
  bool get chasing => state == LanternState.chase;
  bool get investigating => state == LanternState.investigate;
  bool get patrolPaused => _patrolPause > 0;

  void reset() {
    x = def.startX;
    dir = def.startDir;
    state = LanternState.patrol;
    alert = 0;
    _loseSight = 0;
    _alertEmitted = false;
    _patrolPause = 0;
    _investigateTimer = 0;
    hasMemory = false;
  }

  /// Can he see the thief right now? Cone in facing direction, same
  /// floor band, and no solid platform crossing the sight line —
  /// hiding behind a wall genuinely works.
  bool sees(double playerX, double playerFeetY,
      [List<PlatformDef> platforms = const []]) {
    final dx = (playerX - x) * dir;
    if (!(dx > 6 && dx < def.vision && (playerFeetY - def.feetY).abs() < 60)) {
      return false;
    }
    final eyeY = def.feetY - 38;
    final targetY = playerFeetY - 20;
    for (final plat in platforms) {
      final b = plat.box;
      // Only tall solids block sight; floors/ledges the guard stands
      // on or under do not.
      if (b.h < 60) continue;
      final lo = math.min(x, playerX);
      final hi = math.max(x, playerX);
      if (b.right <= lo + 4 || b.left >= hi - 4) continue;
      // Sight-line height where it crosses the wall span.
      final t = ((b.centerX - x) / (playerX - x)).clamp(0.0, 1.0);
      final lineY = eyeY + (targetY - eyeY) * t;
      if (lineY > b.top && lineY < b.bottom) return false;
    }
    return true;
  }

  /// Alert fills faster up close, slower at cone edge: crossing the
  /// far edge briefly is forgivable, standing in his face is not.
  double _alertRate(double playerX) {
    final closeness = 1 - ((playerX - x).abs() / def.vision).clamp(0.0, 1.0);
    // Per-second fill: ~1.8 at the far cone edge, ~5.4 point blank.
    // (The old flat rate was ~2.38 everywhere.)
    return (0.75 + closeness * 1.05) / 0.42;
  }

  /// Returns true on the tick the alert first fills (for sound/particles).
  bool update(double dt, double playerX, double playerFeetY, bool playerDead,
      [List<PlatformDef> platforms = const []]) {
    var justAlerted = false;
    final seen = !playerDead && sees(playerX, playerFeetY, platforms);
    if (seen) {
      lastSeenX = playerX;
      hasMemory = true;
    }
    bool raiseAlert() {
      alert += dt * _alertRate(playerX);
      if (alert >= 1) {
        alert = 1;
        state = LanternState.chase;
        _loseSight = 0;
        if (!_alertEmitted) {
          _alertEmitted = true;
          return true;
        }
      }
      return false;
    }

    switch (state) {
      case LanternState.patrol:
        if (_patrolPause > 0) {
          // Look-around pause at patrol ends: a readable window to
          // slip behind him, and a reason to time the crossing.
          _patrolPause -= dt;
          if (_patrolPause <= 0) dir = -dir;
        } else {
          x += dir * def.speed * dt;
          if (x >= def.maxX) {
            x = def.maxX;
            _patrolPause = 0.7;
          } else if (x <= def.minX) {
            x = def.minX;
            _patrolPause = 0.7;
          }
        }
        if (seen) {
          if (raiseAlert()) justAlerted = true;
        } else {
          alert = math.max(0, alert - dt / 0.8);
          if (alert == 0) _alertEmitted = false;
        }
      case LanternState.chase:
        final targetX = seen ? playerX : (hasMemory ? lastSeenX : playerX);
        final dx = targetX - x;
        if (dx.abs() > 4) dir = dx >= 0 ? 1 : -1;
        x += dir * def.chaseSpeed * dt;
        x = x.clamp(def.minX - 90, def.maxX + 90);
        if (seen) {
          _loseSight = 0;
        } else {
          _loseSight += dt;
          if (_loseSight > 0.9 || dx.abs() < 10) {
            // Lost him: go check where he was last seen instead of
            // instantly forgetting — hiding must actually move you.
            state = LanternState.investigate;
            _investigateTimer = 2.6;
            alert = 0.6;
          }
        }
      case LanternState.investigate:
        // The search always ends: walk toward the last seen place
        // (clamped to how far he may stray), look both ways, give up.
        _investigateTimer -= dt;
        final target =
            lastSeenX.clamp(def.minX - 90, def.maxX + 90).toDouble();
        final dx = target - x;
        if (dx.abs() > 12) {
          dir = dx >= 0 ? 1 : -1;
          x += dir * def.speed * 1.45 * dt;
          x = x.clamp(def.minX - 90, def.maxX + 90);
        } else {
          dir = (_investigateTimer * 2).floor().isEven ? 1 : -1;
        }
        if (_investigateTimer <= 0) {
          state = LanternState.returnToPost;
          alert = 0.35;
          hasMemory = false;
        }
        if (seen && raiseAlert()) justAlerted = true;
      case LanternState.returnToPost:
        final home = x.clamp(def.minX, def.maxX);
        final dx = home - x;
        if (dx.abs() < 4) {
          state = LanternState.patrol;
          alert = 0;
          _alertEmitted = false;
          _patrolPause = 0.4;
        } else {
          dir = dx >= 0 ? 1 : -1;
          x += dir * def.speed * 1.3 * dt;
        }
        if (seen && raiseAlert()) justAlerted = true;
    }
    return justAlerted;
  }
}

/// Shop upgrades applied to the thief. Levels come from the saved
/// progress; zero everywhere is the original balanced thief, which is
/// what the playtester bot proves completable with zero deaths.
class PlayerUpgrades {
  const PlayerUpgrades({
    this.swiftBoots = 0,
    this.springSoles = 0,
    this.guardianCharm = 0,
    this.goldMagnet = 0,
    this.secretLens = 0,
  });

  factory PlayerUpgrades.fromOwned(Map<String, int> owned) =>
      PlayerUpgrades(
        swiftBoots: owned['swift_boots'] ?? 0,
        springSoles: owned['spring_soles'] ?? 0,
        guardianCharm: owned['guardian_charm'] ?? 0,
        goldMagnet: owned['gold_magnet'] ?? 0,
        secretLens: owned['secret_lens'] ?? 0,
      );

  final int swiftBoots;
  final int springSoles;
  final int guardianCharm;
  final int goldMagnet;
  final int secretLens;

  double get runSpeedMultiplier => 1 + swiftBoots * 0.08;
  double get jumpMultiplier => 1 + springSoles * 0.06;
  /// Zero without the shop upgrade: coins then collect only on actual
  /// touch. Owned levels attract from a clear, visible range instead
  /// of silently collecting at a distance.
  double get goldMagnetRadius =>
      goldMagnet == 0 ? 0 : 54 + (goldMagnet - 1) * 30;
}

class World {
  World(this.level, {this.upgrades = const PlayerUpgrades()}) {
    fallers = level.fallers.map(FallerRuntime.new).toList();
    guards = level.guards.map(GuardRuntime.new).toList();
    crumbling = level.crumbling.map(CrumbleRuntime.new).toList();
    lanterns = level.lanterns.map(LanternRuntime.new).toList();
    resetAll();
  }

  final LevelDef level;
  final PlayerUpgrades upgrades;

  // ---- tuning -------------------------------------------------------------
  static const double fixedDt = 1 / 120;
  static const double playerW = 26;
  static const double playerH = 36;
  static const double gravity = 2000;
  static const double gravityUp = 1960;
  static const double gravityDown = 2080;
  static const double apexHangGravity = 1500;
  static const double runSpeed = 262;
  static const double groundAccel = 3200;
  static const double airAccel = 2100;
  static const double jumpVelocity = 762;
  static const double wallJumpVelocityY = 716;
  static const double wallJumpVelocityX = 302;
  static const double maxFallSpeed = 920;
  static const double wallSlideSpeed = 138;
  static const double coyoteTime = 0.09;
  static const double jumpBufferTime = 0.12;

  // ---- state --------------------------------------------------------------
  double time = 0;
  double _accumulator = 0;

  /// Player top-left position and velocity.
  double px = 0;
  double py = 0;
  double vx = 0;
  double vy = 0;
  int facing = 1;
  bool grounded = false;

  /// -1 = wall on the left, +1 = wall on the right, 0 = none.
  int wallDir = 0;
  bool wallSliding = false;

  double _coyote = 0;
  double _jumpBuffer = 0;
  double _wallJumpLock = 0;
  bool _wasGrounded = false;
  double _fallSpeedAtLand = 0;

  int deaths = 0;
  int shieldCharges = 0;
  double _invulnerable = 0;
  bool get shieldActive => shieldCharges > 0;
  bool dead = false;
  double _deadTimer = 0;
  static const double respawnDelay = 0.9;

  bool completed = false;
  double completedAt = 0;

  final Set<int> collectedGold = {};

  /// Live coin centres. Magnet-attracted coins move from their level
  /// position toward the thief and collect only when they touch him,
  /// so the player sees why a coin was taken.
  late List<List<double>> goldPositions;
  final Set<int> collectedTreasures = {};
  final Set<int> activatedCheckpoints = {};
  double respawnX = 0;
  double respawnFeetY = 0;

  late final List<FallerRuntime> fallers;
  late final List<GuardRuntime> guards;
  late final List<CrumbleRuntime> crumbling;
  late final List<LanternRuntime> lanterns;
  bool hasKey = false;
  bool doorsOpen = false;
  final Set<int> collectedKeys = {};

  /// Landing squash / jump stretch timers read by the painter (juice).
  double landSquash = 0;
  double jumpStretch = 0;

  /// Index of the moving platform the player is standing on, if any.
  int? standingMover;
  int? standingCrumble;
  List<Aabb> _moverBoxes = const [];

  final List<GameEvent> _events = [];

  double get centerX => px + playerW / 2;
  double get centerY => py + playerH / 2;
  double get feetY => py + playerH;
  Aabb get playerBox => Aabb(px, py, playerW, playerH);
  int get goldCount => collectedGold.length;
  int get treasureCount => collectedTreasures.length;

  List<GameEvent> drainEvents() {
    final out = List<GameEvent>.of(_events);
    _events.clear();
    return out;
  }

  void _emit(GameEventType type, {double? x, double? y, String label = ''}) {
    _events
        .add(GameEvent(type, x: x ?? centerX, y: y ?? centerY, label: label));
  }

  /// Full reset: back to spawn, gold restored, clock at zero.
  void resetAll() {
    time = 0;
    _accumulator = 0;
    deaths = 0;
    shieldCharges = upgrades.guardianCharm;
    _invulnerable = 0;
    dead = false;
    _deadTimer = 0;
    completed = false;
    completedAt = 0;
    collectedGold.clear();
    goldPositions = level.gold.map((g) => [g.cx, g.cy]).toList();
    collectedTreasures.clear();
    activatedCheckpoints.clear();
    respawnX = level.spawnX;
    respawnFeetY = level.spawnFeetY;
    for (final f in fallers) {
      f.reset();
    }
    for (final g in guards) {
      g.reset();
    }
    for (final c in crumbling) {
      c.reset();
    }
    for (final l in lanterns) {
      l.reset();
    }
    hasKey = false;
    doorsOpen = level.doors.isEmpty;
    collectedKeys.clear();
    landSquash = 0;
    jumpStretch = 0;
    _moverBoxes = level.movers.map((m) => m.boxAt(0)).toList();
    _placeAtRespawn();
    _events.clear();
  }

  void _placeAtRespawn() {
    px = respawnX - playerW / 2;
    py = respawnFeetY - playerH;
    vx = 0;
    vy = 0;
    grounded = false;
    wallDir = 0;
    wallSliding = false;
    standingMover = null;
    standingCrumble = null;
    _coyote = 0;
    _jumpBuffer = 0;
    _wallJumpLock = 0;
  }

  /// UI "retry now" button: skip the remaining death pause.
  void skipDeathPause() {
    if (dead) _respawn();
  }

  void _respawn() {
    dead = false;
    _deadTimer = 0;
    // Traps reset so the retry is fair and predictable; collected gold and
    // activated checkpoints are kept.
    for (final f in fallers) {
      f.reset();
    }
    for (final g in guards) {
      g.reset();
    }
    for (final c in crumbling) {
      c.reset();
    }
    for (final l in lanterns) {
      l.reset();
    }
    _placeAtRespawn();
    _emit(GameEventType.respawn);
  }

  void _die(String cause) {
    if (dead || completed || _invulnerable > 0) return;
    // Guardian Charm: survive one fatal trap per owned level, returning
    // to the checkpoint briefly untouchable instead of dying.
    if (shieldCharges > 0 && cause != 'fall') {
      shieldCharges--;
      _invulnerable = 2.0;
      _emit(GameEventType.shieldSaved, label: cause);
      _placeAtRespawn();
      return;
    }
    dead = true;
    deaths++;
    _deadTimer = respawnDelay;
    _emit(GameEventType.death, label: cause);
  }

  /// Advance the simulation by [dt] real seconds, in fixed sub-steps.
  /// [inputForStep] is consulted once per sub-step so edge inputs
  /// (jump pressed/released) land on exactly one sub-step.
  void advance(double dt, Input Function() inputForStep) {
    if (dt <= 0) return;
    _accumulator += math.min(dt, 0.1);
    while (_accumulator >= fixedDt) {
      _accumulator -= fixedDt;
      step(inputForStep());
    }
  }

  /// One fixed simulation step.
  void step(Input input) {
    if (completed) return;

    time += fixedDt;

    // Moving platforms: remember where they were, compute where they are,
    // and carry a standing player by the delta.
    final prevMovers = _moverBoxes;
    _moverBoxes = level.movers.map((m) => m.boxAt(time)).toList();
    if (!dead && standingMover != null && grounded) {
      final i = standingMover!;
      px += _moverBoxes[i].x - prevMovers[i].x;
      py += _moverBoxes[i].y - prevMovers[i].y;
    }

    for (final g in guards) {
      g.update(fixedDt);
    }
    for (final l in lanterns) {
      if (l.update(fixedDt, centerX, feetY, dead, level.platforms)) {
        _emit(GameEventType.alert, x: l.x, y: l.def.feetY - 56);
      }
    }
    _updateFallers();
    _updateCrumbling();
    _invulnerable = math.max(0, _invulnerable - fixedDt);
    landSquash = math.max(0, landSquash - fixedDt * 5.5);
    jumpStretch = math.max(0, jumpStretch - fixedDt * 4.5);

    if (dead) {
      _deadTimer -= fixedDt;
      if (_deadTimer <= 0) _respawn();
      return;
    }

    _stepPlayer(input);
    if (grounded && standingCrumble != null) {
      final c = crumbling[standingCrumble!];
      if (c.state == CrumbleState.solid) {
        c.state = CrumbleState.shaking;
        c.timer = c.def.shakeTime;
        _emit(GameEventType.crumbleShake, x: c.box.centerX, y: c.box.top);
      }
    }
    _checkInteractions();
  }

  List<_Solid> get _solids => [
        for (final p in level.platforms) _Solid(p.box),
        for (var i = 0; i < _moverBoxes.length; i++)
          _Solid(_moverBoxes[i], moverIndex: i),
        for (var i = 0; i < crumbling.length; i++)
          if (crumbling[i].isSolid) _Solid(crumbling[i].box, crumbleIndex: i),
        if (!doorsOpen)
          for (final d in level.doors) _Solid(d.box),
      ];

  void _stepPlayer(Input input) {
    const dt = fixedDt;
    _wasGrounded = grounded;
    if (grounded) {
      _coyote = coyoteTime;
    } else {
      _coyote = math.max(0, _coyote - dt);
    }
    if (input.jumpPressed) {
      _jumpBuffer = jumpBufferTime;
    } else {
      _jumpBuffer = math.max(0, _jumpBuffer - dt);
    }
    _wallJumpLock = math.max(0, _wallJumpLock - dt);

    // Variable jump height: letting go early cuts the rise short.
    if (input.jumpReleased && vy < -230) {
      vy *= 0.48;
    }

    // --- horizontal movement ---
    final dir = (input.right ? 1 : 0) - (input.left ? 1 : 0);
    if (dir != 0 && _wallJumpLock <= 0) facing = dir;
    final accel = grounded ? groundAccel : airAccel;
    final control = _wallJumpLock > 0 ? 0.25 : 1.0;
    if (dir != 0) {
      vx = _approach(vx, dir * runSpeed * upgrades.runSpeedMultiplier,
          accel * control * dt);
    } else {
      final friction = grounded ? groundAccel : airAccel * 0.35;
      vx = _approach(vx, 0, friction * dt);
    }

    // --- jumping ---
    wallSliding = !grounded &&
        wallDir != 0 &&
        vy > 0 &&
        ((wallDir < 0 && input.left) || (wallDir > 0 && input.right));
    if (_jumpBuffer > 0) {
      if (grounded || _coyote > 0) {
        vy = -jumpVelocity * upgrades.jumpMultiplier;
        grounded = false;
        _coyote = 0;
        _jumpBuffer = 0;
        standingMover = null;
        standingCrumble = null;
        jumpStretch = 1;
        _emit(GameEventType.jump);
      } else if (wallDir != 0) {
        vy = -wallJumpVelocityY * upgrades.jumpMultiplier;
        vx = -wallDir * wallJumpVelocityX;
        facing = -wallDir;
        _wallJumpLock = 0.14;
        _jumpBuffer = 0;
        jumpStretch = 0.8;
        _emit(GameEventType.wallJump);
      }
    }

    // --- gravity: gentler rise, snappier fall, brief apex hang ---
    final g = vy < -90 ? gravityUp : (vy > 90 ? gravityDown : apexHangGravity);
    vy += g * dt;
    final cap = wallSliding ? wallSlideSpeed : maxFallSpeed;
    if (vy > cap) vy = cap;
    _fallSpeedAtLand = vy;

    // --- integrate X, resolve ---
    px += vx * dt;
    wallDir = 0;
    for (final solid in _solids) {
      final s = solid.box;
      if (!playerBox.overlaps(s)) continue;
      if (vx > 0) {
        px = s.left - playerW;
        wallDir = 1;
      } else if (vx < 0) {
        px = s.right;
        wallDir = -1;
      } else {
        // Pushed into a wall by a moving platform: eject the short way.
        final pushLeft = (px + playerW) - s.left;
        final pushRight = s.right - px;
        if (pushLeft < pushRight) {
          px = s.left - playerW;
          wallDir = 1;
        } else {
          px = s.right;
          wallDir = -1;
        }
      }
      vx = 0;
    }
    // Wall probe (for sliding) even when not actively pressing into it.
    if (wallDir == 0 && !grounded) {
      final probeL = Aabb(px - 2, py + 4, 2, playerH - 8);
      final probeR = Aabb(px + playerW, py + 4, 2, playerH - 8);
      for (final solid in _solids) {
        if (probeL.overlaps(solid.box)) wallDir = -1;
        if (probeR.overlaps(solid.box)) wallDir = 1;
      }
    }

    // --- integrate Y, resolve ---
    py += vy * dt;
    final wasAirborne = !grounded;
    grounded = false;
    standingMover = null;
    standingCrumble = null;
    final solids = _solids;
    for (var i = 0; i < solids.length; i++) {
      final s = solids[i].box;
      if (!playerBox.overlaps(s)) continue;
      if (vy >= 0 && (py + playerH) - s.top < s.bottom - py) {
        py = s.top - playerH;
        if (wasAirborne && _fallSpeedAtLand > 260) {
          _emit(GameEventType.land, y: feetY);
          landSquash = (_fallSpeedAtLand / 900).clamp(0.35, 1.0);
        }
        vy = 0;
        grounded = true;
        standingMover = solids[i].moverIndex;
        standingCrumble = solids[i].crumbleIndex;
      } else if (vy < 0) {
        py = s.bottom;
        vy = 0;
      }
    }
    // Standing still on ground: gravity each step re-collides, so
    // `grounded` stays true. If we walked off an edge it flips false.
    if (!_wasGrounded && grounded) {
      // landed this step (event already emitted above when fast)
    }
  }

  void _updateFallers() {
    for (final f in fallers) {
      switch (f.state) {
        case FallerState.idle:
          if (!dead &&
              (centerX - f.box.centerX).abs() < f.def.w / 2 + 14 &&
              centerY > f.box.bottom) {
            f.state = FallerState.shaking;
            f.timer = f.def.shakeTime;
          }
        case FallerState.shaking:
          f.timer -= fixedDt;
          if (f.timer <= 0) {
            f.state = FallerState.falling;
            f.vy = 60;
            _emit(GameEventType.fallerDrop, x: f.box.centerX, y: f.box.centerY);
          }
        case FallerState.falling:
          f.vy += gravity * 1.15 * fixedDt;
          f.y += f.vy * fixedDt;
          if (f.y >= f.def.landY) {
            f.y = f.def.landY;
            f.vy = 0;
            f.state = FallerState.landed;
            f.timer = f.def.landedTime;
            _emit(GameEventType.fallerLand, x: f.box.centerX, y: f.box.bottom);
          }
        case FallerState.landed:
          f.timer -= fixedDt;
          if (f.timer <= 0) {
            f.state = FallerState.resetting;
          }
        case FallerState.resetting:
          f.y -= 190 * fixedDt;
          if (f.y <= f.def.y) {
            f.reset();
          }
      }
    }
  }

  void _updateCrumbling() {
    for (final c in crumbling) {
      switch (c.state) {
        case CrumbleState.solid:
          break;
        case CrumbleState.shaking:
          c.timer -= fixedDt;
          if (c.timer <= 0) {
            c.state = CrumbleState.gone;
            c.timer = c.def.resetTime;
            _emit(GameEventType.crumbleDrop,
                x: c.box.centerX, y: c.box.centerY);
          }
        case CrumbleState.gone:
          c.timer -= fixedDt;
          if (c.timer <= 0) c.reset();
      }
    }
  }

  void _checkInteractions() {
    final box = playerBox;
    final hurt = box.shrink(5, 4);

    // Exit first: touching the chest wins even next to a trap.
    if (box.overlaps(level.exit.box.shrink(4, 0))) {
      completed = true;
      completedAt = time;
      _emit(GameEventType.complete,
          x: level.exit.box.centerX, y: level.exit.box.centerY);
      return;
    }

    // Fell out of the vault.
    if (py > kWorldHeight + 40) {
      _die('fall');
      return;
    }

    // Spikes.
    for (final s in level.spikes) {
      if (hurt.overlaps(s.box.shrink(4, 6))) {
        _die('spikes');
        return;
      }
    }

    // Saws (circle vs box).
    for (final saw in level.saws) {
      final c = saw.centerAt(time);
      final nearestX = _clamp(c.x, hurt.left, hurt.right);
      final nearestY = _clamp(c.y, hurt.top, hurt.bottom);
      final dx = c.x - nearestX;
      final dy = c.y - nearestY;
      final rr = saw.r - 5;
      if (dx * dx + dy * dy < rr * rr) {
        _die('saw');
        return;
      }
    }

    // Lasers (segment vs box).
    for (final laser in level.lasers) {
      if (!laser.isOn(time)) continue;
      if (_segmentHitsBox(laser.x1, laser.y1, laser.x2, laser.y2, hurt)) {
        _die('laser');
        return;
      }
    }

    // Falling blocks.
    for (final f in fallers) {
      if (f.isLethal && hurt.overlaps(f.box.shrink(3, 3))) {
        _die('crushed');
        return;
      }
    }

    // Guards.
    for (final g in guards) {
      if (hurt.overlaps(g.box.shrink(5, 3))) {
        _die('guard');
        return;
      }
    }

    // Pendulum blades (circle vs box, forgiving radius).
    for (final pen in level.pendulums) {
      final c = pen.centerAt(time);
      final nearestX = _clamp(c.x, hurt.left, hurt.right);
      final nearestY = _clamp(c.y, hurt.top, hurt.bottom);
      final dx = c.x - nearestX;
      final dy = c.y - nearestY;
      final rr = pen.r - 6;
      if (dx * dx + dy * dy < rr * rr) {
        _die('pendulum');
        return;
      }
    }

    // Lantern guards / Warden: caught is caught, no fighting back.
    for (final l in lanterns) {
      if (hurt.overlaps(l.box.shrink(6, 3))) {
        _die(l.def.isWarden ? 'warden' : 'lantern');
        return;
      }
    }

    // Spring pads: launch upward, never lethal.
    for (final pad in level.springs) {
      if (vy >= -60 &&
          centerX > pad.box.left - 4 &&
          centerX < pad.box.right + 4 &&
          feetY > pad.box.top - 6 &&
          feetY < pad.box.bottom + 16) {
        vy = -pad.power * upgrades.jumpMultiplier;
        grounded = false;
        standingMover = null;
        standingCrumble = null;
        jumpStretch = 1;
        _emit(GameEventType.spring, x: pad.box.centerX, y: pad.box.top);
      }
    }

    // Keys open doors.
    for (var i = 0; i < level.keys.length; i++) {
      if (collectedKeys.contains(i)) continue;
      final k = level.keys[i];
      if (_dist2(centerX, centerY, k.cx, k.cy) < 40 * 40) {
        collectedKeys.add(i);
        hasKey = true;
        _emit(GameEventType.key, x: k.cx, y: k.cy);
        if (!doorsOpen) {
          doorsOpen = true;
          _emit(GameEventType.doorOpen, x: k.cx, y: k.cy);
        }
      }
    }

    // Gold: collect on actual touch only. The drawn coin radius is
    // 9.5, so its centre must reach the player box expanded by that
    // radius. The old flat 30-unit centre distance (even with no
    // magnet owned) took coins up to ~7.5 units before contact.
    // An owned magnet visibly pulls coins in from its range; they
    // still collect only on touch.
    const coinRadius = 9.5;
    for (var i = 0; i < level.gold.length; i++) {
      if (collectedGold.contains(i)) continue;
      final pos = goldPositions[i];
      final magnetR = upgrades.goldMagnetRadius;
      if (magnetR > 0 &&
          _dist2(centerX, centerY, pos[0], pos[1]) < magnetR * magnetR) {
        final dx = centerX - pos[0];
        final dy = centerY - pos[1];
        final dist = math.sqrt(dx * dx + dy * dy);
        if (dist > 0.001) {
          final step = math.min(dist, 560 * fixedDt);
          pos[0] += dx / dist * step;
          pos[1] += dy / dist * step;
        }
      }
      final touching = pos[0] >= px - coinRadius &&
          pos[0] <= px + playerW + coinRadius &&
          pos[1] >= py - coinRadius &&
          pos[1] <= py + playerH + coinRadius;
      if (touching) {
        collectedGold.add(i);
        _emit(GameEventType.gold, x: pos[0], y: pos[1]);
      }
    }

    // Treasures.
    for (var i = 0; i < level.treasures.length; i++) {
      if (collectedTreasures.contains(i)) continue;
      final t = level.treasures[i];
      if (_dist2(centerX, centerY, t.cx, t.cy) < 38 * 38) {
        collectedTreasures.add(i);
        _emit(GameEventType.treasure, x: t.cx, y: t.cy, label: t.name);
      }
    }

    // Checkpoints.
    for (var i = 0; i < level.checkpoints.length; i++) {
      if (activatedCheckpoints.contains(i)) continue;
      final c = level.checkpoints[i];
      if ((centerX - c.x).abs() < 30 && (feetY - c.feetY).abs() < 60) {
        activatedCheckpoints.add(i);
        respawnX = c.x;
        respawnFeetY = c.feetY;
        _emit(GameEventType.checkpoint, x: c.x, y: c.feetY - 30);
      }
    }
  }

  /// Current box of moving platform [i] (for rendering / bot).
  Aabb moverBox(int i) => _moverBoxes[i];

  static double _approach(double v, double target, double delta) {
    if (v < target) return math.min(v + delta, target);
    return math.max(v - delta, target);
  }

  static double _clamp(double v, double lo, double hi) =>
      v < lo ? lo : (v > hi ? hi : v);

  static double _dist2(double x1, double y1, double x2, double y2) {
    final dx = x1 - x2;
    final dy = y1 - y2;
    return dx * dx + dy * dy;
  }

  static bool _segmentHitsBox(
      double x1, double y1, double x2, double y2, Aabb b) {
    if (b.containsPoint(x1, y1) || b.containsPoint(x2, y2)) return true;
    // Sample the segment finely; beams are short and steps are small.
    final len = math.sqrt(_dist2(x1, y1, x2, y2));
    final steps = math.max(2, (len / 4).ceil());
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      if (b.containsPoint(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t)) {
        return true;
      }
    }
    return false;
  }
}
