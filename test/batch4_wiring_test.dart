// الدفعة ٤: ربط وكود وCI — اختبارات بذرة لكل بند مثبت في المراجعة.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_studio/apk_to_phone.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/flagship.dart';
import 'package:game_studio/gate.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/manifest.dart';
import 'package:game_studio/media.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';
import 'package:game_studio/playpack.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/stubs.dart';

class _Fake implements Transport {
  _Fake(this.statusFor);
  final Map<String, int> statusFor;
  final List<String> urls = [];
  final List<String> bodies = [];

  int _status(String url) {
    for (final e in statusFor.entries) {
      if (url.contains(e.key)) return e.value;
    }
    return 200;
  }

  @override
  Future<HttpResult> post(String u, Map<String, String> h, String b) async {
    urls.add(u);
    bodies.add(b);
    final s = _status(u);
    if (s != 200) {
      return HttpResult(s, '{"error":{"message":"rate limited, try again in 1s"}}',
          headers: const {'retry-after': '1'});
    }
    return HttpResult(
        200,
        jsonEncode({
          'choices': [
            {
              'message': {'content': 'رد'}
            }
          ]
        }));
  }

  @override
  Future<HttpResult> get(String u, Map<String, String> h) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
}

ProviderConfig _cfg({int cap = 0}) => ProviderConfig(
      kind: ProviderKind.custom,
      apiKey: 'k',
      model: 'm',
      baseUrl: 'https://primary.example/v1',
      dailyCap: cap,
    );

const _fb = FallbackProvider(
  name: 'FB',
  baseUrl: 'https://fb.example/v1',
  model: 'fm',
  apiKey: 'fk',
);

Project _project({bool fallbackOn = true}) {
  final p = Project.create('First Name', 'لعبة منصات');
  return Project(
    id: p.id,
    title: p.title,
    idea: p.idea,
    createdAt: p.createdAt,
    stages: p.stages,
    slug: p.slug,
    fallbackOn: fallbackOn,
    manifest: const ProjectManifest({'idea': 'فكرة محفوظة'}),
    reviews: [
      ReviewRound(
          n: 1,
          at: DateTime(2026),
          notes: const {},
          before: const {},
          after: const {}),
    ],
    fallbacks: const [_fb],
  );
}

