/// Golden screenshot capture into ../shots/.
///
/// Run with --update-goldens to (re)generate the PNGs; a plain run
/// verifies the screens still render identically. Real Roboto +
/// MaterialIcons fonts are loaded (synchronously, per sandbox rules)
/// so text and icons render properly instead of test-font boxes.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thief_vault/engine/levels.dart';
import 'package:thief_vault/engine/world.dart';
import 'package:thief_vault/main.dart';
import 'package:thief_vault/services/progress_store.dart';
import 'package:thief_vault/services/sound_service.dart';
import 'package:thief_vault/ui/game_screen.dart';
import 'package:thief_vault/ui/intro_screens.dart';
import 'package:thief_vault/ui/menu_screens.dart';

Future<void> loadRealFonts() async {
  const dir = '/home/hatch/flutter/bin/cache/artifacts/material_fonts';
  try {
    final roboto = FontLoader('Roboto');
    for (final f in [
      'Roboto-Regular.ttf',
      'Roboto-Bold.ttf',
      'Roboto-Black.ttf'
    ]) {
      final bytes = File('$dir/$f').readAsBytesSync();
      roboto.addFont(
          Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
    }
    await roboto.load();
    final icons = FontLoader('MaterialIcons');
    final iconBytes = File('$dir/MaterialIcons-Regular.otf').readAsBytesSync();
    icons.addFont(
        Future.value(ByteData.view(Uint8List.fromList(iconBytes).buffer)));
    await icons.load();
    final serif = FontLoader('serif');
    for (final f in [
      '/usr/share/fonts/truetype/noto/NotoSerif-Regular.ttf',
      '/usr/share/fonts/truetype/noto/NotoSerif-Bold.ttf',
    ]) {
      final bytes = File(f).readAsBytesSync();
      serif.addFont(
          Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
    }
    await serif.load();
  } catch (_) {
    // Fonts unavailable: screenshots fall back to the test font.
  }
}

Future<void> pumpFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  setUpAll(loadRealFonts);

  Future<void> setSurface(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('shot: main menu', (tester) async {
    await setSurface(tester);
    final progress = Progress(unlockedLevels: 2);
    progress.recordCompletion(
        1, const LevelResult(gold: 8, treasures: 1, deaths: 0, seconds: 31), 3);
    await tester.pumpWidget(ThiefVaultApp(
      store: MemoryProgressStore(),
      sound: SilentSoundService(),
      initialProgress: progress,
      showIntro: false,
    ));
    await pumpFrames(tester, 30);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('../shots/menu.png'));
  });

  testWidgets('shot: level select', (tester) async {
    await setSurface(tester);
    final progress = Progress(unlockedLevels: 2);
    progress.recordCompletion(
        1, const LevelResult(gold: 8, treasures: 1, deaths: 0, seconds: 31), 3);
    await tester.pumpWidget(ThiefVaultApp(
      store: MemoryProgressStore(),
      sound: SilentSoundService(),
      initialProgress: progress,
      showIntro: false,
    ));
    await pumpFrames(tester, 10);
    await tester.tap(find.text('Choose world'));
    await pumpFrames(tester, 30);
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../shots/world_select.png'));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../shots/level_select.png'));
  });

  testWidgets('shot: gameplay level 1', (tester) async {
    await setSurface(tester);
    // Mid-action: thief on the stairs, some gold already collected.
    final world = World(level1);
    world.time = 3.7;
    world.px = 712;
    world.py = 348 - World.playerH;
    world.facing = 1;
    world.collectedGold.addAll([0, 1, 2, 3, 4, 5, 6]);
    world.activatedCheckpoints.add(0);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: GameScreen(
        key: UniqueKey(),
        level: level1,
        sound: SilentSoundService(),
        hasNextLevel: true,
        debugInitialWorld: world,
        onComplete: (_) {},
        onExit: () {},
        onNextLevel: () {},
      ),
    ));
    await pumpFrames(tester, 6);
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../shots/game_level1.png'));
  });

  testWidgets('shot: gameplay level 3', (tester) async {
    await setSurface(tester);
    // Top route of the Master Vault: saw, laser gap and chest guard.
    final world = World(level3);
    world.time = 5.3;
    world.px = 724;
    world.py = 270;
    world.vy = 120;
    world.facing = 1;
    world.collectedGold.addAll([0, 1, 2, 3, 4, 5, 6]);
    world.collectedTreasures.add(0);
    world.activatedCheckpoints.add(0);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: GameScreen(
        level: level3,
        sound: SilentSoundService(),
        hasNextLevel: false,
        debugInitialWorld: world,
        onComplete: (_) {},
        onExit: () {},
        onNextLevel: () {},
      ),
    ));
    await pumpFrames(tester, 6);
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../shots/game_level3.png'));
  });

  testWidgets('shot: victory', (tester) async {
    await setSurface(tester);
    final world = World(level3);
    world.px = 120;
    world.py = 150 - World.playerH;
    world.collectedGold.addAll([0, 1, 2, 3, 4, 5, 6, 7, 8]);
    world.collectedTreasures.add(0);
    for (var i = 0; i < 240 && !world.completed; i++) {
      world.step(const Input(left: true));
    }
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: GameScreen(
        level: level3,
        sound: SilentSoundService(),
        hasNextLevel: false,
        debugInitialWorld: world,
        onComplete: (_) {},
        onExit: () {},
        onNextLevel: () {},
      ),
    ));
    await pumpFrames(tester, 4);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('../shots/victory.png'));
  });

  testWidgets('shot: splash', (tester) async {
    await setSurface(tester);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: SplashScreen(onDone: () {}),
    ));
    await pumpFrames(tester, 40);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('../shots/splash.png'));
  });

  testWidgets('shot: gameplay short phone 800x360', (tester) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding =
        const FakeViewPadding(left: 24, right: 24, bottom: 20);
    addTearDown(tester.view.reset);
    final world = World(level1);
    world.time = 3.7;
    world.px = 712;
    world.py = 348 - World.playerH;
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: GameScreen(
        key: UniqueKey(),
        level: level1,
        sound: SilentSoundService(),
        hasNextLevel: true,
        debugInitialWorld: world,
        onComplete: (_) {},
        onExit: () {},
        onNextLevel: () {},
      ),
    ));
    await pumpFrames(tester, 6);
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../shots/game_phone_800x360.png'));
  });

  testWidgets('shot: gameplay portrait 412x915', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 20);
    addTearDown(tester.view.reset);
    final world = World(level1);
    world.time = 3.7;
    world.px = 712;
    world.py = 348 - World.playerH;
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: GameScreen(
        key: UniqueKey(),
        level: level1,
        sound: SilentSoundService(),
        hasNextLevel: true,
        debugInitialWorld: world,
        onComplete: (_) {},
        onExit: () {},
        onNextLevel: () {},
      ),
    ));
    await pumpFrames(tester, 6);
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../shots/game_portrait.png'));
  });

  testWidgets('shot: menu + settings on a landscape phone', (tester) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding =
        const FakeViewPadding(left: 24, right: 24, bottom: 20);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ThiefVaultApp(
      store: MemoryProgressStore(),
      sound: SilentSoundService(),
      initialProgress: Progress(unlockedLevels: 2),
      showIntro: false,
    ));
    await pumpFrames(tester, 30);
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../shots/menu_phone_landscape.png'));
    await tester.tap(find.byTooltip('Settings'));
    await pumpFrames(tester, 30);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('../shots/settings.png'));
  });

  testWidgets('shot: pause and complete on a short phone', (tester) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding =
        const FakeViewPadding(left: 24, right: 24, bottom: 20);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: GameScreen(
        level: level1,
        sound: SilentSoundService(),
        hasNextLevel: true,
        initiallyPaused: true,
        onComplete: (_) {},
        onExit: () {},
        onNextLevel: () {},
      ),
    ));
    await pumpFrames(tester, 6);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('../shots/pause.png'));

    final world = World(level1);
    world.px = 820;
    world.py = 200;
    world.collectedGold.addAll([0, 1, 2, 3, 4, 5, 6, 7]);
    world.collectedTreasures.add(0);
    for (var i = 0; i < 600 && !world.completed; i++) {
      world.step(const Input(right: true));
    }
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: GameScreen(
        key: UniqueKey(),
        level: level1,
        sound: SilentSoundService(),
        hasNextLevel: true,
        debugInitialWorld: world,
        onComplete: (_) {},
        onExit: () {},
        onNextLevel: () {},
      ),
    ));
    await pumpFrames(tester, 6);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('../shots/complete.png'));
  });

  testWidgets('shot: shop on a landscape phone', (tester) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding =
        const FakeViewPadding(left: 24, right: 24, bottom: 20);
    addTearDown(tester.view.reset);
    final progress = Progress(coins: 740, unlockedLevels: 4);
    progress.upgrades['swift_boots'] = 1;
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ShopScreen(
        progress: progress,
        sound: SilentSoundService(),
        onBuyUpgrade: progress.buyUpgrade,
        onBack: () {},
      ),
    ));
    await pumpFrames(tester, 10);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('../shots/shop.png'));
  });

  testWidgets('shot: full-screen gameplay wide phone 915x412',
      (tester) async {
    tester.view.physicalSize = const Size(915, 412);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding =
        const FakeViewPadding(left: 24, right: 24, bottom: 20);
    addTearDown(tester.view.reset);
    final world = World(level1,
        upgrades: const PlayerUpgrades(guardianCharm: 1));
    world.time = 3.7;
    world.px = 712;
    world.py = 348 - World.playerH;
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: GameScreen(
        key: UniqueKey(),
        level: level1,
        sound: SilentSoundService(),
        hasNextLevel: true,
        debugInitialWorld: world,
        onComplete: (_) {},
        onExit: () {},
        onNextLevel: () {},
      ),
    ));
    await pumpFrames(tester, 6);
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../shots/game_fullscreen_915x412.png'));
  });
}
