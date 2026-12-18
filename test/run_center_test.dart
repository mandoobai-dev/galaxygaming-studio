import 'dart:typed_data';
// مركز التشغيل: شاشة واحدة تشغّل الأقسام الخمسة وتبني الـAPK.
// الاختبارات هنا تشغّل الأزرار فعلًا بنقل وهمي — لا نداء حقيقي لمزوّد ولا GitHub.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/apk_to_phone.dart';
import 'package:game_studio/blueprint.dart';
import 'package:game_studio/l10n.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/theme.dart';
import 'package:game_studio/ui/home_page.dart';
import 'package:game_studio/ui/project_page.dart';
import 'package:game_studio/ui/run_center_page.dart';
import 'package:game_studio/ui/settings_page.dart';

/// نقل وهمي واحد يخدم المزوّدين وGitHub: يوجّه بالعنوان.
class _Fake implements Transport {
  _Fake();

  final bool github = true;

  /// مستودع العمل غير موجود، والتوكن ممنوع من إنشائه (403) — نفس ما صار عنده.
  bool repoMissing = false;
  int providerCalls = 0;
  final List<String> urls = [];
  final Map<String, String> replies = {};

  /// إذا انحطّ، أول طلب مزوّد ينتظره — عشان نجرّب زر الوقف أثناء التشغيل.
  Completer<void>? gate;

  /// رمز رد المزوّدين — 401 يجرّب بطاقة الفشل وسبب التوقف.
  int providerStatus = 200;

  /// جسم رسالة الخطأ — يجرّب إخفاء المفتاح قبل العرض.
  String providerErrorBody = '{"error":{"message":"bad key for this model"}}';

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
      // عنوان المستودع نفسه: لازم يتعرف قبل أي مفتاح أطول منه.
      if (url.endsWith('/repos/mandoobai-dev/galaxygaming-studio-work')) {
        if (repoMissing) {
          return const HttpResult(404, '{"message":"Not Found"}');
        }
        return const HttpResult(200, '{"private":true,"default_branch":"main"}');
      }
      // الاسم القديم غير الموجود — نفس ما كان محفوظًا في إعداداته.
      if (url.endsWith('/repos/mandoobai-dev/galaxygaming-work')) {
        return const HttpResult(404, '{"message":"Not Found"}');
      }
      if (url.endsWith('/user/repos')) {
        return const HttpResult(
            403, '{"message":"Resource not accessible by personal access token"}');
      }
      final k = _match(url);
      return HttpResult(200, k == null ? '{}' : replies[k]!);
    }
    providerCalls++;
    if (providerStatus != 200) {
      return HttpResult(providerStatus, providerErrorBody);
    }
    if (url.contains('anthropic')) {
      // قسم البرمجة لازم يرجّع بلوك dart، وإلا البناء يرفض ويقول السبب.
      return HttpResult(
          200,
          jsonEncode({
            'content': [
              {
                'type': 'text',
                'text': '\u0060\u0060\u0060dart\n'
                    'import \'package:flutter/material.dart\';\n'
                    'void main() => runApp(const MaterialApp(home: Text(\'x\')));\n'
                    '\u0060\u0060\u0060'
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
      String url, Map<String, String> headers, String body) async {
    urls.add('PUT $url');
    return _respond(url);
  }

  @override
  Future<HttpResult> patch(
      String url, Map<String, String> headers, String body) async {
    urls.add('PATCH $url');
    return _respond(url);
  }
}

_Fake _githubFake(String slug) {
  final f = _Fake();
  f.replies['/repos/mandoobai-dev/galaxygaming-studio-work/git/ref/heads/main'] =
      '{"object":{"sha":"parent1"}}';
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
        'html_url': 'https://github.com/mandoobai-dev/galaxygaming-studio-work/actions/runs/42',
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
    'html_url': 'https://github.com/mandoobai-dev/galaxygaming-studio-work/actions/runs/42',
    'created_at': '2026-12-15T08:00:00Z',
    'path': '.github/workflows/build-game-$slug.yml',
  });
  f.replies['/releases?per_page=50'] = jsonEncode([
    {
      'tag_name': 'game-$slug-7',
      'html_url':
          'https://github.com/mandoobai-dev/galaxygaming-studio-work/releases/tag/game-$slug-7',
      'assets': [
        {
          'name': 'app-release.apk',
          'browser_download_url':
              'https://github.com/mandoobai-dev/galaxygaming-studio-work/releases/download/game-$slug-7/app-release.apk',
          'size': 42000000,
        },
        {
          'name': 'app-release.aab',
          'browser_download_url':
              'https://github.com/mandoobai-dev/galaxygaming-studio-work/releases/download/game-$slug-7/app-release.aab',
          'size': 40000000,
        }
      ],
    }
  ]);
  f.replies['/releases/tags/'] = jsonEncode({
    'assets': [
      {
        'name': '$slug-7.apk',
        'browser_download_url':
            'https://github.com/mandoobai-dev/galaxygaming-studio-work/releases/download/game-$slug-7/$slug-7.apk',
        'size': 42000000,
      }
    ]
  });
  return f;
}

StudioSettings _settings({bool keys = true}) {
  final base = StudioSettings.defaults();
  return base.copyWith(
    providers: {
      for (final k in ProviderKind.values)
        k: ProviderConfig(
          kind: k,
          apiKey: keys ? 'sk-test-1234567890' : '',
          model: base.providerFor('design').model,
        ),
    },
    github: const GitHubConfig(
      token: 'gh-test-token',
      repo: 'mandoobai-dev/galaxygaming-studio',
    ),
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
              textDirection: appLanguage == 'en'
                  ? TextDirection.ltr
                  : TextDirection.rtl,
              child: child,
            ),
          );
        },
      ),
    );

