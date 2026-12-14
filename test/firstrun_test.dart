import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_studio/main.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/ui/home_page.dart';
import 'package:game_studio/ui/onboarding_page.dart';
import 'package:game_studio/ui/project_page.dart';

void main() {
  testWidgets('first run: name -> idea -> start opens the project', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(home: const OnboardingPage()),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'برج الأرقام');
    await tester.pumpAndSettle();
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'لعبة قصيرة: جولة ونقاط وترقية.');
    await tester.pumpAndSettle();
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('ابدأ'), findsOneWidget);
    await tester.tap(find.text('ابدأ'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.byType(ProjectPage), findsOneWidget);
    expect(state.projects.length, 1);
  });

  testWidgets('new project dialog works twice from the home list', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    await state.markOnboarded();
    await tester.pumpWidget(AppScope(
      state: state,
      child: const MaterialApp(home: Scaffold(body: HomePage())),
    ));
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('مشروع جديد'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'مشروع $i');
      await tester.enterText(find.byType(TextField).at(1), 'فكرة المشروع رقم $i');
      await tester.pumpAndSettle();
      await tester.tap(find.text('أنشئ'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.byType(ProjectPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    expect(state.projects.length, 2);
  });

  testWidgets('buttons stay reachable with the keyboard open', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
              size: Size(360, 800), viewInsets: EdgeInsets.only(bottom: 300)),
          child: const OnboardingPage(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'برج الأرقام');
    await tester.pumpAndSettle();
    final btn = tester.getRect(find.widgetWithText(FilledButton, 'التالي'));
    expect(btn.bottom, lessThanOrEqualTo(800));
    expect(btn.top, greaterThanOrEqualTo(0));
    expect(tester.takeException(), isNull);
  });
}
