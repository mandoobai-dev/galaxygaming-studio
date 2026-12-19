// Every button in the game, tapped one by one on a short phone size
// (800x360, the shape that clipped the completion card before).
import 'package:flutter/material.dart';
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

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await pumpFrames(tester, 3);
  await tester.tap(find.text(text));
  await pumpFrames(tester, 5);
}

World completedWorld() {
  final world = World(level1);
  world.px = 820;
  world.py = 200;
  for (var i = 0; i < 600 && !world.completed; i++) {
    world.step(const Input(right: true));
  }
  return world;
}

void main() {
  testWidgets('splash -> story next/next/start -> menu, story replay',
      (tester) async {
    setPhone(tester);
    await tester.pumpWidget(ThiefVaultApp(
      store: MemoryProgressStore(),
      sound: SilentSoundService(),
      initialProgress: Progress(),
    ));
    await pumpFrames(tester, 5);
    expect(find.text('Vault of the Little Thief'), findsOneWidget);
    await tapText(tester, 'Tap to continue');
    expect(find.text('The legend of the three vaults'), findsOneWidget);
    await tapText(tester, 'Next');
    expect(find.text('One little thief'), findsOneWidget);
    await tapText(tester, 'Next');
    expect(find.text('How to play'), findsWidgets);
    await tapText(tester, 'Start the heist');
    expect(find.text('Start heist'), findsOneWidget);
    // Replay story from menu, then skip.
    await tapText(tester, 'Story');
    expect(find.text('Skip story'), findsOneWidget);
    await tapText(tester, 'Skip story');
    expect(find.text('Start heist'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('menu buttons: sound, how to play, levels, back, play',
      (tester) async {
    setPhone(tester);
    final sound = SilentSoundService();
    await tester.pumpWidget(ThiefVaultApp(
      store: MemoryProgressStore(),
      sound: sound,
      initialProgress: Progress(),
      showIntro: false,
    ));
    await pumpFrames(tester, 5);
    await tapText(tester, 'Sound: on');
    expect(find.text('Sound: off'), findsOneWidget);
    await tapText(tester, 'Sound: off');
    expect(find.text('Sound: on'), findsOneWidget);
    await tapText(tester, 'How to play');
    expect(find.text('Got it'), findsOneWidget);
    await tapText(tester, 'Got it');
    await tapText(tester, 'Choose world');
    expect(find.text('Choose your world'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to menu'));
    await pumpFrames(tester, 5);
    await tapText(tester, 'Start heist');
    expect(find.textContaining('Level 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pause overlay: resume, restart, level select', (tester) async {
    setPhone(tester);
    var exited = false;
    await tester.pumpWidget(MaterialApp(
      home: GameScreen(
        level: level1,
        sound: SilentSoundService(),
        hasNextLevel: true,
        onComplete: (_) {},
        onExit: () => exited = true,
        onNextLevel: () {},
      ),
    ));
    await pumpFrames(tester, 30);
    await tester.tap(find.byTooltip('Pause'));
    await pumpFrames(tester, 5);
    expect(find.text('Paused'), findsOneWidget);
    await tapText(tester, 'Resume');
    expect(find.text('Paused'), findsNothing);
    await tester.tap(find.byTooltip('Pause'));
    await pumpFrames(tester, 5);
    await tapText(tester, 'Restart level');
    expect(find.text('Paused'), findsNothing);
    expect(find.text('0s'), findsOneWidget); // timer reset by restart
    await tester.tap(find.byTooltip('Pause'));
    await pumpFrames(tester, 5);
    await tapText(tester, 'World levels');
    expect(exited, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HUD restart button resets while playing', (tester) async {
    setPhone(tester);
    await tester.pumpWidget(MaterialApp(
      home: GameScreen(
        level: level1,
        sound: SilentSoundService(),
        hasNextLevel: true,
        onComplete: (_) {},
        onExit: () {},
        onNextLevel: () {},
      ),
    ));
    // Run right a while, then restart from the HUD.
    final gesture = await tester
        .startGesture(tester.getCenter(find.bySemanticsLabel('Move right')));
    await pumpFrames(tester, 90);
    await gesture.up();
    await tester.tap(find.byTooltip('Restart level'));
    await pumpFrames(tester, 5);
    expect(find.text('Caught!'), findsNothing);
    expect(find.text('0/12'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('death overlay: retry and level select', (tester) async {
    setPhone(tester);
    var exited = false;
    await tester.pumpWidget(MaterialApp(
      home: GameScreen(
        level: level1,
        sound: SilentSoundService(),
        hasNextLevel: true,
        onComplete: (_) {},
        onExit: () => exited = true,
        onNextLevel: () {},
      ),
    ));
    await pumpFrames(tester, 5);
    final gesture = await tester
        .startGesture(tester.getCenter(find.bySemanticsLabel('Move right')));
    for (var i = 0; i < 40 && find.text('Caught!').evaluate().isEmpty; i++) {
      await pumpFrames(tester, 10);
    }
    await gesture.up();
    await pumpFrames(tester, 5);
    expect(find.text('Caught!'), findsOneWidget);
    await tapText(tester, 'Retry now');
    expect(find.text('Caught!'), findsNothing);
    // Die again, then leave via level select.
    final g2 = await tester
        .startGesture(tester.getCenter(find.bySemanticsLabel('Move right')));
    for (var i = 0; i < 40 && find.text('Caught!').evaluate().isEmpty; i++) {
      await pumpFrames(tester, 10);
    }
    await g2.up();
    await pumpFrames(tester, 5);
    if (find.text('Caught!').evaluate().isNotEmpty) {
      await tapText(tester, 'World levels');
      expect(exited, isTrue);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('complete overlay: next, replay, level select all work',
      (tester) async {
    setPhone(tester);
    var next = 0;
    var exited = 0;
    Widget screen() => MaterialApp(
          home: GameScreen(
            key: UniqueKey(),
            level: level1,
            sound: SilentSoundService(),
            hasNextLevel: true,
            debugInitialWorld: completedWorld(),
            onComplete: (_) {},
            onExit: () => exited++,
            onNextLevel: () => next++,
          ),
        );
    await tester.pumpWidget(screen());
    await pumpFrames(tester, 5);
    expect(find.text('Vault Cracked!'), findsOneWidget);
    await tapText(tester, 'Next level');
    expect(next, 1);

    await tester.pumpWidget(screen());
    await pumpFrames(tester, 5);
    await tapText(tester, 'Replay level');
    expect(find.text('Vault Cracked!'), findsNothing);
    expect(find.textContaining('Level 1'), findsOneWidget);

    await tester.pumpWidget(screen());
    await pumpFrames(tester, 5);
    await tapText(tester, 'World levels');
    expect(exited, 1);
    expect(tester.takeException(), isNull);
  });
}
