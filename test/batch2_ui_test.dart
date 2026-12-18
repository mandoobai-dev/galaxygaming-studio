// الدفعة ٢: أزرار كاذبة وحالات عالقة — بذرة لكل إصلاح.
// لا نداء حقيقي لمزوّد ولا GitHub: نقل وهمي فقط.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/blueprint.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/l10n.dart';
import 'package:game_studio/lock.dart';
import 'package:game_studio/main.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';
import 'package:game_studio/report.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/theme.dart';
import 'package:game_studio/ui/lock_page.dart';
import 'package:game_studio/ui/onboarding_page.dart';
import 'package:game_studio/ui/project_page.dart';
import 'package:game_studio/ui/run_center_page.dart';
import 'package:game_studio/ui/settings_page.dart';
import 'package:game_studio/voice.dart';

class _Fake implements Transport {
  int providerCalls = 0;
  final List<String> urls = [];
  Completer<void>? gate;

  HttpResult _respond(String url) {
    if (url.contains('api.github.com')) {
      if (url.endsWith('/repos/me/games-work')) {
        return const HttpResult(
            200, '{"private":true,"default_branch":"main"}');
      }
      if (url.contains('/git/ref/heads/main')) {
        return const HttpResult(200, '{"object":{"sha":"parent1"}}');
      }
      if (url.contains('/git/commits/parent1')) {
        return const HttpResult(200, '{"tree":{"sha":"tree1"}}');
      }
      if (url.contains('/git/blobs')) {
        return const HttpResult(200, '{"sha":"blob1"}');
      }
      if (url.contains('/git/trees')) {
        return const HttpResult(200, '{"sha":"tree2"}');
      }
      if (url.contains('/git/commits')) {
        return const HttpResult(200, '{"sha":"commit2"}');
      }
      if (url.contains('/git/refs/heads/main')) {
        return const HttpResult(200, '{"ref":"refs/heads/main"}');
      }
      if (url.contains('/actions/runs?')) {
        return HttpResult(
            200,
            jsonEncode({
              'workflow_runs': [
                {
                  'id': 42,
                  'run_number': 7,
                  'status': 'completed',
                  'conclusion': 'success',
                  'head_sha': 'commit2',
                  'html_url': 'https://github.com/me/games-work/actions/runs/42',
                  'created_at': '2026-12-15T08:00:00Z',
                  'path': '.github/workflows/build-game-x.yml',
                }
              ]
            }));
      }
      if (url.contains('/actions/runs/42')) {
        return HttpResult(
            200,
            jsonEncode({
              'id': 42,
              'run_number': 7,
              'status': 'completed',
              'conclusion': 'success',
              'head_sha': 'commit2',
              'html_url': 'https://github.com/me/games-work/actions/runs/42',
              'created_at': '2026-12-15T08:00:00Z',
              'path': '.github/workflows/build-game-x.yml',
            }));
      }
      if (url.contains('/releases')) {
        return HttpResult(
            200,
            jsonEncode([
              {
                'tag_name': 'game-x-7',
                'html_url': 'https://github.com/me/games-work/releases/tag/game-x-7',
                'assets': [
                  {
                    'name': 'app-release.apk',
                    'browser_download_url':
                        'https://github.com/me/games-work/releases/download/game-x-7/app-release.apk',
                    'size': 42000000,
                  }
                ],
              }
            ]));
      }
      return const HttpResult(200, '{}');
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
  Future<HttpResult> get(String url, Map<String, String> headers) async {
    urls.add('GET $url');
    return _respond(url);
  }

  @override
  Future<HttpResult> getOnce(String url, Map<String, String> headers) async {
    urls.add('GET $url');
    return _respond(url);
  }

  @override
  Future<HttpResult> post(
      String url, Map<String, String> headers, String body) async {
    urls.add('POST $url');
    if (!url.contains('api.github.com') && gate != null) {
      await gate!.future;
    }
    return _respond(url);
  }

  @override
  Future<HttpResult> put(
          String url, Map<String, String> headers, String body) async =>
      _respond(url);

  @override
  Future<HttpResult> patch(
          String url, Map<String, String> headers, String body) async =>
      _respond(url);
}

StudioSettings _settings() {
  final base = StudioSettings.defaults();
  return base.copyWith(
    providers: {
      for (final k in ProviderKind.values)
        k: ProviderConfig(
            kind: k, apiKey: 'test-key', model: base.providerFor('design').model),
    },
    github: const GitHubConfig(token: 'gh-token', repo: 'me/games'),
  );
}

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
              textDirection:
                  appLanguage == 'en' ? TextDirection.ltr : TextDirection.rtl,
              child: child,
            ),
          );
        },
      ),
    );

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<AppState> _state({Project? project, StudioSettings? settings}) async {
  SharedPreferences.setMockInitialValues({});
  final s = AppState(StudioStore());
  await s.load();
  await s.saveSettings(settings ?? _settings());
  if (project != null) await s.upsertProject(project);
  return s;
}

