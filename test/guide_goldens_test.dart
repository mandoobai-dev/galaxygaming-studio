// صور دليل الاستخدام: شاشات حقيقية من التطبيق بالترتيب الذي يمرّ عليه المستخدم.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/lock.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/ui/home_page.dart';
import 'package:game_studio/ui/library_page.dart';
import 'package:game_studio/ui/lock_page.dart';
import 'package:game_studio/ui/settings_page.dart';

import 'ui_harness.dart';

void main() {
  setUpAll(loadRenderFonts);

  Future<AppState> state() async {
    SharedPreferences.setMockInitialValues({});
    final s = AppState(StudioStore());
    await s.load();
    await s.saveSettings(s.settings.copyWith(providers: {
      for (final k in ProviderKind.values)
        k: ProviderConfig(
            kind: k,
            apiKey: k == ProviderKind.custom ? 'demo' : '',
            model: '',
            baseUrl: k == ProviderKind.custom ? 'https://api.example.com/v1' : ''),
    }));
    return s;
  }

  testWidgets('guide-keys', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 1400);
    final s = await state();
    await tester.pumpWidget(renderWrap(s, const SettingsPage()));
    await tester.pumpAndSettle();
    await expectLater(find.byType(SettingsPage),
        matchesGoldenFile('goldens/guide/keys.png'));
  });

  testWidgets('guide-library', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 1400);
    final s = await state();
    await tester.pumpWidget(renderWrap(s, const LibraryPage()));
    await tester.pumpAndSettle();
    await expectLater(find.byType(LibraryPage),
        matchesGoldenFile('goldens/guide/library.png'));
  });

  testWidgets('guide-lock', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, w: 360, h: 760);
    SharedPreferences.setMockInitialValues({});
    final store = LockStore();
    await store.setPin('1234', biometric: true);
    final s = AppState(StudioStore());
    await s.load();
    await tester.pumpWidget(
        renderWrap(s, LockPage(next: const SizedBox(), store: store)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(LockPage),
        matchesGoldenFile('goldens/guide/lock.png'));
  });

  testWidgets('guide-home', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 1400);
    final s = await state();
    await tester.pumpWidget(renderWrap(s, const HomePage()));
    await tester.pumpAndSettle();
    await expectLater(find.byType(HomePage),
        matchesGoldenFile('goldens/guide/home.png'));
  });
}
