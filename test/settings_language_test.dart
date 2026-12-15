// تبديل اللغة في صفحة المفاتيح: يسري فورًا ويُحفظ بلا زر «احفظ»،
// وبقية الإعدادات تبقى على زر «احفظ» كما هي.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/l10n.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/theme.dart';
import 'package:game_studio/ui/settings_page.dart';

Widget _app(AppState state, Widget child) => AppScope(
      state: state,
      child: AnimatedBuilder(
        animation: state,
        builder: (context, _) {
          appLanguage = state.settings.language;
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: Locale(appLanguage),
            theme: studioTheme(),
            home: Directionality(
              textDirection: appLanguage == 'en'
                  ? TextDirection.ltr
                  : TextDirection.rtl,
              child: Scaffold(body: SafeArea(child: child)),
            ),
          );
        },
      ),
    );

StudioSettings _saved() {
  final base = StudioSettings.defaults();
  return base.copyWith(providers: {
    for (final k in ProviderKind.values)
      k: ProviderConfig(
        kind: k,
        apiKey: k == ProviderKind.openai ? 'sk-saved-1234' : '',
        model: base.providerFor('design').model,
      ),
  });
}

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({});
  final s = AppState(StudioStore());
  await s.load();
  await s.saveSettings(_saved());
  return s;
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// الصفحة طويلة: ننزل لعنصر قبل ما نلمسه.
Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 300,
      scrollable: find.byType(Scrollable).first, maxScrolls: 80);
  await tester.pumpAndSettle();
}

/// خط حقيقي: بلا خط، كل حرف مربّع عريض، وبعض الصفوف تنكسر في الاختبار
/// بينما هي سليمة على الجهاز.
Future<void> _loadFont() async {
  for (final path in [
    'assets/fonts/Cairo.ttf',
    '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
  ]) {
    final f = File(path);
    if (!f.existsSync()) continue;
    final loader = FontLoader('Cairo')
      ..addFont(Future.value(ByteData.view((await f.readAsBytes()).buffer)));
    await loader.load();
    return;
  }
}

void main() {
  setUp(_loadFont);
  tearDown(() => appLanguage = 'ar');

  testWidgets('اختيار الإنجليزية يطبّقها ويحفظها فورًا، بلا زر احفظ',
      (tester) async {
    _phone(tester);

    final state = await _state();
    await tester.pumpWidget(_app(state, const SettingsPage()));
    await tester.pumpAndSettle();

    // البداية عربية: قسم اللغة نفسه
    await _scrollTo(tester, find.text('لغة الواجهة'));
    expect(find.text('لغة الواجهة'), findsOneWidget);
    expect(find.text('Interface language'), findsNothing);

    await _scrollTo(tester, find.text('English'));
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    // الواجهة تبدّلت فورًا، بلا لمس زر «احفظ»
    expect(appLanguage, 'en');
    expect(find.text('Interface language'), findsOneWidget);
    expect(find.text('لغة الواجهة'), findsNothing);

    // واختيار اللغة انحفظ فعلًا على الجهاز
    expect(state.settings.language, 'en');
    final reloaded = await StudioStore().loadSettings();
    expect(reloaded.language, 'en');

    // وبقية الإعدادات ما زالت على زر «احفظ»: زر الحفظ موجود كما هو
    await _scrollTo(tester, find.text('Save'));
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('التبديل لا يحفظ تعديلات المفاتيح غير المحفوظة', (tester) async {
    _phone(tester);

    final state = await _state();
    await tester.pumpWidget(_app(state, const SettingsPage()));
    await tester.pumpAndSettle();

    // مفتاح مكتوب ولم يُحفظ بعد
    await tester.enterText(
        find.widgetWithText(TextField, 'المفتاح').first, 'sk-typed-not-saved');
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('English'));
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    // اللغة انحفظت، والمفتاح المكتوب ما انحفظ
    final reloaded = await StudioStore().loadSettings();
    expect(reloaded.language, 'en');
    expect(reloaded.providers[ProviderKind.openai]!.apiKey, 'sk-saved-1234');

    // وبعد زر الحفظ، المفتاح ينحفظ مثل قبل
    await _scrollTo(tester, find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final after = await StudioStore().loadSettings();
    expect(after.providers[ProviderKind.openai]!.apiKey, 'sk-typed-not-saved');
  });

  testWidgets('الرجوع إلى العربية يسري فورًا أيضًا', (tester) async {
    _phone(tester);

    final state = await _state();
    await state.saveSettings(state.settings.copyWith(language: 'en'));
    await tester.pumpWidget(_app(state, const SettingsPage()));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('Interface language'));
    expect(find.text('Interface language'), findsOneWidget);
    await _scrollTo(tester, find.text('Arabic'));
    await tester.tap(find.text('Arabic'));
    await tester.pumpAndSettle();

    expect(appLanguage, 'ar');
    expect(find.text('لغة الواجهة'), findsOneWidget);
    expect(find.text('Interface language'), findsNothing);
    final reloaded = await StudioStore().loadSettings();
    expect(reloaded.language, 'ar');
  });
}
