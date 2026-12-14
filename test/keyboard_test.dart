// الكيبورد مفتوح: الحقل يبقى ظاهرًا، والزر يبقى فوق الكيبورد ومفعّلًا.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/store.dart';
import 'package:game_studio/ui/onboarding_page.dart';

import 'ui_harness.dart';

const double _screenH = 760;
const double _keyboard = 320;

Future<void> _pump(WidgetTester tester, {required double height}) async {
  SharedPreferences.setMockInitialValues({});
  final state = AppState(StudioStore());
  await state.load();
  tester.view.devicePixelRatio = 1.0;
  await tester.binding.setSurfaceSize(Size(360, height));
  addTearDown(() {
    tester.view.reset();
    tester.binding.setSurfaceSize(null);
  });
  await tester.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: renderTheme(),
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(360, height),
          viewInsets: const EdgeInsets.only(bottom: _keyboard),
        ),
        child: const Directionality(
            textDirection: TextDirection.rtl, child: OnboardingPage()),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadRenderFonts);

  testWidgets('with the keyboard open the field and button stay on screen', (tester) async {
    await _pump(tester, height: _screenH);
    await tester.enterText(find.byType(TextField).first, 'برج الأرقام');
    await tester.pumpAndSettle();

    final field = tester.getRect(find.byType(TextField).first);
    final visibleBottom = _screenH - _keyboard;
    expect(field.top, greaterThanOrEqualTo(0), reason: 'field scrolled off the top');
    expect(field.bottom, lessThanOrEqualTo(visibleBottom),
        reason: 'field is under the keyboard');

    final btn = find.widgetWithText(FilledButton, 'التالي');
    expect(btn, findsOneWidget);
    final b = tester.getRect(btn);
    expect(b.bottom, lessThanOrEqualTo(visibleBottom),
        reason: 'button is under the keyboard');
    expect(b.height, greaterThan(30));
    expect(tester.widget<FilledButton>(btn).onPressed, isNotNull,
        reason: 'button must be enabled once a name is typed');

    await tester.tap(btn);
    await tester.pumpAndSettle();
    expect(find.text('اكتب الفكرة في جملتين'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('short phone with keyboard: nothing overflows', (tester) async {
    await _pump(tester, height: 640);
    await tester.enterText(find.byType(TextField).first, 'برج');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final btn = find.widgetWithText(FilledButton, 'التالي');
    expect(btn, findsOneWidget);
    expect(tester.getRect(btn).bottom, lessThanOrEqualTo(640 - _keyboard));
  });

  testWidgets('screenshot with the keyboard open', (tester) async {
    await _pump(tester, height: _screenH);
    await tester.enterText(find.byType(TextField).first, 'برج الأرقام');
    await tester.pumpAndSettle();
    await expectLater(find.byType(OnboardingPage),
        matchesGoldenFile('goldens/keyboard-open.png'));
  });
}
