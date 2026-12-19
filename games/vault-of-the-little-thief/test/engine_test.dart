import 'package:flutter_test/flutter_test.dart';
import 'package:thief_vault/engine/level.dart';
import 'package:thief_vault/engine/levels.dart';
import 'package:thief_vault/engine/world.dart';
import 'package:thief_vault/services/progress_store.dart';

/// Flat test room: floor at y=492, walls + ceiling, exit far right.
LevelDef room({
  List<PlatformDef> extraPlatforms = const [],
  List<MovingPlatformDef> movers = const [],
  List<SawDef> saws = const [],
  List<SpikeDef> spikes = const [],
  List<LaserDef> lasers = const [],
  List<FallingDef> fallers = const [],
  List<GuardDef> guards = const [],
  List<GoldDef> gold = const [],
  List<TreasureDef> treasures = const [],
  List<CheckpointDef> checkpoints = const [],
  List<CrumblingPlatformDef> crumbling = const [],
  List<SecretAlcoveDef> secrets = const [],
  double spawnX = 100,
  double spawnFeetY = 492,
  Aabb exit = const Aabb(880, 440, 52, 52),
  bool floor = true,
}) {
  return LevelDef(
    id: 99,
    name: 'Test Room',
    subtitle: '',
    hint: '',
    spawnX: spawnX,
    spawnFeetY: spawnFeetY,
    platforms: [
      const PlatformDef(Aabb(0, 0, 16, 540)),
      const PlatformDef(Aabb(944, 0, 16, 540)),
      const PlatformDef(Aabb(0, 0, 960, 16)),
      if (floor) const PlatformDef(Aabb(0, 492, 960, 48)),
      ...extraPlatforms,
    ],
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
    exit: ExitDef(exit),
  );
}

void run(World w, double seconds, [Input input = Input.none]) {
  final steps = (seconds / World.fixedDt).round();
  for (var i = 0; i < steps; i++) {
    w.step(input);
  }
}

/// Jump and return the apex height above the starting feet position.
double jumpApex(World w, {required double holdSeconds}) {
  run(w, 0.2); // settle on ground
  final startFeet = w.feetY;
  var minFeet = startFeet;
  final totalSteps = (1.4 / World.fixedDt).round();
  for (var i = 0; i < totalSteps; i++) {
    final t = i * World.fixedDt;
    w.step(Input(
      jumpPressed: i == 0,
      jumpReleased: (t - holdSeconds).abs() < World.fixedDt / 2,
      jumpHeld: t < holdSeconds,
    ));
    if (w.feetY < minFeet) minFeet = w.feetY;
  }
  return startFeet - minFeet;
}

