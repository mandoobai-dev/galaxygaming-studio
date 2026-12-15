// صور مركز التشغيل بالعربية والإنجليزية، وصور تبديل اللغة يحدث فعلًا.
// تُكتب بالتشغيل: flutter test test/run_center_shots_test.dart --update-goldens
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/github.dart';
import 'package:game_studio/l10n.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/ui/run_center_page.dart';
import 'package:game_studio/ui/settings_page.dart';

import 'ui_harness.dart';

class _Fake implements Transport {
  final Map<String, String> replies = {};
  bool repoMissing = false;
  int providerCalls = 0;

  String? _match(String url) {
    String? best;
    for (final k in replies.keys) {
      if (url.contains(k) && (best == null || k.length > best.length)) {
        best = k;
      }
    }
    return best;
  }

  HttpResult _respond(String url) {
    if (url.contains('api.github.com')) {
      if (url.endsWith('/repos/mandoobai-dev/galaxygaming-studio-work')) {
        if (repoMissing) return const HttpResult(404, '{"message":"Not Found"}');
        return const HttpResult(200, '{"private":true,"default_branch":"main"}');
      }
      if (url.endsWith('/user/repos')) {
        return const HttpResult(
            403, '{"message":"Resource not accessible by personal access token"}');
      }
      final k = _match(url);
      return HttpResult(200, k == null ? '{}' : replies[k]!);
    }
    providerCalls++;
    if (url.contains('anthropic')) {
      return HttpResult(
          200,
          jsonEncode({
            'content': [
              {
                'type': 'text',
                'text': '```dart\n'
                    "import 'package:flutter/material.dart';\n"
                    "void main() => runApp(const MaterialApp(home: Text('x')));\n"
                    '```'
              }
            ]
          }));
    }
    if (url.contains('generativelanguage')) {
      return const HttpResult(200,
          '{"candidates":[{"content":{"parts":[{"text":"مخرج القسم"}]}}]}');
    }
    return const HttpResult(
        200, '{"choices":[{"message":{"content":"مخرج القسم"}}]}');
  }

  @override
  Future<HttpResult> get(String u, Map<String, String> h) async => _respond(u);
  @override
  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      _respond(u);
  @override
  Future<HttpResult> post(String u, Map<String, String> h, String b) async =>
      _respond(u);
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async =>
      _respond(u);
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async =>
      _respond(u);
}

_Fake _github(String slug) {
  final f = _Fake();
  f.replies['/git/ref/heads/main'] = '{"object":{"sha":"parent1"}}';
  f.replies['/git/commits/parent1'] = '{"tree":{"sha":"tree1"}}';
  f.replies['/git/blobs'] = '{"sha":"blob1"}';
  f.replies['/git/trees'] = '{"sha":"tree2"}';
  f.replies['/git/commits'] = '{"sha":"commit2"}';
  f.replies['/git/refs/heads/main'] = '{"ref":"refs/heads/main"}';
  f.replies['/actions/runs?'] = jsonEncode({
    'workflow_runs': [
      {
        'id': 42,
        'run_number': 7,
        'status': 'completed',
        'conclusion': 'success',
        'head_sha': 'commit2',
        'html_url': 'https://github.com/x/y/actions/runs/42',
        'created_at': '2026-12-15T08:00:00Z',
        'path': '.github/workflows/build-game-$slug.yml',
      }
    ]
  });
  f.replies['/actions/runs/42'] = jsonEncode({
    'id': 42,
    'run_number': 7,
    'status': 'completed',
    'conclusion': 'success',
    'head_sha': 'commit2',
    'html_url': 'https://github.com/x/y/actions/runs/42',
    'created_at': '2026-12-15T08:00:00Z',
    'path': '.github/workflows/build-game-$slug.yml',
  });
  f.replies['/releases/tags/'] = jsonEncode({
    'assets': [
      {
        'name': 'app-release.apk',
        'browser_download_url':
            'https://github.com/mandoobai-dev/galaxygaming-studio-work/releases/download/game-$slug-7/app-release.apk',
        'size': 42000000,
      }
    ]
  });
  return f;
}

StudioSettings _settings(String lang) {
  final base = StudioSettings.defaults();
  return base.copyWith(
    language: lang,
    providers: {
      for (final k in ProviderKind.values)
        k: ProviderConfig(
          kind: k,
          apiKey: 'sk-test-1234567890',
          model: base.providerFor('design').model,
        ),
    },
    github: const GitHubConfig(
      token: 'gh-test-token',
      repo: 'mandoobai-dev/galaxygaming-studio',
    ),
  );
}