/// شاشة تلفون طويلة: مركز التشغيل صفحة واحدة، ونبي كل عناصرها مبنية.
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<AppState> _state({StudioSettings? settings, Project? project}) async {
  SharedPreferences.setMockInitialValues({});
  final s = AppState(StudioStore());
  await s.load();
  await s.saveSettings(settings ?? _settings());
  // مخطط معتمد: مركز التشغيل لا يبني دونه (الدفعة ٣).
  final p = project ??
      Project.create('برج الأرقام', 'العب جولة، اجمع نقاط، ورقّي البرج.')
          .withBlueprint(
              Blueprint.fallbackFor('برج الأرقام', 'لعبة', 'برج'),
              approved: true);
  await s.upsertProject(p);
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final launched = <String>[];
  setUp(() {
    launched.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/url_launcher'),
            (call) async {
      launched.add('${call.method} ${call.arguments}');
      return true;
    });
  });

  tearDown(() {
    appLanguage = 'ar';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/url_launcher'), null);
  });

  testWidgets('الشاشة بالعربية: الفكرة، والأقسام الخمسة بحالتها وموديلها، والزر، والنتيجة',
      (tester) async {
    _phone(tester);
    final state = await _state();
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: _Fake(),
            poll: Duration.zero)));
    await tester.pumpAndSettle();

    expect(find.text('مركز التشغيل'), findsOneWidget);
    expect(find.text('الفكرة الحالية'), findsOneWidget);
    expect(find.text('برج الأرقام'), findsOneWidget);
    expect(find.text('العب جولة، اجمع نقاط، ورقّي البرج.'), findsOneWidget);
    expect(find.text('الأقسام الخمسة'), findsOneWidget);

    // الأقسام الخمسة بأسمائها
    for (final d in ['التصميم', 'البرمجة والتطوير', 'الشكل والهوية',
      'الصوت', 'الجودة والإنتاج والتسويق']) {
      expect(find.text(d), findsOneWidget, reason: d);
    }
    // الحالة الابتدائية: جاهز
    expect(find.text('جاهز'), findsNWidgets(5));
    // الموديل المستخدم لكل قسم ظاهر
    expect(find.textContaining('ChatGPT'), findsWidgets);
    expect(find.textContaining('Claude'), findsWidgets);
    // الزر الواحد والنتيجة
    expect(find.text('شغّل الكل'), findsOneWidget);
    expect(find.text('النتيجة'), findsOneWidget);
    expect(find.text('لم يُبنَ بعد — شغّل الكل ليظهر رابط الـAPK.'), findsOneWidget);
  });

  testWidgets('الشاشة بالإنجليزية: كل النصوص تتبدّل', (tester) async {
    _phone(tester);
    final state = await _state(settings: _settings().copyWith(language: 'en'));
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: _Fake(),
            poll: Duration.zero)));
    await tester.pumpAndSettle();

    expect(find.text('Run Center'), findsOneWidget);
    expect(find.text('Current idea'), findsOneWidget);
    expect(find.text('Run everything'), findsOneWidget);
    expect(find.text('Result'), findsOneWidget);
    expect(find.text('Ready'), findsNWidgets(5));
    expect(find.text('Design'), findsOneWidget);
    expect(find.text('Not built yet — run everything to get the APK link.'),
        findsOneWidget);
  });

  testWidgets('البناء ما بينعرض كأنه مراجعة جودة: السطر يقول مين راجع', (tester) async {
    _phone(tester);
    final state = await _state();
    final fake = _githubFake(state.projects.first.repoSlug);
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شغّل الكل'));
    await tester.pumpAndSettle();
    expect(find.text('تم بناء ملف APK. حمّل الملف وثبّته على جهازك لتجربته.'), findsOneWidget);
    expect(find.text('تم بناء ملف APK'), findsOneWidget);
    expect(
        find.text(
            'تم بناء ملف APK، والجودة كتبت مخرجها بلا جولة مراجعة على هذا الكود.'),
        findsOneWidget);
  });

  testWidgets('قسم فاشل: سبب التوقف يظهر برسالة المزوّد نفسها', (tester) async {
    _phone(tester);
    final state = await _state();
    final fake = _Fake()..providerStatus = 401;
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شغّل الكل'));
    await tester.pumpAndSettle();
    expect(find.text('سبب التوقف'), findsOneWidget);
    expect(find.textContaining('المفتاح غير صحيح'), findsOneWidget);
    expect(find.textContaining('bad key for this model'), findsOneWidget);
  });

  testWidgets('مفتاح المزوّد ما بينعرض في النص الأصلي بمركز التشغيل', (tester) async {
    _phone(tester);
    final state = await _state();
    final fake = _Fake()
      ..providerStatus = 401
      ..providerErrorBody =
          '{"error":{"message":"Incorrect API key provided: sk-test-1234567890"}}';
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شغّل الكل'));
    await tester.pumpAndSettle();
    expect(find.textContaining('sk-test-1234567890'), findsNothing);
    expect(find.textContaining('•••'), findsWidgets);
  });

  testWidgets('يفتح على آخر بناء منشور بلا إعادة تشغيل', (tester) async {
    _phone(tester);
    final state = await _state();
    final slug = state.projects.first.repoSlug;
    final fake = _githubFake(slug);
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    expect(fake.providerCalls, 0, reason: 'ما انصرف أي طلب مزوّد');
    expect(find.text('نزّل الـAPK على الهاتف'), findsOneWidget);
    expect(find.textContaining('app-release.apk'), findsOneWidget);
  });

  testWidgets('ملف بناء سابق: جودته غير مؤكدة، وما بتنسب له مراجعة الكود الحالي',
      (tester) async {
    _phone(tester);
    final state = await _state();
    final base = state.projects.first;
    // الكود الحالي مراجَع بجولة، لكن الملف المعروض من بناء سابق.
    final reviewed = base
        .withStage(const StageRun(
            deptId: 'code', status: StageStatus.done, output: 'void main() {}'))
        .withReview(ReviewRound(
          n: 3,
          at: DateTime.fromMillisecondsSinceEpoch(0),
          notes: const {'code': 'ملاحظة'},
          before: const {'code': 'void main() {}'},
          after: const {'code': 'void main() {}'},
        ));
    final fake = _githubFake(reviewed.repoSlug);
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: reviewed, transport: fake, poll: Duration.zero)));
    await tester.pumpAndSettle();
    expect(find.text('نزّل الـAPK على الهاتف'), findsOneWidget);
    expect(
        find.text(
            'هذا ملف بناء سابق — جودة هذا الملف غير مؤكدة، والكود الحالي قد يكون تغيّر بعده.'),
        findsOneWidget);
    expect(find.textContaining('راجعته في الجولة'), findsNothing);
  });

  testWidgets('ضغط قسم يفتحه في صفحة المشروع', (tester) async {
    _phone(tester);
    final state = await _state();
    final fake = _githubFake(state.projects.first.repoSlug);
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('التصميم'));
    await tester.pumpAndSettle();
    expect(find.byType(ProjectPage), findsOneWidget);
  });

  testWidgets('أثناء التشغيل: ضغط قسم ما بينقلك ولا بيوقف الجولة', (tester) async {
    _phone(tester);
    final state = await _state();
    final fake = _githubFake(state.projects.first.repoSlug)..gate = Completer<void>();
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شغّل الكل'));
    await tester.pump();
    await tester.tap(find.text('التصميم'));
    await tester.pump();
    expect(find.text('التشغيل جارٍ — تفاصيل الأقسام تنفتح بعد أن ينتهي.'),
        findsOneWidget);
    expect(find.byType(ProjectPage), findsNothing);
    fake.gate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('زر «شغّل الكل» يشغّل الأقسام الخمسة ويبني الـAPK ويعرض الرابط وزر التنزيل',
      (tester) async {
    _phone(tester);
    final state = await _state();
    final slug = state.projects.first.repoSlug;
    final fake = _githubFake(slug);
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('شغّل الكل'));
    await tester.pumpAndSettle();

    // الأقسام اشتغلت فعلًا: خمسة طلبات مزوّد، وخمسة «انتهى»
    // قسم الجودة افتراضيًّا بلا مزوّد جاهز، فمخرجه تجريبي بلا طلب شبكة.
    expect(fake.providerCalls, 4);
    expect(find.text('انتهى'), findsWidgets);
    // البناء مرّ على GitHub وانتهى برابط
    expect(fake.urls.any((u) => u.contains('/git/blobs')), isTrue);
    expect(find.text('تم بناء ملف APK. حمّل الملف وثبّته على جهازك لتجربته.'), findsOneWidget);
    expect(find.text('تم بناء ملف APK'), findsOneWidget);
    expect(
        find.text(
            'https://github.com/mandoobai-dev/galaxygaming-studio-work/releases/download/game-$slug-7/$slug-7.apk'),
        findsOneWidget);
    expect(find.text('نزّل الـAPK على الهاتف'), findsOneWidget);
    // المشروع انحفظ بحالاته
    final saved = state.projects.first;
    expect(saved.doneCount, 5);
  });

  testWidgets('زر التنزيل ينزّل الـAPK ويحفظه على الهاتف', (tester) async {
    _phone(tester);
    final state = await _state();
    final slug = state.projects.first.repoSlug;
    final fake = _githubFake(slug);
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شغّل الكل'));
    await tester.pumpAndSettle();

    // نستبدل الشبكة ومنتقي الملفات: الاختبار لا يلمس هاتفًا ولا GitHub.
    String? fetchedUrl;
    String? fetchedToken;
    String? savedName;
    var savedBytes = 0;
    apkDownloader = (url, token) {
      fetchedUrl = url;
      fetchedToken = token;
      return Stream.value(Uint8List.fromList(List<int>.filled(2048, 7)));
    };
    apkSaver = (name, data) async {
      savedName = name;
      savedBytes = 0;
      await for (final chunk in data) {
        savedBytes += chunk.length;
      }
      return '/storage/emulated/0/Download/$name';
    };
    addTearDown(() {
      apkDownloader = (url, token) => downloadStream(url, token: token);
      apkSaver = defaultApkSaver;
    });

    await tester.tap(find.text('نزّل الـAPK على الهاتف'));
    await tester.pumpAndSettle();

    expect(fetchedUrl!.contains('$slug-7.apk'), isTrue, reason: fetchedUrl);
    expect(fetchedToken, isNotNull);
    expect(savedName, '$slug-7.apk');
    expect(savedBytes, 2048);
    expect(
        find.textContaining('/storage/emulated/0/Download/$slug-7.apk'),
        findsOneWidget);
    // الرابط لم يُفتح في المتصفح: التنزيل صار داخل التطبيق.
    expect(launched.where((u) => u.contains('.apk')), isEmpty);
  });

  testWidgets('فشل تنزيل الـAPK يقول ذلك بلا حفظ', (tester) async {
    _phone(tester);
    final state = await _state();
    final slug = state.projects.first.repoSlug;
    final fake = _githubFake(slug);
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شغّل الكل'));
    await tester.pumpAndSettle();

    apkDownloader =
        (url, token) => Stream.error(StateError('download failed'));
    apkSaver = (name, data) async {
      // الحفظ الحقيقي يستهلك التدفق؛ فشله يعني لا ملف محفوظًا.
      await for (final _ in data) {}
      return '/x';
    };
    addTearDown(() {
      apkDownloader = (url, token) => downloadStream(url, token: token);
      apkSaver = defaultApkSaver;
    });

    await tester.tap(find.text('نزّل الـAPK على الهاتف'));
    await tester.pumpAndSettle();

    expect(find.text('تعذّر تنزيل ملف الـAPK. تحقّق من الاتصال ثم أعد المحاولة.'),
        findsOneWidget);
  });

  testWidgets('زر «صفحة الإصدار» وزر نسخ الرابط يعملان', (tester) async {
    _phone(tester);
    final state = await _state();
    final slug = state.projects.first.repoSlug;
    final fake = _githubFake(slug);
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شغّل الكل'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('صفحة الإصدار'));
    await tester.pumpAndSettle();
    expect(launched.any((l) => l.contains('/releases/tag/game-$slug-7')), isTrue,
        reason: launched.join(' | '));

    final copied = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add('${(call.arguments as Map)['text']}');
      }
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance
        .defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.tap(find.text('انسخ الرابط'));
    await tester.pumpAndSettle();
    expect(copied.any((c) => c.contains('$slug-7.apk')), isTrue);
  });

  testWidgets('زر الوقف يوقف قبل القسم التالي', (tester) async {
    _phone(tester);
    final state = await _state();
    final slug = state.projects.first.repoSlug;
    final fake = _githubFake(slug);
    fake.gate = Completer<void>();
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

    // أثناء التشغيل: زر الوقف ظاهر
    expect(find.text('وقف'), findsOneWidget);
    await tester.tap(find.text('وقف'));
    await tester.pump();
    expect(find.text('سيتوقّف بعد القسم الحالي…'), findsOneWidget);

    fake.gate!.complete();
    await tester.pumpAndSettle();

    // وقف قبل القسم الثاني: طلب مزوّد واحد فقط، وباقي الأقسام جاهزة
    expect(fake.providerCalls, 1);
    expect(find.text('جاهز'), findsNWidgets(4));
  });

  testWidgets('بلا توكن GitHub: البناء يوضّح ما ينقص بدل رابط مكسور', (tester) async {
    _phone(tester);
    final state = await _state(
        settings: _settings().copyWith(github: const GitHubConfig()));
    final slug = state.projects.first.repoSlug;
    final fake = _githubFake(slug);
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شغّل الكل'));
    await tester.pumpAndSettle();

    expect(
        find.text(
            'لا يوجد توكن أو مستودع — أدخلهما في «المفاتيح» ليُبنى الـAPK.'),
        findsOneWidget);
    expect(find.text('نزّل الـAPK على الهاتف'), findsNothing);
    expect(fake.urls.any((u) => u.contains('api.github.com')), isFalse);
  });

  testWidgets('زر «مركز التشغيل» في الرئيسية يفتح المركز على أحدث مشروع',
      (tester) async {
    _phone(tester);
    final state = await _state();
    await tester.pumpWidget(_app(
        state, const Scaffold(body: SafeArea(child: HomePage()))));
    await tester.pumpAndSettle();

    expect(find.text('مركز التشغيل'), findsOneWidget);
    await tester.tap(find.text('مركز التشغيل'));
    await tester.pumpAndSettle();

    expect(find.byType(RunCenterPage), findsOneWidget);
    expect(find.text('شغّل الكل'), findsOneWidget);
  });

  testWidgets('بلا مشاريع: زر المركز يوضّح أنه يحتاج مشروعًا', (tester) async {
    _phone(tester);
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    await tester.pumpWidget(_app(
        state, const Scaffold(body: SafeArea(child: HomePage()))));
    await tester.pumpAndSettle();

    await tester.tap(find.text('مركز التشغيل'));
    await tester.pumpAndSettle();
    expect(find.text('لا يوجد مشروع بعد — أنشئ مشروعًا أولًا.'), findsOneWidget);
    expect(find.byType(RunCenterPage), findsNothing);
  });

  testWidgets('اسم مستودع عمل غير موجود: يكتب على الاسم الصحيح ويقولها على الشاشة',
      (tester) async {
    _phone(tester);
    final base = _settings();
    final state = await _state(
        settings: base.copyWith(
            github: const GitHubConfig(
      token: 'gh-test-token',
      repo: 'mandoobai-dev/galaxygaming-studio',
      workRepo: 'mandoobai-dev/galaxygaming-work',
    )));
    final slug = state.projects.first.repoSlug;
    final fake = _githubFake(slug);
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('شغّل الكل'));
    await tester.pumpAndSettle();

    // الاسم الخطأ مذكور، والاسم الصحيح مذكور، والبناء مشي على الصحيح
    expect(find.textContaining('mandoobai-dev/galaxygaming-work'),
        findsWidgets);
    expect(
        find.textContaining('mandoobai-dev/galaxygaming-studio-work'),
        findsWidgets);
    expect(find.textContaining('غير موجود على GitHub'), findsOneWidget);
    expect(find.text('تم بناء ملف APK'), findsOneWidget);
  });

  testWidgets('403 على مستودع العمل: تعليمات واضحة وزر يفتح المفاتيح',
      (tester) async {
    _phone(tester);
    final state = await _state();
    final slug = state.projects.first.repoSlug;
    final fake = _githubFake(slug)..repoMissing = true;
    await tester.pumpWidget(_app(
        state,
        RunCenterPage(
            project: state.projects.first,
            transport: fake,
            poll: Duration.zero)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('شغّل الكل'));
    await tester.pumpAndSettle();

    // الأقسام انتهت فعلًا
    expect(find.text('انتهى'), findsNWidgets(5));
    // والرسالة تقول شنو يعمل: صلاحية التوكن، أو إنشاء المستودع يدويًّا
    expect(find.textContaining('403'), findsOneWidget);
    expect(find.textContaining('Administration: Read and write'), findsOneWidget);
    expect(find.textContaining('README'), findsOneWidget);
    // وواضح أن الفشل في البناء لا في الأقسام
    expect(
        find.text(
            'الأقسام الخمسة انتهت — الذي فشل هو بناء الـAPK، لا تشغيل الأقسام.'),
        findsOneWidget);
    // وزر يوصل إلى المفاتيح
    expect(find.text('افتح المفاتيح'), findsOneWidget);
    await tester.tap(find.text('افتح المفاتيح'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
  });
}
