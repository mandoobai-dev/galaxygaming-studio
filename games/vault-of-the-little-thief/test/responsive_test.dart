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
      // Next, Replay and Main menu all visible together, no scrolling.
      expect(find.byType(Scrollable), findsNothing);
      for (final label in ['Next level', 'Replay', 'Main menu']) {
        final finder = find.text(label);
        expect(finder, findsOneWidget, reason: label);
        final rect = tester.getRect(finder);
        expect(rect.top, greaterThanOrEqualTo(0), reason: label);
        expect(rect.bottom, lessThanOrEqualTo(size.height), reason: label);
        expect(rect.left, greaterThanOrEqualTo(0), reason: label);
        expect(rect.right, lessThanOrEqualTo(size.width), reason: label);
      }
      await tester.tap(find.text('Next level'));
      await pumpFrames(tester, 3);
      expect(next, isTrue);
      expect(exited, isFalse);
    });

    testWidgets('app splash and menu fit without scrolling at $size',
        (tester) async {
      setView(tester, size,
          padding: const EdgeInsets.only(top: 24, bottom: 20));
      await tester.pumpWidget(ThiefVaultApp(
        store: MemoryProgressStore(),
        sound: SilentSoundService(),
        initialProgress: Progress(),
      ));
      await pumpFrames(tester, 5);
      expect(find.text('Vault of the Little Thief'), findsOneWidget);
      expect(find.byType(Scrollable), findsNothing);
      await tester.tap(find.text('Tap to continue'));
      await pumpFrames(tester, 5);
      expect(find.text('Start heist'), findsOneWidget);
      expect(find.text('Story'), findsNothing);
      expect(find.text('How to play'), findsNothing);
      expect(find.byType(Scrollable), findsNothing);
      final start = tester.getRect(find.text('Start heist'));
      expect(start.bottom, lessThanOrEqualTo(size.height));
      expect(tester.takeException(), isNull);
    });

    testWidgets('full-screen play with translucent raised controls at $size',
        (tester) async {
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
      expect(find.byType(Scrollable), findsNothing);
      // The vault painter fills the whole screen edge to edge.
      final paint = tester.getRect(find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is VaultPainter));
      expect(paint, Rect.fromLTWH(0, 0, size.width, size.height));
      // The whole room stays visible: wider screens reveal more hall,
      // never a stretched or cropped room.
      final visible = VaultPainter.visibleRect(size);
      expect(visible.left, lessThanOrEqualTo(0));
      expect(visible.right, greaterThanOrEqualTo(960));
      expect(visible.top, lessThanOrEqualTo(0));
      expect(visible.bottom, greaterThanOrEqualTo(540));
      // Controls float translucent, raised and inset; left/right side
      // by side, jump opposite.
      final left = tester.getRect(find.bySemanticsLabel('Move left'));
      final right = tester.getRect(find.bySemanticsLabel('Move right'));
      final jump = tester.getRect(find.bySemanticsLabel('Jump'));
      expect(right.left - left.right, lessThan(24));
      expect(jump.left, greaterThan(right.right));
      expect(left.left, greaterThanOrEqualTo(24));
      expect(size.width - jump.right, greaterThanOrEqualTo(24));
      expect(size.height - left.bottom, greaterThanOrEqualTo(24));
      expect(size.height - jump.bottom, greaterThanOrEqualTo(24));
      final opacities = tester
          .widgetList<Opacity>(find.byType(Opacity))
          .map((o) => o.opacity);
      expect(opacities.any((o) => o < 1), isTrue,
          reason: 'controls are translucent over the full-screen vault');
    });
  }
}
