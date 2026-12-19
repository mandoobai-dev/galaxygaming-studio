import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thief_vault/engine/levels.dart';
import 'package:thief_vault/engine/world.dart';
import 'package:thief_vault/main.dart';
import 'package:thief_vault/services/progress_store.dart';
import 'package:thief_vault/services/sound_service.dart';
import 'package:thief_vault/ui/game_screen.dart';
import 'package:thief_vault/ui/vault_painter.dart';

Future<void> pumpFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void setView(WidgetTester tester, Size size,
    {EdgeInsets padding = EdgeInsets.zero}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.view.padding = FakeViewPadding(
    left: padding.left,
    top: padding.top,
    right: padding.right,
    bottom: padding.bottom,
  );
  addTearDown(tester.view.reset);
}

World completedWorld() {
  final world = World(level1);
  world.px = 820;
  world.py = 200;
  // Drive the real engine into the chest area if possible; otherwise
  // mark through the public completion path used by widget tests.
  for (var i = 0; i < 600 && !world.completed; i++) {
    world.step(const Input(right: true));
  }
  return world;
}

void main() {
  const sizes = <Size>[
    Size(800, 360), // short landscape phone
    Size(844, 390),
    Size(915, 412),
    Size(640, 360),
    Size(360, 640), // portrait
    Size(412, 915), // tall portrait
    Size(320, 568), // small portrait
  ];

  for (final size in sizes) {
    testWidgets('complete overlay buttons reachable at $size', (tester) async {
      setView(tester, size,
          padding: const EdgeInsets.only(left: 24, right: 24, bottom: 20));
      var next = false;
      var exited = false;
      final world = completedWorld();
      expect(world.completed, isTrue,
          reason: 'bot drive should complete level 1 for overlay test');
      await tester.pumpWidget(MaterialApp(
        home: GameScreen(
          level: level1,
          sound: SilentSoundService(),
          hasNextLevel: true,
          debugInitialWorld: world,
          onComplete: (_) {},
          onExit: () => exited = true,
          onNextLevel: () => next = true,
        ),
      ));
      await pumpFrames(tester, 5);
      expect(tester.takeException(), isNull);
      final nextFinder = find.text('Next level');
      expect(nextFinder, findsOneWidget);
      await tester.ensureVisible(nextFinder);
      await pumpFrames(tester, 3);
      await tester.tap(nextFinder);
      await pumpFrames(tester, 3);
      expect(next, isTrue);
      expect(exited, isFalse);
    });

    testWidgets('app splash story menu fit at $size', (tester) async {
      setView(tester, size,
          padding: const EdgeInsets.only(top: 24, bottom: 20));
      await tester.pumpWidget(ThiefVaultApp(
        store: MemoryProgressStore(),
        sound: SilentSoundService(),
        initialProgress: Progress(),
      ));
      await pumpFrames(tester, 5);
      expect(find.text('Vault of the Little Thief'), findsOneWidget);
      await tester.tap(find.text('Tap to continue'));
      await pumpFrames(tester, 5);
      expect(find.text('Skip story'), findsOneWidget);
      await tester.ensureVisible(find.text('Skip story'));
      await pumpFrames(tester, 3);
      await tester.tap(find.text('Skip story'));
      await pumpFrames(tester, 5);
      await tester.ensureVisible(find.text('Start heist'));
      await pumpFrames(tester, 3);
      expect(find.text('Start heist'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('touch buttons never cover play area at $size', (tester) async {
      setView(tester, size,
          padding: const EdgeInsets.only(left: 24, right: 24, bottom: 20));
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
      await pumpFrames(tester, 5);
      expect(tester.takeException(), isNull);
      final paint = tester.getRect(find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is VaultPainter));
      for (final label in ['Move left', 'Move right', 'Jump']) {
        final button = tester.getRect(find.bySemanticsLabel(label));
        expect(button.overlaps(paint), isFalse,
            reason: '$label must sit outside the play area at $size');
        expect(button.bottom, lessThanOrEqualTo(size.height));
      }
      // Restart + pause HUD buttons also outside (above) the play area.
      for (final tip in ['Restart level', 'Pause']) {
        final button = tester.getRect(find.byTooltip(tip));
        expect(button.overlaps(paint), isFalse,
            reason: '$tip must sit outside the play area at $size');
      }
    });
  }
}
