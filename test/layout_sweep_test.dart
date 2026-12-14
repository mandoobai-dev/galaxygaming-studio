// كنسة على كل شاشة بعرض صغير وبثيم التطبيق الحقيقي: أي زر يأخذ حجمه الأدنى
// من الثيم ويقع داخل أب بعرض غير محدود يكسر التخطيط ويفشل هنا.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/lock.dart';
import 'package:game_studio/manifest.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/ui/home_page.dart';
import 'package:game_studio/ui/library_page.dart';
import 'package:game_studio/ui/limits_page.dart';
import 'package:game_studio/ui/lock_page.dart';
import 'package:game_studio/ui/onboarding_page.dart';
import 'package:game_studio/ui/project_page.dart';
import 'package:game_studio/ui/settings_page.dart';

import 'ui_harness.dart';
import 'package:game_studio/l10n.dart';

Project _p({bool review = false}) => Project(
      id: 'sweep',
      title: 'برج الأرقام',
      idea: 'لعبة قصيرة: جولة واحدة، أرقام تتساقط، وترقية واحدة.',
      createdAt: DateTime(2026, 12, 14),
      stages: [
        for (final d in ['design', 'code', 'art', 'audio', 'quality'])
          StageRun(deptId: d, status: StageStatus.done, output: 'مخرج $d'),
      ],
      manifest: const ProjectManifest({'idea': 'فكرة', 'loop': 'حلقة'}),
    );

Future<void> _sweep(WidgetTester tester, String name, Widget page,
    {double w = 320, double h = 900}) async {
  await setPhone(tester, w: w, h: h);
  SharedPreferences.setMockInitialValues({});
  final state = AppState(StudioStore());
  await state.load();
  await state.upsertProject(_p());
  await tester.pumpWidget(renderWrap(state, page));
  // بعض الحالات فيها مؤشر دوّار لا يستقر، فنستخدم نبضات محددة لا pumpAndSettle.
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pump(const Duration(milliseconds: 200));
  expect(tester.takeException(), isNull, reason: '$name threw at ${w}px');
  // نمرّر الصفحة كلها: أخطاء التخطيط تظهر عند البناء أثناء التمرير أيضًا.
  for (var i = 0; i < 6; i++) {
    final lists = find.byType(Scrollable);
    if (lists.evaluate().isEmpty) break;
    await tester.drag(lists.first, const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull, reason: '$name threw while scrolling');
  }
}

/// كل شاشة تُكنس بالعربية وبالإنجليزية: النص الإنجليزي أطول، وفيه تظهر الفيض.
Future<void> _both(WidgetTester t, String name, Widget Function() page) async {
  for (final lang in ['ar', 'en']) {
    appLanguage = lang;
    await _sweep(t, '$name/$lang', page());
  }
  appLanguage = 'ar';
}

void main() {
  setUpAll(loadRenderFonts);

  testWidgets('home', (t) async => _both(t, 'home', () => const HomePage()));
  testWidgets('settings', (t) async => _both(t, 'settings', () => const SettingsPage()));
  testWidgets('limits', (t) async => _both(t, 'limits', () => const LimitsPage()));
  testWidgets('library', (t) async => _both(t, 'library', () => const LibraryPage()));
  testWidgets('onboarding', (t) async => _both(t, 'onboarding', () => const OnboardingPage()));
  testWidgets('project', (t) async => _both(t, 'project', () => ProjectPage(project: _p())));
  testWidgets('project running', (t) async =>
      _both(t, 'project running', () => ProjectPage(project: _p(), debugRunning: true)));
  testWidgets('project build', (t) async => _both(
        t,
        'project build',
        () => ProjectPage(
          project: _p(),
          debugAssets: const {
            'app-release.apk': 'https://example.com/a.apk',
            'app-release.aab': 'https://example.com/a.aab',
            'studio-source.zip': 'https://example.com/s.zip',
          },
          debugReleaseUrl: 'https://example.com/release',
          debugPlayPackUrl: 'https://example.com/play',
        ),
      ));
  testWidgets('lock', (t) async {
    SharedPreferences.setMockInitialValues({});
    final store = LockStore();
    await store.setPin('1234', biometric: true);
    for (final lang in ['ar', 'en']) {
      appLanguage = lang;
      await _sweep(t, 'lock/$lang', LockPage(next: const SizedBox(), store: store));
    }
    appLanguage = 'ar';
  });
}
