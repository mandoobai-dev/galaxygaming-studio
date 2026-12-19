/// Proof-batch screenshots: spring, pendulum, lantern guard, key/door,
/// chase and the Warden finale. Run with --update-goldens to capture.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thief_vault/engine/levels.dart';
import 'package:thief_vault/engine/world.dart';
import 'package:thief_vault/services/sound_service.dart';
import 'package:thief_vault/ui/game_screen.dart';

import 'golden_shots_test.dart' show loadRealFonts, pumpFrames;

void main() {
  setUpAll(loadRealFonts);

  Future<void> shot(
    WidgetTester tester,
    String name,
    int levelId, {
    required double px,
    required double feetY,
    double time = 2.0,
    void Function(World)? tweak,
  }) async {
    tester.view.physicalSize = const Size(915, 412);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final level = allLevels[levelId - 1];
    final world = World(level);
    world.time = time;
    world.px = px;
    world.py = feetY - World.playerH;
    world.facing = 1;
    tweak?.call(world);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: GameScreen(
        key: UniqueKey(),
        level: level,
        sound: SilentSoundService(),
        hasNextLevel: true,
        debugInitialWorld: world,
        onComplete: (_) {},
        onExit: () {},
        onNextLevel: () {},
      ),
    ));
    await pumpFrames(tester, 4);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('../shots/$name.png'));
  }

  testWidgets('shot: proof spring gallery', (tester) async {
    await shot(tester, 'proof_04_spring', 4, px: 430, feetY: 492);
  });

  testWidgets('shot: proof pendulum hall', (tester) async {
    await shot(tester, 'proof_05_pendulum', 5,
        px: 300, feetY: 492, time: 1.3);
  });

  testWidgets('shot: proof lantern watch', (tester) async {
    await shot(tester, 'proof_06_lantern', 6, px: 360, feetY: 340, time: 1.0);
  });

  testWidgets('shot: proof brass key', (tester) async {
    await shot(tester, 'proof_07_key', 7, px: 405, feetY: 348);
  });

  testWidgets('shot: proof lantern chase', (tester) async {
    await shot(tester, 'proof_11_chase', 11,
        px: 500,
        feetY: 492,
        time: 2.0,
        tweak: (w) {
          w.lanterns[0].x = 430;
          w.lanterns[0].dir = 1;
          w.lanterns[0].alert = 0.7;
        });
  });

  testWidgets('shot: proof warden finale', (tester) async {
    await shot(tester, 'proof_20_warden', 20,
        px: 300,
        feetY: 420,
        time: 2.0,
        tweak: (w) {
          w.lanterns[0].x = 560;
          w.lanterns[0].dir = -1;
        });
  });
}
