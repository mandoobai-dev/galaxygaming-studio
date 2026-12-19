import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thief_vault/engine/level.dart';
import 'package:thief_vault/engine/levels.dart';
import 'package:thief_vault/engine/world.dart';
import 'package:thief_vault/main.dart';
import 'package:thief_vault/services/progress_store.dart';
import 'package:thief_vault/services/sound_service.dart';

LevelDef roomWithGold(List<GoldDef> gold) => LevelDef(
      id: 99,
      name: 'Test Room',
      subtitle: '',
      hint: '',
      spawnX: 100,
      spawnFeetY: 492,
      platforms: const [
        PlatformDef(Aabb(0, 0, 16, 540)),
        PlatformDef(Aabb(944, 0, 16, 540)),
        PlatformDef(Aabb(0, 0, 960, 16)),
        PlatformDef(Aabb(0, 492, 960, 48)),
      ],
      gold: gold,
      exit: const ExitDef(Aabb(880, 440, 52, 52)),
    );

void run(World w, double seconds) {
  for (var i = 0; i < (seconds / World.fixedDt).round(); i++) {
    w.step(Input.none);
  }
}

void main() {
  group('coin collection distance', () {
    test('no magnet: coin 28 units from centre is not taken early', () {
      // Player centre x=100, box right edge 113, coin radius 9.5:
      // contact needs coin centre <= 122.5. At 128 there is a visible
      // gap, yet the old flat 30-unit radius collected it.
      final w = World(roomWithGold(const [GoldDef(128, 474)]));
      run(w, 0.5);
      expect(w.goldCount, 0);
      expect(w.goldPositions[0][0], 128);
    });

    test('no magnet: coin touching the thief is collected', () {
      final w = World(roomWithGold(const [GoldDef(122, 474)]));
      run(w, 0.2);
      expect(w.goldCount, 1);
    });

    test('owned magnet visibly pulls a coin in, then collects on touch',
        () {
      final w = World(
        roomWithGold(const [GoldDef(150, 474)]),
        upgrades: const PlayerUpgrades(goldMagnet: 1),
      );
      run(w, 0.03);
      expect(w.goldPositions[0][0], lessThan(150),
          reason: 'coin should move toward the thief');
      expect(w.goldCount, 0, reason: 'not collected before touch');
      run(w, 0.5);
      expect(w.goldCount, 1);
    });

    test('magnet radius is zero until bought', () {
      expect(const PlayerUpgrades().goldMagnetRadius, 0);
      expect(const PlayerUpgrades(goldMagnet: 1).goldMagnetRadius, 54);
      expect(const PlayerUpgrades(goldMagnet: 2).goldMagnetRadius, 84);
    });
  });

  testWidgets('music stops in background and resumes on return',
      (tester) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sound = SilentSoundService();
    await tester.pumpWidget(ThiefVaultApp(
      store: MemoryProgressStore(),
      sound: sound,
      initialProgress: Progress(),
      showIntro: false,
    ));
    await tester.pump();
    expect(sound.musicPlaying, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(sound.musicPlaying, isFalse);
    expect(sound.backgroundPaused, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(sound.musicPlaying, isTrue);
    expect(sound.backgroundPaused, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(sound.musicPlaying, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(sound.musicPlaying, isTrue);
  });

  group('wider saws and smarter guards (proof batch)', () {
    test('proof saw ranges are wider than the old 40-60', () {
      final ranges = <int, double>{};
      for (var id = 4; id <= 20; id++) {
        for (final saw in allLevels[id - 1].saws) {
          ranges[id] = saw.dx.abs();
        }
      }
      expect(ranges.values, isNotEmpty);
      expect(ranges.values.every((dx) => dx >= 85), isTrue,
          reason: 'saw ranges by level: $ranges');
    });

    test('lantern cannot see through a tall wall', () {
      final guard = LanternRuntime(const LanternGuardDef(
          startX: 300, feetY: 492, minX: 240, maxX: 400, startDir: 1));
      const wall = PlatformDef(Aabb(380, 300, 18, 192));
      expect(guard.sees(450, 492), isTrue);
      expect(guard.sees(450, 492, const [wall]), isFalse);
    });

    test('lantern remembers last seen place and investigates it', () {
      final guard = LanternRuntime(const LanternGuardDef(
          startX: 300, feetY: 492, minX: 240, maxX: 520, startDir: 1));
      // Stand in the cone until spotted.
      for (var i = 0; i < 240 && !guard.chasing; i++) {
        guard.update(World.fixedDt, 430, 492, false);
      }
      expect(guard.chasing, isTrue);
      expect(guard.hasMemory, isTrue);
      expect(guard.lastSeenX, 430);
      // Vanish far above his floor band: he should investigate the
      // last seen place rather than instantly forgetting.
      var sawInvestigate = false;
      for (var i = 0; i < 600; i++) {
        guard.update(World.fixedDt, 430, 200, false);
        if (guard.investigating) sawInvestigate = true;
      }
      expect(sawInvestigate, isTrue);
    });
  });
}
