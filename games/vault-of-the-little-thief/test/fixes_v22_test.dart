import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thief_vault/engine/level.dart';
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
}