Blueprint _bp() => const Blueprint(
      appName: 'برج الأرقام',
      template: 'لعبة',
      direction: 'داكن هادئ',
      primary: '#1E90FF',
      palette: ['#0A1F44', '#00BFA5', '#FFB300'],
      radius: 16,
      spacing: 8,
      screens: [BlueprintScreen(name: 'الرئيسية', purpose: 'يبدأ منها اللاعب')],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => appLanguage = 'ar');

  test('المايك يُكمل النص السابق ولا يمسحه', () {
    expect(mergeDictation('اكتب لعبة', 'عن برج'), 'اكتب لعبة عن برج');
    expect(mergeDictation('', 'عن برج'), 'عن برج');
    expect(mergeDictation('اكتب لعبة', ''), 'اكتب لعبة');
    expect(mergeDictation('اكتب لعبة ', ' عن برج '), 'اكتب لعبة عن برج');
  });

  test('أسباب البلاغ تتبع لغة الواجهة الحالية', () {
    appLanguage = 'ar';
    expect(reportReasons.first, 'محتوى مسيء أو غير لائق');
    appLanguage = 'en';
    expect(reportReasons.first, isNot('محتوى مسيء أو غير لائق'));
  });

  test('لا مستودع مطوّر افتراضيًا لأي مستخدم', () {
    expect(const GitHubConfig().workRepoEffective, '');
    expect(const GitHubConfig(repo: 'me/games').workRepoEffective,
        'me/games-work');
  });

  test('وقف المراجعة قبل البدء: لا طلب واحد يُصرف', () async {
    final fake = _Fake();
    var p = Project.create('برج', 'لعبة قصيرة عن برج.');
    p = p.withStage(const StageRun(
        deptId: 'code', status: StageStatus.done, output: 'void main() {}'));
    final out = await StudioEngine(fake)
        .runReview(p, _settings(), shouldStop: () => true);
    expect(fake.providerCalls, 0);
    expect(out.stages.firstWhere((s) => s.deptId == 'code').output,
        'void main() {}');
  });

  test('وقف المراجعة بعد الملاحظات: لا قسم يُعدَّل', () async {
    final fake = _Fake();
    var checks = 0;
    var p = Project.create('برج', 'لعبة قصيرة عن برج.');
    for (final d in ['design', 'code', 'art', 'audio', 'quality']) {
      p = p.withStage(
          StageRun(deptId: d, status: StageStatus.done, output: 'مخرج $d'));
    }
    await StudioEngine(fake).runReview(
        p,
        _settings().copyWith(assignment: {'quality': ProviderKind.openai}),
        shouldStop: () {
      checks++;
      return checks > 1; // الأول قبل الملاحظات، ثم وقف
    });
    expect(fake.providerCalls, 1, reason: 'طلب الملاحظات وحده');
  });

  testWidgets('البصمة المطفأة: لا زر بصمة في شاشة القفل', (tester) async {
    SharedPreferences.setMockInitialValues({
      'studio.lock.enabled': true,
      'studio.lock.biometric': false,
    });
    await tester.pumpWidget(MaterialApp(
      theme: studioTheme(),
      home: LockPage(next: const Text('داخل'), store: LockStore()),
    ));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.fingerprint_rounded), findsNothing);
    expect(find.text('البصمة'), findsNothing);
  });

  testWidgets('البصمة المفعّلة: زرها ظاهر', (tester) async {
    SharedPreferences.setMockInitialValues({
      'studio.lock.enabled': true,
      'studio.lock.biometric': true,
    });
    await tester.pumpWidget(MaterialApp(
      theme: studioTheme(),
      home: LockPage(next: const Text('داخل'), store: LockStore()),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(Icons.fingerprint_rounded), findsOneWidget);
  });

  testWidgets('رجوع أول مشروع بعد التهيئة يعود للرئيسية لا يخرج',
      (tester) async {
    final state = await _state();
    await tester.pumpWidget(_app(state, OnboardingPage()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'برج الأرقام');
    await tester.pumpAndSettle();
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byType(TextField).first, 'لعبة قصيرة: جولة ونقاط وترقية.');
    await tester.pumpAndSettle();
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.byType(ProjectPage), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ProjectPage), findsNothing);
    expect(find.byType(Shell), findsOneWidget);
  });

  testWidgets('المخطط المعتمد: لا زر «عدّل» كاذب، بل «إلغاء الاعتماد»',
      (tester) async {
    _phone(tester);
    var p = Project.create('برج الأرقام', 'لعبة قصيرة.')
        .withBlueprint(_bp(), approved: true);
    p = p.withStage(const StageRun(
        deptId: 'code', status: StageStatus.done, output: 'void main() {}'));
    final state = await _state(project: p);
    await tester.pumpWidget(_app(state, ProjectPage(project: p)));
    await tester.pumpAndSettle();
    expect(find.text('إلغاء الاعتماد'), findsOneWidget);
    expect(find.text('عدّل'), findsNothing);
    await tester.tap(find.text('إلغاء الاعتماد'));
    await tester.pumpAndSettle();
    expect(state.projects.first.blueprintApproved, isFalse);
    expect(find.text('اعتمد المخطط'), findsOneWidget);
  });

  testWidgets('«أعِد من البداية» يطلب تأكيدًا قبل المسح', (tester) async {
    _phone(tester);
    var p = Project.create('برج الأرقام', 'لعبة قصيرة.');
    p = p.withStage(const StageRun(
        deptId: 'code', status: StageStatus.done, output: 'void main() {}'));
    final state = await _state(project: p);
    await tester.pumpWidget(_app(state, ProjectPage(project: p)));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.restart_alt_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('تُمسح مخرجات الأقسام'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(state.projects.first.doneCount, 1, reason: 'الإلغاء لا يمسح');
    await tester.tap(find.byIcon(Icons.restart_alt_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'أعِد من البداية'));
    await tester.pumpAndSettle();
    expect(state.projects.first.doneCount, 0);
  });

  testWidgets('وقف مركز التشغيل لا يبدأ البناء بعده', (tester) async {
    _phone(tester);
    final p = Project.create('برج الأرقام', 'العب جولة واجمع نقاطًا.');
    final state = await _state(project: p);
    final fake = _Fake()..gate = Completer<void>();
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شغّل الكل'));
    await tester.pump();
    await tester.pump();
    expect(find.text('وقف'), findsOneWidget);
    await tester.tap(find.text('وقف'));
    await tester.pump();
    fake.gate!.complete();
    await tester.pumpAndSettle();
    expect(fake.providerCalls, 1);
    expect(fake.urls.any((u) => u.contains('/git/blobs')), isFalse,
        reason: 'لا كتابة على GitHub بعد الوقف');
    expect(find.text('توقّف التشغيل بطلبك، فلم يبدأ البناء.'), findsOneWidget);
  });

  testWidgets('«ابنِ فقط» يبني دون أي طلب مزوّد', (tester) async {
    _phone(tester);
    var p = Project.create('Tower', 'Play a round and climb higher.',
        lang: 'en');
    for (final d in ['design', 'art', 'audio', 'quality']) {
      p = p.withStage(
          StageRun(deptId: d, status: StageStatus.done, output: 'Output'));
    }
    p = p.withStage(const StageRun(
        deptId: 'code',
        status: StageStatus.done,
        output: '```dart\n'
            "import 'package:flutter/material.dart';\n"
            "import 'theme/app_theme.dart';\n"
            'void main() => runApp(MaterialApp('
            "theme: AppTheme.theme(), home: const Text('الرئيسية')));\n"
            '```'));
    // مخطط معتمد: مركز التشغيل لا يبني دونه (الدفعة ٣).
    p = p.withBlueprint(_bp(), approved: true);
    final state = await _state(project: p);
    final fake = _Fake();
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    expect(find.text('ابنِ فقط'), findsOneWidget);
    await tester.tap(find.text('ابنِ فقط'));
    await tester.pumpAndSettle();
    expect(fake.providerCalls, 0, reason: 'لا إعادة تشغيل أقسام');
    expect(fake.urls.any((u) => u.contains('/git/blobs')), isTrue,
        reason: 'البناء كتب على GitHub فعلًا');
  });

  testWidgets('حوار إضافة موديل يحفظ المدخلات عند خطأ التحقق',
      (tester) async {
    _phone(tester);
    final state = await _state();
    await tester.pumpWidget(_app(state, Scaffold(body: SafeArea(child: SettingsPage()))));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('أضف موديلًا').last, find.byType(ListView).first, const Offset(0, -300));
    await tester.tap(find.text('أضف موديلًا'));
    await tester.pumpAndSettle();
    expect(find.text('أضف موديلًا'), findsWidgets);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(fields.evaluate().length - 4), 'موديلي');
    await tester.tap(find.widgetWithText(FilledButton, 'أضف'));
    await tester.pumpAndSettle();
    // الحوار باقٍ، والسبب ظاهر، والاسم المكتوب لم يُمسح
    expect(find.text('الاسم ومعرّف الموديل مطلوبان.'), findsOneWidget);
    expect(find.text('موديلي'), findsOneWidget);
  });

  testWidgets('خانة مستودع الكود فارغة افتراضيًا لا مستودع المطوّر',
      (tester) async {
    _phone(tester);
    final state = await _state(settings: StudioSettings.defaults());
    await tester.pumpWidget(_app(state, Scaffold(body: SafeArea(child: SettingsPage()))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GitHub'));
    await tester.pumpAndSettle();
    expect(find.textContaining('mandoobai-dev'), findsNothing);
  });

  testWidgets('استرجاع الافتراضي يظهر عند تغيير مزوّد قسم ويعيد الافتراضي',
      (tester) async {
    _phone(tester);
    final settings = _settings().copyWith(
        assignment: {'design': ProviderKind.anthropic});
    final state = await _state(settings: settings);
    await tester.pumpWidget(_app(state, Scaffold(body: SafeArea(child: SettingsPage()))));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('أي مزوّد يخدم أي قسم').first, find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    // أول قائمة مزوّد (التصميم) تعرض Claude بدل الافتراضي ChatGPT
    await tester.tap(find.text('Claude').first);
    await tester.pumpAndSettle();
    expect(find.text('استرجاع الافتراضي'), findsOneWidget);
    await tester.tap(find.text('استرجاع الافتراضي'));
    await tester.pumpAndSettle();
    expect(find.text('ChatGPT'), findsWidgets);
  });

  testWidgets('سطر الخصوصية يتبدل مع اللغة ولا يبقى بالقديمة',
      (tester) async {
    final state = await _state();
    await tester.pumpWidget(_app(
        state,
        Scaffold(
            body: Builder(builder: (context) {
          AppScope.of(context);
          return Column(children: [PrivacyLine(), const Text('x')]);
        }))));
    await tester.pumpAndSettle();
    expect(find.textContaining('كل شيء يبقى على هاتفك'), findsOneWidget);
    await state
        .saveSettings(state.settings.copyWith(language: 'en'));
    await tester.pumpAndSettle();
    expect(find.textContaining('كل شيء يبقى على هاتفك'), findsNothing);
  });
}