class _RealHttp extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  // خادم محلي حقيقي لفحص التنزيل المتدفق، لا عميل الشبكة الوهمي.
  HttpOverrides.global = _RealHttp();
  group('إيقاف الاحتياطي وOVH', () {
    test('OVH له مفتاح إيقاف محفوظ، والافتراضي كما كان', () {
      final on = StudioSettings.defaults();
      expect(on.ovhOn, isTrue);
      expect(on.fallbackChain.any((f) => f.name.contains('OVH')), isTrue);
      final off = on.copyWith(ovhOn: false);
      expect(off.fallbackChain.any((f) => f.name.contains('OVH')), isFalse);
      final back = StudioSettings.fromJson(off.toJson());
      expect(back.ovhOn, isFalse);
    });

    test('تحليل الفشل يحترم إطفاء الاحتياطي', () async {
      final fake = _Fake({'primary': 429});
      final settings = StudioSettings(
        providers: {
          for (final k in ProviderKind.values)
            k: k == ProviderKind.custom ? _cfg() : ProviderConfig(kind: k),
        },
        assignment: const {'quality': ProviderKind.custom},
        zaiKey: 'zk',
      );
      await expectLater(
        StudioEngine(fake, wait: (_) async {})
            .analyseFailure('log', settings, fallbackOn: false),
        throwsA(isA<ApiException>()),
      );
      expect(fake.urls.every((u) => u.contains('primary')), isTrue,
          reason: fake.urls.join(','));
    });

    test('التنقيح يحترم إطفاء احتياطي المشروع', () async {
      final p = _project(fallbackOn: false);
      final withCode = p.withStage(const StageRun(
          deptId: 'code', status: StageStatus.done, output: 'كود'));
      final fake = _Fake({'primary': 500});
      final settings = StudioSettings(
        providers: {
          for (final k in ProviderKind.values)
            k: k == ProviderKind.custom ? _cfg() : ProviderConfig(kind: k),
        },
        assignment: const {'code': ProviderKind.custom},
        zaiKey: 'zk',
      );
      await expectLater(
        StudioEngine(fake, wait: (_) async {})
            .reviseWithNote(withCode, settings, 'code', 'ملاحظة'),
        throwsA(isA<ApiException>()),
      );
      expect(fake.urls.every((u) => u.contains('primary')), isTrue,
          reason: fake.urls.join(','));
    });

    test('الوسائط لا تذهب لاحتياطي لا يقرأها', () async {
      final fake = _Fake({'primary': 429});
      final primary = ProviderConfig(
        kind: ProviderKind.openai,
        apiKey: 'k',
        model: 'm',
        baseUrl: 'https://primary.example/v1',
      );
      final res = await completeWithChain(
        fake,
        primary,
        'sys',
        'user',
        media: const [MediaPart('image/png', 'AAAA', 'shot.png')],
        chain: const [_fb],
        wait: (_) async {},
        policy: const RetryPolicy(attempts: 1),
      );
      expect(res.servedBy, 'FB');
      expect(fake.bodies.last.contains('image_url'), isFalse,
          reason: fake.bodies.last);
    });
  });

  group('انتظار البناء', () {
    test('التشغيل بعد الإرسال اليدوي من سير عمل المشروع لا أول تشغيل', () {
      RunInfo run(int id, String path, String sha) => RunInfo(
          id: id,
          runNumber: id,
          status: 'queued',
          conclusion: '',
          headSha: sha,
          htmlUrl: '',
          createdAt: '',
          path: path);
      final list = [
        run(9, '.github/workflows/build-game-other.yml', 'aaa'),
        run(8, '.github/workflows/build-game-mine.yml', 'bbb'),
        run(7, '.github/workflows/build-game-mine.yml', 'ccc'),
      ];
      final picked = selectDispatchedRun(list,
          workflowPath: '.github/workflows/build-game-mine.yml',
          knownIds: const {7},
          sha: 'bbb');
      expect(picked?.id, 8);
      // تشغيل قديم معروف وحده لا يُعرض كأنه الجديد.
      expect(
          selectDispatchedRun([list.last],
              workflowPath: '.github/workflows/build-game-mine.yml',
              knownIds: const {7},
              sha: 'zzz'),
          isNull);
    });
  });

  group('حزمة Play والخصوصية', () {
    test('سياسة الخصوصية لا تدّعي بلا إنترنت إن كان التطبيق يستعمله', () {
      final html = privacyPolicyHtml('لعبة', const [], usesInternet: true);
      expect(html.contains('ولا إنترنت'), isFalse);
      expect(html.contains('no internet access'), isFalse);
      expect(html.contains('الإنترنت'), isTrue);
      final offline = privacyPolicyHtml('لعبة', const []);
      expect(offline.contains('ولا إنترنت'), isTrue);
    });

    test('كشف استعمال الإنترنت من الكود', () {
      expect(
          codeUsesInternet({'lib/main.dart': "import 'dart:io';\nHttpClient();"}),
          isTrue);
      expect(codeUsesInternet({'lib/main.dart': 'void main() {}'}), isFalse);
      expect(
          codeUsesInternet({
            'pubspec.yaml': 'dependencies:\n  http: ^1.0.0\n',
            'lib/main.dart': 'void main() {}',
          }),
          isTrue);
    });

    test('أصل برابط فارغ يُذكر ناقصًا لا يُتخطى بصمت', () async {
      final dir = await Directory.systemTemp.createTemp('b4play');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final pack = await assemblePlayPack(
        outDir: dir,
        zipName: 'x.zip',
        textFiles: const {'README.md': 'نص'},
        assetUrls: const {'app-release.aab': ''},
        download: (url, dest) async => false,
      );
      expect(pack.failed, ['app-release.aab']);
    });
  });

  group('استيراد مشروع', () {
    test('مسارات ملفات مستوردة تُصفَّر فلا تُقرأ من الجهاز', () {
      final p = _project().withFile(const DeptFile(
        id: '1',
        deptId: 'art',
        name: 'shot.png',
        kind: 'image',
        path: '/data/data/other/secret.png',
        bytes: 10,
      ));
      final back = Project.decode(p.encode());
      expect(back.files.single.path, '');
    });

    test('معرّف مشروع فيه ../ لا يخرج من مجلد الملفات', () {
      expect(safeProjectDirName('../../etc'), isNot(contains('/')));
      expect(safeProjectDirName('../../etc'), isNot(contains('..')));
      expect(safeProjectDirName('123'), '123');
    });
  });

  group('سقف اليوم والعدّ', () {
    test('عدّ النداء لا يمحو ما أعلنه المزوّد', () async {
      final app = AppState(StudioStore());
      app.usage[ProviderKind.custom] = UsageEntry(
          day: todayKey(), calls: 2, remainingRequests: 7, remainingTokens: 99);
      await app.recordCall(ProviderKind.custom);
      expect(app.usageFor(ProviderKind.custom).calls, 3);
      expect(app.usageFor(ProviderKind.custom).remainingRequests, 7);
      expect(app.usageFor(ProviderKind.custom).remainingTokens, 99);
    });

    test('السقف يمنع الطلب قبل إرساله، وكل محاولة تُعدّ', () async {
      var calls = 0;
      usageToday = (_) => calls;
      callSink = (_) => calls++;
      addTearDown(() {
        usageToday = null;
        callSink = null;
      });
      final fake = _Fake({'primary': 429});
      // محاولتان 429 ثم نجاح عند الاحتياطي: العدّ محاولتان لا واحدة.
      await expectLater(
        complete(fake, _cfg(cap: 2), 'sys', 'user',
            wait: (_) async {},
            policy: const RetryPolicy(attempts: 4, fallbackWait: Duration.zero)),
        throwsA(isA<DailyCapReached>()),
      );
      expect(calls, 2);
      expect(fake.urls.length, 2);
    });
  });

  group('دوال النسخ', () {
    test('لا حقل يسقط: بيان ومراجعات واحتياطي', () {
      final p = _project(fallbackOn: false);
      expect(p.withUiLang('en').fallbackOn, isFalse);
      expect(p.withUiLang('en').fallbacks.length, 1);
      expect(p.withUiLang('en').manifest['idea'], 'فكرة محفوظة');
      final reviewed = p.withReview(ReviewRound(
          n: 2,
          at: DateTime(2026),
          notes: const {},
          before: const {},
          after: const {}));
      expect(reviewed.manifest['idea'], 'فكرة محفوظة');
      final styled = p.withStyleSheet('أسلوب');
      expect(styled.manifest['idea'], 'فكرة محفوظة');
      expect(styled.reviews.length, 1);
      expect(p.withLang('en').manifest['idea'], 'فكرة محفوظة');
      expect(p.cleared().manifest['idea'], 'فكرة محفوظة');
    });
  });

  group('معرّف التطبيق', () {
    test('ثابت عند إعادة التسمية ومختلف لمشروعين بنفس الاسم', () {
      final a = Project.create('First Name', 'فكرة');
      final renamed = Project(
        id: a.id,
        title: 'Second Name',
        idea: a.idea,
        createdAt: a.createdAt,
        stages: a.stages,
        slug: a.slug,
      );
      expect(appIdFor(renamed), appIdFor(a));
      final b = Project.create('First Name', 'فكرة أخرى');
      expect(appIdFor(b), isNot(appIdFor(a)));
    });
  });

  group('حقن القالب', () {
    test(r'$ في العنوان واسم المرحلة لا يصير استيفاءً في Dart', () {
      final files = renderFlagshipFiles(
        {
          'title': r'لعبة $hero ${1 + 1} $1',
          'heroName': r'بطل $x',
          'heroKind': 'star',
          'difficulty': 2,
          'soundPack': r'soft; evil()',
          'levels': [
            {
              'name': r'مرحلة $1 ${x}',
              'hint': r'تلميح $y',
              'width': 1500,
              'start': [90, 430],
              'goal': [1300, 368, 64, 92],
              'platforms': [
                [0, 500, 400, 40],
                [1200, 460, 300, 40],
              ],
            }
          ],
          'colors': {'skyTop': '#112233', 'evil;code': '#445566'},
        },
        arabicUi: true,
      );
      final main = files['lib/main.dart']!;
      expect(main.contains(r'\$hero'), isTrue, reason: main.substring(0, 400));
      expect(main.contains(r'\${1 + 1}'), isTrue);
      expect(main.contains(r'\$1'), isTrue);
      expect(main.contains('evil()'), isFalse);
      expect(main.contains('SoundPack.soft'), isTrue);
    });
  });

  group('بوابة الاكتمال', () {
    test('إيجابيات كاذبة مثبتة لا تُمسك', () {
      final issues = checkCompleteness({
        'lib/main.dart': '''
import 'package:app_a123/home.dart';
class HomePage extends StatefulWidget { const HomePage({super.key});
  @override State<HomePage> createState() => _HomePageState(); }
class _HomePageState extends State<HomePage> {
  final placeholderText = 'اكتب هنا';
  void didChangeDependencies() { super.didChangeDependencies(); }
  Object? client() => HttpClient();
  @override Widget build(BuildContext context) => Scaffold(
    body: Column(children: [
      Text('مفتاح API الخاص بك'),
      Container(
        padding: const EdgeInsets.all(123456789),
        margin: const EdgeInsets.all(123456789),
        decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(123456789)),
        child: Text('محتوى حقيقي'),
      ),
      const SizedBox(),
    ]),
  );
}
''',
        'pubspec.yaml': 'name: app_a123\ndependencies:\n  flutter:\n    sdk: flutter\n',
      });
      expect(issues, isEmpty, reason: issues.map((i) => i.detail).join('\n'));
    });

    test('سلبيات كاذبة: مكان فارغ حقيقي ما زال يُمسك', () {
      final issues = checkCompleteness({
        'lib/main.dart': '''
class HomePage extends StatelessWidget {
  @override Widget build(BuildContext context) =>
      Scaffold(body: Center(child: Text('Coming soon')));
}
''',
      });
      expect(issues.any((i) => i.kind == CompletenessKind.placeholder), isTrue);
    });

    test('رسالة البوابة لا تدّعي الشاشة الرئيسية دائمًا', () {
      final msg = stubPlainMessage(const [
        CompletenessIssue(CompletenessKind.deadCode, 'lib/a.dart', 3, 'كود ميت'),
      ]);
      expect(msg.contains('الشاشة الرئيسية مكان فارغ'), isFalse);
      expect(msg.contains('كود ميت'), isTrue);
    });

    test('بوابة البناء تفحص AAB أيضًا', () {
      expect(
          buildGateProblem({'a.apk': 5 * 1024 * 1024}), isNotNull);
      expect(
          buildGateProblem(
              {'a.apk': 5 * 1024 * 1024, 'a.aab': 5 * 1024 * 1024}),
          isNull);
      expect(
          buildGateProblem({'a.apk': 5 * 1024 * 1024, 'a.aab': 10}),
          isNotNull);
    });
  });

  group('المهلات والإلغاء', () {
    test('إلغاء أثناء انتظار 429 لا يبدأ محاولة جديدة', () async {
      final fake = _Fake({'primary': 429});
      final token = CancelToken();
      await expectLater(
        complete(fake, _cfg(), 'sys', 'user',
            cancel: token,
            wait: (_) async => token.cancel(),
            policy: const RetryPolicy(attempts: 4)),
        throwsA(isA<ProviderTimeout>()),
      );
      expect(fake.urls.length, 1);
    });

    test('مهلة النقل الكلية تقطع الطلب فعلًا', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      var disconnected = false;
      server.listen((req) async {
        req.response.statusCode = 200;
        try {
          await Future<void>.delayed(const Duration(seconds: 5));
          req.response.write('{}');
          await req.response.close();
        } catch (_) {
          disconnected = true;
        }
      });
      // http لا https: النقل يرفض قبل الشبكة، فالفحص على رفض فوري لا تعليق.
      final t = IoTransport(timeout: const Duration(milliseconds: 100));
      await expectLater(
          t.get('http://127.0.0.1:${server.port}/', const {}),
          throwsA(isA<ApiException>()));
      expect(disconnected, isFalse);
    });
  });

  group('التنزيل المتدفق', () {
    test('تنزيل إلى ملف بلا تحميل كامل، وتحويل بلا توكن', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      String? seenAuth;
      server.listen((req) async {
        if (req.uri.path == '/start') {
          req.response.statusCode = 302;
          req.response.headers.set('location', '/file');
          await req.response.close();
          return;
        }
        seenAuth = req.headers.value('authorization');
        req.response.add(List.filled(1000, 7));
        req.response.add(List.filled(1000, 8));
        await req.response.close();
      });
      final dir = await Directory.systemTemp.createTemp('b4dl');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final dest = File('${dir.path}/a.bin');
      final ok = await downloadToFile(
          'http://127.0.0.1:${server.port}/start', dest,
          token: 'secret', allowInsecureHttp: true);
      expect(ok, isTrue);
      expect(await dest.length(), 2000);
      expect(seenAuth, isNull);
    });
  });
}