Future<AppState> _state(String lang) async {
  SharedPreferences.setMockInitialValues({});
  final s = AppState(StudioStore());
  await s.load();
  await s.saveSettings(_settings(lang));
  // معرّف ثابت: الصور المرجعية لازم تكون نفسها كل مرة (المعرّف يدخل رابط الـAPK).
  await s.upsertProject(Project(
    id: '1765800000000000',
    title: 'برج الأرقام',
    idea: 'لعبة قصيرة: العب جولة، اجمع نقاطًا، ورقّي البرج درجة كل مرة.',
    createdAt: DateTime(2026, 12, 15, 8),
    stages: [for (final d in departmentOrder) StageRun(deptId: d)],
  ));
  return s;
}

/// غلاف مثل StudioApp نفسه: اللغة والاتجاه يتبعان الإعدادات المحفوظة،
/// فأي تغيير لغة يعيد بناء الشجرة كلها فورًا.
Widget _wrap(AppState state, Widget child) => AppScope(
      state: state,
      child: AnimatedBuilder(
        animation: state,
        builder: (context, _) {
          appLanguage = state.settings.language;
          final rtl = appLanguage != 'en';
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: Locale(appLanguage),
            theme: renderTheme(),
            home: Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: child,
            ),
          );
        },
      ),
    );

void main() {
  setUp(() async {
    appLanguage = 'ar';
    await loadRenderFonts();
  });
  tearDown(() => appLanguage = 'ar');

  testWidgets('مركز التشغيل — عربي', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    await setPhone(tester, h: 1200);
    final state = await _state('ar');
    final p = state.projects.first;
    await tester.pumpWidget(_wrap(
        state,
        RunCenterPage(
            project: p,
            transport: _github(slugFor(p.title, p.id)),
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(RunCenterPage),
        matchesGoldenFile('goldens/run-center/ar-ready.png'));

    await tester.tap(find.text('شغّل الكل'));
    await tester.pumpAndSettle();
    await expectLater(find.byType(RunCenterPage),
        matchesGoldenFile('goldens/run-center/ar-result.png'));
  });

  testWidgets('مركز التشغيل — إنجليزي', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    await setPhone(tester, h: 1200);
    final state = await _state('en');
    final p = state.projects.first;
    await tester.pumpWidget(_wrap(
        state,
        RunCenterPage(
            project: p,
            transport: _github(slugFor(p.title, p.id)),
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(RunCenterPage),
        matchesGoldenFile('goldens/run-center/en-ready.png'));

    await tester.tap(find.text('Run everything'));
    await tester.pumpAndSettle();
    await expectLater(find.byType(RunCenterPage),
        matchesGoldenFile('goldens/run-center/en-result.png'));
  });

  testWidgets('تبديل اللغة يحدث فورًا — قبل وبعد', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    await setPhone(tester, h: 1000);
    final state = await _state('ar');
    await tester.pumpWidget(_wrap(
        state, const Scaffold(body: SafeArea(child: SettingsPage()))));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('لغة الواجهة'), 300,
        scrollable: find.byType(Scrollable).first, maxScrolls: 80);
    // ننزل شويّ لنشوف عنوان القسم مع البطاقة
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 140));
    await tester.pumpAndSettle();
    await expectLater(find.byType(SettingsPage),
        matchesGoldenFile('goldens/run-center/lang-before-ar.png'));

    // الضغط على English وحده — بلا زر حفظ
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    await expectLater(find.byType(SettingsPage),
        matchesGoldenFile('goldens/run-center/lang-after-en.png'));
  });

  testWidgets('مركز التشغيل — فشل 403 على المستودع', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    await setPhone(tester, h: 1200);
    final state = await _state('ar');
    final p = state.projects.first;
    final fake = _github(slugFor(p.title, p.id))..repoMissing = true;
    await tester.pumpWidget(_wrap(
        state,
        RunCenterPage(project: p, transport: fake, poll: Duration.zero)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شغّل الكل'));
    await tester.pumpAndSettle();
    await expectLater(find.byType(RunCenterPage),
        matchesGoldenFile('goldens/run-center/ar-build-403.png'));
  });
}
