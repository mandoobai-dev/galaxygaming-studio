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
  testWidgets('splash -> menu directly, no story or tutorial', (tester) async {
    setPhone(tester);
    await tester.pumpWidget(ThiefVaultApp(
      store: MemoryProgressStore(),
      sound: SilentSoundService(),
      initialProgress: Progress(),
    ));
    await pumpFrames(tester, 5);
    expect(find.text('Vault of the Little Thief'), findsOneWidget);
    await tapText(tester, 'Tap to continue');
    expect(find.text('Start heist'), findsOneWidget);
    expect(find.text('Story'), findsNothing);
    expect(find.text('How to play'), findsNothing);
    expect(find.byType(Scrollable), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('menu buttons: sound, settings, worlds, back, play',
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
    await tester.tap(find.byTooltip('Sound: on'));
    await pumpFrames(tester, 5);
    expect(find.byTooltip('Sound: off'), findsOneWidget);
    expect(sound.muted, isTrue);
    await tester.tap(find.byTooltip('Sound: off'));
    await pumpFrames(tester, 5);
    expect(find.byTooltip('Sound: on'), findsOneWidget);
    await tester.tap(find.byTooltip('Settings'));
    await pumpFrames(tester, 5);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Story'), findsNothing);
    await tester.tap(find.byTooltip('Back to menu'));
    await pumpFrames(tester, 5);
    await tapText(tester, 'Choose world');
    expect(find.text('Worlds & levels'), findsOneWidget);
    expect(find.byTooltip('Training Vault'), findsOneWidget);
    expect(find.byType(Scrollable), findsNothing);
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
    await tapText(tester, 'Restart');
    expect(find.text('Paused'), findsNothing);
    expect(find.text('0s'), findsOneWidget); // timer reset by restart
    await tester.tap(find.byTooltip('Pause'));
    await pumpFrames(tester, 5);
    await tapText(tester, 'Levels');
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
    await tapText(tester, 'Try again');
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
      await tapText(tester, 'Levels');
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
            onHome: () => exited++,
            onNextLevel: () => next++,
          ),
        );
    await tester.pumpWidget(screen());
    await pumpFrames(tester, 5);
    expect(find.text('Vault cracked!'), findsOneWidget);
    await tapText(tester, 'Next level');
    expect(next, 1);

    await tester.pumpWidget(screen());
    await pumpFrames(tester, 5);
    await tapText(tester, 'Replay');
    expect(find.text('Vault cracked!'), findsNothing);
    expect(find.textContaining('Level 1'), findsOneWidget);

    await tester.pumpWidget(screen());
    await pumpFrames(tester, 5);
    expect(find.text('Replay'), findsOneWidget);
    expect(find.text('Next level'), findsOneWidget);
    expect(find.text('Main menu'), findsOneWidget);
    expect(find.byType(Scrollable), findsNothing);
    await tapText(tester, 'Main menu');
    expect(exited, 1);
    expect(tester.takeException(), isNull);
  });
}
