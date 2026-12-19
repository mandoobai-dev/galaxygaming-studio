import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thief_vault/engine/level.dart';
import 'package:thief_vault/engine/levels.dart';
import 'package:thief_vault/engine/world.dart';
import 'package:thief_vault/main.dart';
import 'package:thief_vault/services/progress_store.dart';
import 'package:thief_vault/services/sound_service.dart';
import 'package:thief_vault/ui/game_screen.dart';

/// Pump a number of 16 ms frames (tickers run; never pumpAndSettle,
/// the game loop animates forever by design).
Future<void> pumpFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Widget app({Progress? progress, SilentSoundService? sound}) {
  return ThiefVaultApp(
    store: MemoryProgressStore(),
    sound: sound ?? SilentSoundService(),
    initialProgress: progress ?? Progress(),
    showIntro: false,
  );
}

void main() {
  setUp(() {
    // Landscape phone-ish surface for every test.
  });

  Future<void> setSurface(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('menu shows title, play, levels, help and sound toggle',
      (tester) async {
    await setSurface(tester);
    final sound = SilentSoundService();
    await tester.pumpWidget(app(sound: sound));
    await pumpFrames(tester, 5);

    expect(find.text('Vault of the\nLittle Thief'), findsOneWidget);
    expect(find.text('Start heist'), findsOneWidget);
    expect(find.text('Choose world'), findsOneWidget);
    expect(find.text('How to play'), findsOneWidget);
    expect(find.text('Sound: on'), findsOneWidget);
    expect(sound.musicPlaying, isTrue);

    await tester.tap(find.text('Sound: on'));
    await pumpFrames(tester, 3);
    expect(find.text('Sound: off'), findsOneWidget);
    expect(sound.muted, isTrue);
    expect(sound.musicPlaying, isFalse);

    await tester.tap(find.text('How to play'));
    await pumpFrames(tester, 10);
    expect(find.textContaining('wall-jump'), findsWidgets);
    await tester.tap(find.text('Got it'));
    await pumpFrames(tester, 10);
    expect(find.text('Start heist'), findsOneWidget);
  });

  testWidgets('level select locks later vaults until unlocked', (tester) async {
    await setSurface(tester);
    await tester.pumpWidget(app());
    await pumpFrames(tester, 5);
    await tester.tap(find.text('Choose world'));
    await pumpFrames(tester, 5);
    expect(find.text('Choose your world'), findsOneWidget);
    await tester.tap(find.textContaining('World 1'));
    await pumpFrames(tester, 5);

    expect(find.textContaining('World 1'), findsOneWidget);
    expect(find.text('Training Vault'), findsOneWidget);
    expect(find.text('Trap Room'), findsOneWidget);
    expect(find.text('Master Vault'), findsOneWidget);
    expect(find.byIcon(Icons.lock), findsNWidgets(2));

    await tester.tap(find.text('Master Vault'));
    await pumpFrames(tester, 5);
    expect(find.textContaining('Locked'), findsWidgets);
    // Still on level select, not in the game.
    expect(find.textContaining('World 1'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to worlds'));
    await pumpFrames(tester, 5);
    expect(find.text('Choose your world'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to menu'));
    await pumpFrames(tester, 5);
    expect(find.text('Start heist'), findsOneWidget);
  });

  testWidgets('unlocked progress opens every vault with best stats',
      (tester) async {
    await setSurface(tester);
    final progress = Progress(unlockedLevels: 3);
    progress.recordCompletion(
        1, const LevelResult(gold: 8, treasures: 1, deaths: 0, seconds: 31), 3);
    await tester.pumpWidget(app(progress: progress));
    await pumpFrames(tester, 5);
    expect(find.text('Continue heist'), findsOneWidget);
    await tester.tap(find.text('Choose world'));
    await pumpFrames(tester, 5);
    await tester.tap(find.textContaining('World 1'));
    await pumpFrames(tester, 5);
    expect(find.byIcon(Icons.lock), findsNothing);
    expect(find.textContaining('Best: 8/12 gold'), findsOneWidget);
  });

  testWidgets('game HUD, touch controls, pause and resume', (tester) async {
    await setSurface(tester);
    await tester.pumpWidget(app());
    await pumpFrames(tester, 5);
    await tester.tap(find.text('Start heist'));
    await pumpFrames(tester, 10);

    expect(find.textContaining('Level 1'), findsOneWidget);
    expect(find.text('0/12'), findsOneWidget);
    expect(find.bySemanticsLabel('Move left'), findsOneWidget);
    expect(find.bySemanticsLabel('Move right'), findsOneWidget);
    expect(find.bySemanticsLabel('Jump'), findsOneWidget);

    // Pause overlay.
    await tester.tap(find.byTooltip('Pause'));
    await pumpFrames(tester, 5);
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);
    expect(find.text('Restart level'), findsOneWidget);
    expect(find.text('World levels'), findsOneWidget);

    await tester.tap(find.text('Resume'));
    await pumpFrames(tester, 5);
    expect(find.text('Paused'), findsNothing);
  });

  testWidgets('holding the right touch button runs into the pit and dies',
      (tester) async {
    await setSurface(tester);
    await tester.pumpWidget(app());
    await pumpFrames(tester, 5);
    await tester.tap(find.text('Start heist'));
    await pumpFrames(tester, 10);

    final gesture = await tester
        .startGesture(tester.getCenter(find.bySemanticsLabel('Move right')));
    // Run right through the tunnel and into the spike pit (no jump).
    await pumpFrames(tester, 220);
    await gesture.up();
    await pumpFrames(tester, 5);

    expect(find.text('Caught!'), findsOneWidget);
    expect(find.text('Retry now'), findsOneWidget);

    await tester.tap(find.text('Retry now'));
    await pumpFrames(tester, 10);
    expect(find.text('Caught!'), findsNothing);
  });

  testWidgets('keyboard: arrows move, space jumps, P pauses', (tester) async {
    await setSurface(tester);
    await tester.pumpWidget(app());
    await pumpFrames(tester, 5);
    await tester.tap(find.text('Start heist'));
    await pumpFrames(tester, 10);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    await pumpFrames(tester, 30);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await pumpFrames(tester, 10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await pumpFrames(tester, 30);
    // Still alive in the game (no death overlay this early).
    expect(find.text('Caught!'), findsNothing);
    expect(find.textContaining('Level 1'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await pumpFrames(tester, 5);
    expect(find.text('Paused'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await pumpFrames(tester, 5);
    expect(find.text('Paused'), findsNothing);
  });

  testWidgets('reaching the chest shows completion and next level',
      (tester) async {
    await setSurface(tester);
    // Tiny custom room: chest a short walk from spawn.
    const tiny = LevelDef(
      id: 1,
      name: 'Training Vault',
      subtitle: '',
      hint: '',
      spawnX: 100,
      spawnFeetY: 492,
      platforms: [
        PlatformDef(Aabb(0, 0, 16, 540)),
        PlatformDef(Aabb(944, 0, 16, 540)),
        PlatformDef(Aabb(0, 0, 960, 16)),
        PlatformDef(Aabb(0, 492, 960, 48)),
      ],
      gold: [GoldDef(180, 466)],
      exit: ExitDef(Aabb(280, 440, 52, 52)),
    );
    LevelResult? reported;
    var nextPressed = false;
    await tester.pumpWidget(MaterialApp(
      home: GameScreen(
        level: tiny,
        sound: SilentSoundService(),
        hasNextLevel: true,
        onComplete: (r) => reported = r,
        onExit: () {},
        onNextLevel: () => nextPressed = true,
      ),
    ));
    await pumpFrames(tester, 10);

    final gesture = await tester
        .startGesture(tester.getCenter(find.bySemanticsLabel('Move right')));
    await pumpFrames(tester, 90);
    await gesture.up();
    await pumpFrames(tester, 10);

    expect(find.text('Vault Cracked!'), findsOneWidget);
    expect(find.text('Next level'), findsOneWidget);
    expect(find.text('Replay level'), findsOneWidget);
    expect(reported, isNotNull);
    expect(reported!.gold, 1);

    await tester.tap(find.text('Next level'));
    await pumpFrames(tester, 5);
    expect(nextPressed, isTrue);
  });

  testWidgets('final level completion shows the victory screen',
      (tester) async {
    await setSurface(tester);
    final world = World(level3);
    // Teleport next to the chest and step into it.
    world.px = 120;
    world.py = 150 - World.playerH;
    for (var i = 0; i < 240 && !world.completed; i++) {
      world.step(const Input(left: true));
    }
    expect(world.completed, isTrue);

    await tester.pumpWidget(MaterialApp(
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
    await pumpFrames(tester, 10);
    expect(find.text('Master Thief!'), findsOneWidget);
    expect(find.textContaining('crown jewel'), findsOneWidget);
    expect(find.text('Next level'), findsNothing);
  });

  testWidgets('restart button resets the level', (tester) async {
    await setSurface(tester);
    await tester.pumpWidget(app());
    await pumpFrames(tester, 5);
    await tester.tap(find.text('Start heist'));
    await pumpFrames(tester, 60);
    await tester.tap(find.byTooltip('Restart level'));
    await pumpFrames(tester, 5);
    // Timer chip back near zero and HUD intact.
    expect(find.text('0s'), findsOneWidget);
    expect(find.textContaining('Level 1'), findsOneWidget);
  });
}
