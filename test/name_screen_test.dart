import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_studio/main.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/theme.dart';
import 'package:game_studio/ui/onboarding_page.dart';
import 'package:game_studio/ui/project_page.dart';

Future<void> _pump(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final state = AppState(StudioStore());
  await state.load();
  await tester.pumpWidget(AppScope(
      state: state, child: const MaterialApp(home: OnboardingPage())));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('typing a name enables the confirm button and it advances', (tester) async {
    await _pump(tester);
    expect(find.text('ما اسم اللعبة؟'), findsOneWidget);

    final btn = find.widgetWithText(FilledButton, 'التالي');
    expect(tester.widget<FilledButton>(btn).onPressed, isNull,
        reason: 'empty name must not be submittable');

    await tester.enterText(find.byType(TextField).first, 'برج الأرقام');
    await tester.pump();

    expect(tester.widget<FilledButton>(btn).onPressed, isNotNull,
        reason: 'a typed name must enable the button');

    await tester.tap(btn);
    await tester.pumpAndSettle();
    expect(find.text('اكتب الفكرة في جملتين'), findsOneWidget,
        reason: 'tapping confirm must advance to the idea step');
  });

  testWidgets('a name set without onChanged still enables the button', (tester) async {
    await _pump(tester);
    // بعض لوحات المفاتيح تُدخل النص عبر وحدة التحكم دون تشغيل onChanged.
    final field = tester.widget<TextField>(find.byType(TextField).first);
    field.controller!.text = 'لعبة تجريبية';
    await tester.pump();
    final btn = find.widgetWithText(FilledButton, 'التالي');
    expect(tester.widget<FilledButton>(btn).onPressed, isNotNull);
    await tester.tap(btn);
    await tester.pumpAndSettle();
    expect(find.text('اكتب الفكرة في جملتين'), findsOneWidget);
  });

  testWidgets('the whole first run reaches the project page', (tester) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextField).first, 'برج الأرقام');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'التالي'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'لعبة قصيرة: جولة ونقاط وترقية.');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'التالي'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'ابدأ'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.byType(ProjectPage), findsOneWidget);
  });

  testWidgets('with the real app theme the confirm button lays out and works', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    await tester.binding.setSurfaceSize(const Size(360, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: studioTheme(),
        home: const Directionality(
            textDirection: TextDirection.rtl, child: OnboardingPage()),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField).first, 'برج الأرقام');
    await tester.pumpAndSettle();
    final btn = find.widgetWithText(FilledButton, 'التالي');
    expect(tester.getSize(btn).width.isFinite, isTrue);
    await tester.tap(btn);
    await tester.pumpAndSettle();
    expect(find.text('اكتب الفكرة في جملتين'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small phone: the next button is on screen and tappable', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: studioTheme(),
        home: const Directionality(
            textDirection: TextDirection.rtl, child: OnboardingPage()),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'برج الأرقام');
    await tester.pumpAndSettle();
    final btn = find.widgetWithText(FilledButton, 'التالي');
    expect(btn, findsOneWidget);
    final r = tester.getRect(btn);
    expect(r.width, greaterThan(40));
    expect(r.height, greaterThan(30));
    expect(r.top, greaterThanOrEqualTo(0));
    expect(r.bottom, lessThanOrEqualTo(640));
    await tester.tap(btn);
    await tester.pumpAndSettle();
    expect(find.text('اكتب الفكرة في جملتين'), findsOneWidget);
  });
}
