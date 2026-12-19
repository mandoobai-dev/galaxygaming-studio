// Back navigation on every screen + worlds structure + landscape lock.
// Regression: the app is one route with screens switched in state, so
// system back used to exit from anywhere (and the game HUD had no
// back button at all).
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

Future<void> pumpFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void setPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 360);
  tester.view.devicePixelRatio = 1.0;
  tester.view.padding = const FakeViewPadding(left: 24, right: 24, bottom: 20);
  addTearDown(tester.view.reset);
}

Future<void> systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await pumpFrames(tester, 5);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await pumpFrames(tester, 3);
  await tester.tap(find.text(text));
  await pumpFrames(tester, 5);
}

Widget app({bool showIntro = false, Progress? progress}) => ThiefVaultApp(
      store: MemoryProgressStore(),
      sound: SilentSoundService(),
      initialProgress: progress ?? Progress(),
      showIntro: showIntro,
    );

void main() {
  test('worlds structure: world 1 holds the 3 levels, ready for 200', () {
    expect(allWorlds.first.levelIds, [1, 2, 3]);
    expect(allWorlds.first.levels.map((l) => l.id), [1, 2, 3]);
    expect(worldForLevel(2).id, 1);
    expect(allWorlds.length, greaterThanOrEqualTo(4));
    expect(
      allWorlds.fold<int>(0, (s, w) => s + w.plannedLevels),
      greaterThanOrEqualTo(80),
    );
    // Every playable level belongs to exactly one world.
    final ids = [for (final w in allWorlds) ...w.levelIds];
    expect(ids.toSet().length, ids.length);
    expect(ids.toSet(), allLevels.map((l) => l.id).toSet());
  });

  test('v1.1.0 saved progress survives the worlds update unchanged', () {
    final saved = {
      'unlockedLevels': 3,
      'muted': true,
      'best': {
        '1': {'gold': 8, 'treasures': 1, 'deaths': 0, 'seconds': 31.0},
        '2': {'gold': 10, 'treasures': 1, 'deaths': 2, 'seconds': 44.0},
      },
    };
    final progress = Progress.fromJson(saved);
    expect(progress.unlockedLevels, 3);
    expect(progress.isUnlocked(3), isTrue);
    expect(progress.best.length, 2);
    expect(progress.toJson()['unlockedLevels'], 3);
  });

  test('landscape lock: orientations and Android manifest', () {
    expect(kLandscapeOrientations, [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:screenOrientation="sensorLandscape"'));
  });

  test('no Arabic anywhere in game UI text, manifest or pubspec', () {
    // Ibrahim's explicit rule: not one Arabic word in the game.
    // American English only, everywhere.
    final arabic = RegExp(
        r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]');
    final files = <File>[
      ...Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart')),
      File('android/app/src/main/AndroidManifest.xml'),
      File('pubspec.yaml'),
      File('README.md'),
    ];
    for (final f in files) {
      expect(arabic.hasMatch(f.readAsStringSync()), isFalse,
          reason: 'Arabic text found in ${f.path}');
    }
  });

  testWidgets('system back: splash -> menu', (tester) async {
    setPhone(tester);
    await tester.pumpWidget(app(showIntro: true));
    await pumpFrames(tester, 5);
    expect(find.text('Tap to continue'), findsOneWidget);
    expect(find.text('Sneak. Wall-jump. Empty every vault.'), findsOneWidget);
    await systemBack(tester);
    expect(find.text('Start heist'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('story: in-app back steps scenes, system back leaves',
      (tester) async {
    setPhone(tester);
    await tester.pumpWidget(app());
    await pumpFrames(tester, 5);
    await tapText(tester, 'Story');
    expect(find.text('The legend of the three vaults'), findsOneWidget);
    await tapText(tester, 'Next');
    expect(find.text('One little thief'), findsOneWidget);
    await tapText(tester, 'Back');
    expect(find.text('The legend of the three vaults'), findsOneWidget);
    await systemBack(tester);
    expect(find.text('Start heist'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('worlds -> levels -> back -> back -> menu (system + buttons)',
      (tester) async {
    setPhone(tester);
    await tester.pumpWidget(app());
    await pumpFrames(tester, 5);
    await tapText(tester, 'Choose world');
    expect(find.text('Choose your world'), findsOneWidget);
    expect(find.textContaining('World 1'), findsOneWidget);
    expect(find.textContaining('Coming soon'), findsWidgets);
    await tester.tap(find.textContaining('World 1'));
    await pumpFrames(tester, 5);
    expect(find.text('Training Vault'), findsOneWidget);
    // System back: levels -> worlds.
    await systemBack(tester);
    expect(find.text('Choose your world'), findsOneWidget);
    // System back: worlds -> menu.
    await systemBack(tester);
    expect(find.text('Start heist'), findsOneWidget);
    // In-app back buttons walk the same path.
    await tapText(tester, 'Choose world');
    await tester.tap(find.textContaining('World 1'));
    await pumpFrames(tester, 5);
    await tester.tap(find.byTooltip('Back to worlds'));
    await pumpFrames(tester, 5);
    expect(find.text('Choose your world'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to menu'));
    await pumpFrames(tester, 5);
    expect(find.text('Start heist'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('locked coming-soon world does not open', (tester) async {
    setPhone(tester);
    await tester.pumpWidget(app());
    await pumpFrames(tester, 5);
    await tapText(tester, 'Choose world');
    await tester.tap(find.textContaining('World 2'));
    await pumpFrames(tester, 5);
    expect(find.text('Choose your world'), findsOneWidget);
    expect(find.textContaining('coming soon'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings: system back and in-app back to menu', (tester) async {
    setPhone(tester);
    await tester.pumpWidget(app());
    await pumpFrames(tester, 5);
    await tapText(tester, 'Settings');
    expect(find.text('Settings'), findsWidgets);
    await systemBack(tester);
    expect(find.text('Start heist'), findsOneWidget);
    await tapText(tester, 'Settings');
    await tester.tap(find.byTooltip('Back to menu'));
    await pumpFrames(tester, 5);
    expect(find.text('Start heist'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('help dialog: system back closes dialog, menu stays',
      (tester) async {
    setPhone(tester);
    await tester.pumpWidget(app());
    await pumpFrames(tester, 5);
    await tapText(tester, 'How to play');
    expect(find.text('Got it'), findsOneWidget);
    await systemBack(tester);
    await pumpFrames(tester, 10);
    expect(find.text('Got it'), findsNothing);
    expect(find.text('Start heist'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('game: system back pauses, again resumes, HUD back exits',
      (tester) async {
    setPhone(tester);
    await tester.pumpWidget(app());
    await pumpFrames(tester, 5);
    await tapText(tester, 'Start heist');
    expect(find.textContaining('Level 1'), findsOneWidget);
    await systemBack(tester);
    expect(find.text('Paused'), findsOneWidget);
    await systemBack(tester);
    expect(find.text('Paused'), findsNothing);
    // Pause overlay exit goes to the world's levels.
    await systemBack(tester);
    expect(find.text('Paused'), findsOneWidget);
    await tapText(tester, 'World levels');
    expect(find.text('Training Vault'), findsOneWidget);
    // HUD back button exits straight to levels.
    await tester.tap(find.text('Training Vault'));
    await pumpFrames(tester, 10);
    expect(find.textContaining('Level 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to levels'));
    await pumpFrames(tester, 5);
    expect(find.text('Training Vault'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('game complete overlay: system back exits to levels',
      (tester) async {
    setPhone(tester);
    var exited = false;
    final world = World(level1);
    world.px = 820;
    world.py = 200;
    for (var i = 0; i < 600 && !world.completed; i++) {
      world.step(const Input(right: true));
    }
    expect(world.completed, isTrue);
    await tester.pumpWidget(MaterialApp(
      home: GameScreen(
        level: level1,
        sound: SilentSoundService(),
        hasNextLevel: true,
        debugInitialWorld: world,
        onComplete: (_) {},
        onExit: () => exited = true,
        onNextLevel: () {},
      ),
    ));
    await pumpFrames(tester, 10);
    expect(find.text('Next level'), findsOneWidget);
    await systemBack(tester);
    expect(exited, isTrue);
    expect(tester.takeException(), isNull);
  });
}
