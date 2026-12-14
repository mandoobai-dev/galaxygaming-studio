import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/l10n.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/theme.dart';
import 'package:game_studio/ui/home_page.dart';
import 'package:game_studio/ui/onboarding_page.dart';

void main() {
  tearDown(() => appLanguage = 'ar');

  test('كل نص بالجدول له مقابل إنجليزي غير فاضي', () {
    for (final e in enStrings.entries) {
      expect(e.value.trim(), isNotEmpty, reason: e.key);
      expect(e.value, isNot(e.key), reason: e.key);
    }
  });

  test('العربية بترجع العربي، والإنجليزية بترجع الإنجليزي', () {
    appLanguage = 'ar';
    expect(tr('المشاريع'), 'المشاريع');
    appLanguage = 'en';
    expect(tr('المشاريع'), 'Projects');
    expect(tr('نص ما له مقابل'), 'نص ما له مقابل');
  });

  test('النص الثنائي: إنجليزي أولًا ثم عربي', () {
    appLanguage = 'en';
    expect(bilingual('المشاريع'), 'Projects\nالمشاريع');
  });

  testWidgets('الصفحة الرئيسية بالإنجليزية', (tester) async {
    SharedPreferences.setMockInitialValues({});
    appLanguage = 'en';
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final state = AppState(StudioStore());
    await state.load();
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: studioTheme(),
        home: const Directionality(
            textDirection: TextDirection.ltr,
            child: Scaffold(body: SafeArea(child: HomePage()))),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Game Studio'), findsOneWidget);
    expect(find.text('New project'), findsOneWidget);
    expect(find.text('Asset library and licences'), findsOneWidget);
  });


  test('إصدار «عن التطبيق» يطابق pubspec', () async {
    final pub = await File('pubspec.yaml').readAsString();
    final m = RegExp(r'^version:\s*([0-9.]+)\+([0-9]+)', multiLine: true)
        .firstMatch(pub);
    expect(m, isNotNull);
    expect(kVersion, m!.group(1));
    expect(kBuildNumber.toString(), m.group(2));
  });
}