void main() {
  group('movement & collision', () {
    test('gravity pulls the player down and the floor stops the fall', () {
      final w = World(room(spawnFeetY: 300));
      run(w, 1.0);
      expect(w.grounded, isTrue);
      expect(w.feetY, closeTo(492, 0.6));
      expect(w.vy, 0);
    });

    test('running accelerates to run speed and friction stops the player', () {
      final w = World(room());
      run(w, 0.6, const Input(right: true));
      expect(w.vx, closeTo(World.runSpeed, 1));
      final xAtFullSpeed = w.centerX;
      expect(xAtFullSpeed, greaterThan(200));
      run(w, 0.6);
      expect(w.vx, closeTo(0, 1));
    });

    test('walls bound the player inside the room', () {
      final w = World(room(spawnX: 60));
      run(w, 2.0, const Input(left: true));
      expect(w.px, greaterThanOrEqualTo(16));
      expect(w.wallDir, -1);
    });

    test('head bump stops upward motion under a platform', () {
      final w = World(room(extraPlatforms: const [
        PlatformDef(Aabb(60, 400, 120, 18)),
      ]));
      run(w, 0.2);
      w.step(const Input(jumpPressed: true, jumpHeld: true));
      var minTop = w.py;
      for (var i = 0; i < 90; i++) {
        w.step(const Input(jumpHeld: true));
        if (w.py < minTop) minTop = w.py;
      }
      expect(minTop, closeTo(418, 2)); // platform bottom
    });

    test('falling out of the world is fatal and respawns at spawn', () {
      final w = World(room(floor: false, spawnFeetY: 200));
      run(w, 2.0);
      expect(w.deaths, greaterThanOrEqualTo(1));
    });
  });

  group('jumping', () {
    test('variable jump height: holding jumps much higher than tapping', () {
      final full = jumpApex(World(room()), holdSeconds: 0.5);
      final tap = jumpApex(World(room()), holdSeconds: World.fixedDt);
      expect(full, greaterThan(125));
      expect(tap, lessThan(75));
      expect(full - tap, greaterThan(55));
    });

    test('wall slide caps fall speed and wall jump pushes away', () {
      final w = World(room(extraPlatforms: const [
        PlatformDef(Aabb(300, 100, 18, 392)),
      ]));
      // Place the player airborne against the wall's left face.
      w.px = 300 - World.playerW;
      w.py = 200;
      w.vy = 500;
      // Press into the wall: sliding should cap the fall.
      for (var i = 0; i < 40; i++) {
        w.step(const Input(right: true));
      }
      expect(w.wallDir, 1);
      expect(w.vy, lessThanOrEqualTo(World.wallSlideSpeed + 20));
      // Wall jump: velocity away from the wall and upward.
      w.step(const Input(right: true, jumpPressed: true, jumpHeld: true));
      expect(w.vx, lessThan(-200));
      expect(w.vy, lessThan(-600));
      final events = w.drainEvents();
      expect(events.any((e) => e.type == GameEventType.wallJump), isTrue);
    });

    test('coyote time: jumping just after leaving a ledge still jumps', () {
      final w = World(room(extraPlatforms: const [
        PlatformDef(Aabb(0, 420, 180, 18)),
      ], spawnX: 150, spawnFeetY: 420));
      run(w, 0.2);
      expect(w.grounded, isTrue);
      // Run off the ledge, then press jump inside the coyote window.
      for (var i = 0; i < 240 && w.grounded; i++) {
        w.step(const Input(right: true));
      }
      w.step(const Input(right: true, jumpPressed: true, jumpHeld: true));
      expect(w.vy, lessThan(-500));
    });

    test('jump buffering: pressing just before landing still jumps', () {
      final w = World(room(spawnFeetY: 430));
      // Fall for a while, press jump mid-air shortly before touchdown.
      var pressed = false;
      var jumpedAfterLand = false;
      for (var i = 0; i < 240; i++) {
        final nearGround = w.feetY > 478 && !w.grounded;
        w.step(Input(
          jumpPressed: nearGround && !pressed,
          jumpHeld: pressed || nearGround,
        ));
        if (nearGround) pressed = true;
        if (pressed && w.vy < -500) jumpedAfterLand = true;
      }
      expect(jumpedAfterLand, isTrue);
    });
  });

  group('traps', () {
    test('spikes kill, checkpoint respawn keeps gold', () {
      final w = World(room(
        spikes: const [SpikeDef(Aabb(400, 476, 72, 16))],
        gold: const [GoldDef(220, 466)],
        checkpoints: const [CheckpointDef(320, 492)],
      ));
      for (var i = 0; i < 600 && w.deaths == 0; i++) {
        w.step(const Input(right: true));
      }
      expect(w.deaths, 1);
      expect(w.goldCount, 1);
      // After the death pause the player is back at the checkpoint.
      run(w, 1.2);
      expect(w.dead, isFalse);
      expect(w.centerX, closeTo(320, 2));
      expect(w.goldCount, 1);
    });

    test('saw patrol is a deterministic function of time and kills', () {
      const saw = SawDef(cx: 400, cy: 462, r: 22, dx: 130, period: 3.6);
      expect(saw.centerAt(0).x, 400);
      expect(saw.centerAt(1.8).x, closeTo(530, 0.01));
      expect(saw.centerAt(3.6).x, closeTo(400, 0.01));

      final w = World(room(saws: const [saw], spawnX: 465));
      run(w, 0.2);
      run(w, 1.4); // saw sweeps through the spawn point
      expect(w.deaths, greaterThanOrEqualTo(1));
    });

    test('laser timing: on, warning blink, off — death only while on', () {
      const laser = LaserDef(
          x1: 400, y1: 380, x2: 400, y2: 492, period: 2.6, onDuration: 1.5);
      expect(laser.isOn(0.2), isTrue);
      expect(laser.isOn(1.8), isFalse);
      expect(laser.isWarning(2.4), isTrue);
      expect(laser.secondsUntilOn(1.8), closeTo(0.8, 0.01));

      // Standing in the beam while it is on: death.
      final wOn = World(room(lasers: const [laser], spawnX: 400));
      run(wOn, 0.3);
      expect(wOn.deaths, 1);

      // Crossing while it is off: safe.
      final wOff = World(room(lasers: const [laser], spawnX: 400));
      wOff.time = 1.8;
      run(wOff, 0.5);
      expect(wOff.deaths, 0);
    });

    test('moving platform carries a standing player', () {
      final w = World(room(
        floor: false,
        spawnX: 288,
        spawnFeetY: 428,
        movers: const [
          MovingPlatformDef(x: 245, y: 428, w: 86, dx: 175, period: 4.6),
        ],
      ));
      run(w, 0.3);
      expect(w.standingMover, 0);
      final startX = w.centerX;
      run(w, 1.6);
      expect(w.centerX - startX, greaterThan(70));
      expect(w.feetY, closeTo(428, 1));
      expect(w.deaths, 0);
    });

    test('falling block: triggers, shakes, drops, lands, resets', () {
      final w = World(room(
        fallers: const [FallingDef(x: 380, y: 286, landY: 448)],
        spawnX: 402,
      ));
      run(w, 0.1);
      expect(w.fallers[0].state, FallerState.shaking);
      run(w, 0.9); // shake ends, block falls and lands
      expect(
        [FallerState.falling, FallerState.landed].contains(w.fallers[0].state),
        isTrue,
      );
      // Player stood underneath: crushed.
      expect(w.deaths, 1);
      // Respawn resets the trap (it re-triggers because spawn is under
      // it, so step away and let it cycle back to idle).
      run(w, 1.2);
      w.px = 100;
      run(w, 3.2);
      expect(w.fallers[0].state, FallerState.idle);
      expect(w.fallers[0].y, 286);
    });

    test('falling block can be escaped by running through', () {
      final w = World(room(
        fallers: const [FallingDef(x: 380, y: 286, landY: 448)],
        spawnX: 300,
      ));
      run(w, 1.6, const Input(right: true));
      expect(w.deaths, 0);
      expect(w.centerX, greaterThan(500));
    });

    test('crumbling platform shakes, drops away and resets', () {
      final w = World(room(
        spawnX: 300,
        spawnFeetY: 420,
        crumbling: const [CrumblingPlatformDef(x: 254, y: 420, w: 92)],
      ));
      run(w, 0.25);
      expect(w.standingCrumble, 0);
      expect(w.crumbling[0].state, CrumbleState.shaking);
      run(w, 0.75);
      expect(w.crumbling[0].state, CrumbleState.gone);
      expect(w.crumbling[0].isSolid, isFalse);
      // Move the thief away and let the platform reset.
      w.px = 80;
      w.py = 100;
      run(w, 2.6);
      expect(w.crumbling[0].state, CrumbleState.solid);
      final types = w.drainEvents().map((e) => e.type).toList();
      expect(types, contains(GameEventType.crumbleShake));
      expect(types, contains(GameEventType.crumbleDrop));
    });

    test('guard patrols between bounds, flips, and kills on touch', () {
      final w = World(room(
        guards: const [
          GuardDef(startX: 600, feetY: 492, minX: 500, maxX: 700, speed: 80),
        ],
      ));
      var minSeen = double.infinity;
      var maxSeen = -double.infinity;
      var sawFlipLeft = false;
      var sawFlipRight = false;
      for (var i = 0; i < 720; i++) {
        w.step(Input.none);
        final g = w.guards[0];
        if (g.x < minSeen) minSeen = g.x;
        if (g.x > maxSeen) maxSeen = g.x;
        if (g.dir < 0) sawFlipLeft = true;
        if (sawFlipLeft && g.dir > 0) sawFlipRight = true;
      }
      expect(maxSeen, closeTo(700, 1));
      expect(minSeen, closeTo(500, 1));
      expect(sawFlipLeft, isTrue);
      expect(sawFlipRight, isTrue);

      final w2 = World(room(
        guards: const [
          GuardDef(startX: 300, feetY: 492, minX: 280, maxX: 320, speed: 40),
        ],
        spawnX: 300,
      ));
      run(w2, 0.3);
      expect(w2.deaths, 1);
    });
  });

  group('pickups & exit', () {
    test('gold and treasure are collected once', () {
      final w = World(room(
        gold: const [GoldDef(160, 466), GoldDef(220, 466)],
        treasures: const [TreasureDef(300, 462, 'Test Gem')],
      ));
      run(w, 1.2, const Input(right: true));
      expect(w.goldCount, 2);
      expect(w.treasureCount, 1);
      final types = w.drainEvents().map((e) => e.type).toList();
      expect(types.where((t) => t == GameEventType.gold).length, 2);
      expect(types.where((t) => t == GameEventType.treasure).length, 1);
    });

    test('touching the chest completes the level exactly once', () {
      final w = World(room(spawnX: 830));
      run(w, 0.8, const Input(right: true));
      expect(w.completed, isTrue);
      expect(w.completedAt, greaterThan(0));
      final completes =
          w.drainEvents().where((e) => e.type == GameEventType.complete).length;
      expect(completes, 1);
      // Further steps do nothing.
      final t = w.time;
      run(w, 0.5, const Input(right: true));
      expect(w.time, t);
    });

    test('resetAll restores gold, deaths and the clock', () {
      final w = World(room(gold: const [GoldDef(160, 466)]));
      run(w, 0.8, const Input(right: true));
      expect(w.goldCount, 1);
      w.resetAll();
      expect(w.goldCount, 0);
      expect(w.deaths, 0);
      expect(w.time, 0);
      expect(w.centerX, closeTo(100, 0.1));
    });
  });

  group('determinism & fixed steps', () {
    test('same input sequence produces identical state', () {
      World simulate() {
        final w = World(level2);
        for (var i = 0; i < 1200; i++) {
          w.step(Input(
            right: i % 300 < 200,
            left: i % 300 >= 250,
            jumpPressed: i % 180 == 0,
            jumpHeld: i % 180 < 40,
            jumpReleased: i % 180 == 40,
          ));
        }
        return w;
      }

      final a = simulate();
      final b = simulate();
      expect(a.px, b.px);
      expect(a.py, b.py);
      expect(a.deaths, b.deaths);
      expect(a.goldCount, b.goldCount);
    });

    test('advance() runs fixed sub-steps regardless of frame slicing', () {
      final a = World(level1);
      final b = World(level1);
      for (var i = 0; i < 60; i++) {
        a.advance(1 / 60, () => const Input(right: true));
      }
      for (var i = 0; i < 30; i++) {
        b.advance(1 / 30, () => const Input(right: true));
      }
      expect(a.time, closeTo(b.time, World.fixedDt));
      expect(a.centerX, closeTo(b.centerX, 1.5));
    });

    test('the 200 shipped levels have the required content', () {
      expect(allLevels.length, 200);
      // The three hand-designed levels still open world 1.
      expect(allLevels.take(3).map((l) => l.name),
          ['Training Vault', 'Trap Room', 'Master Vault']);
      // Every trap type appears somewhere in the game.
      expect(allLevels.any((l) => l.saws.isNotEmpty), isTrue);
      expect(allLevels.any((l) => l.spikes.isNotEmpty), isTrue);
      expect(allLevels.any((l) => l.movers.isNotEmpty), isTrue);
      expect(allLevels.any((l) => l.lasers.isNotEmpty), isTrue);
      expect(allLevels.any((l) => l.fallers.isNotEmpty), isTrue);
      expect(allLevels.any((l) => l.guards.isNotEmpty), isTrue);
      // New traps arrive gradually: none in level 1, crumbling from
      // level 2 onward; every level hides a secret alcove treasure.
      expect(level1.crumbling, isEmpty);
      expect(level2.crumbling, isNotEmpty);
      expect(level3.crumbling, isNotEmpty);
      for (final level in allLevels) {
        expect(level.secrets, isNotEmpty, reason: level.name);
      }
      for (final level in allLevels) {
        // Keystone levels (every 10th) hide a second treasure.
        expect(level.treasures.length, level.id % 10 == 0 ? 2 : 1,
            reason: level.name);
        expect(level.totalGold, greaterThanOrEqualTo(10), reason: level.name);
        expect(level.checkpoints, isNotEmpty, reason: level.name);
      }
    });
  });

  group('progress', () {
    test('completing a level unlocks the next and keeps the best result', () {
      final p = Progress();
      expect(p.isUnlocked(1), isTrue);
      expect(p.isUnlocked(2), isFalse);
      p.recordCompletion(1,
          const LevelResult(gold: 8, treasures: 1, deaths: 2, seconds: 40), 3);
      expect(p.isUnlocked(2), isTrue);
      expect(p.isUnlocked(3), isFalse);
      // A worse replay does not overwrite the best.
      p.recordCompletion(1,
          const LevelResult(gold: 5, treasures: 0, deaths: 0, seconds: 30), 3);
      expect(p.best[1]!.gold, 8);
      // A better replay does.
      p.recordCompletion(1,
          const LevelResult(gold: 11, treasures: 1, deaths: 1, seconds: 35), 3);
      expect(p.best[1]!.gold, 11);
      expect(p.totalGold, 11);
    });

    test('progress survives a JSON round-trip', () async {
      final store = MemoryProgressStore();
      final p = Progress(unlockedLevels: 3, muted: true);
      p.recordCompletion(
          2,
          const LevelResult(gold: 10, treasures: 1, deaths: 0, seconds: 16.1),
          3);
      await store.save(p);
      final loaded = await store.load();
      final roundTripped = Progress.fromJson(loaded.toJson());
      expect(roundTripped.unlockedLevels, 3);
      expect(roundTripped.muted, isTrue);
      expect(roundTripped.best[2]!.gold, 10);
      expect(roundTripped.best[2]!.seconds, closeTo(16.1, 0.001));
    });
  });
}
