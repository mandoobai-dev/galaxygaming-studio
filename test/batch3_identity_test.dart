// الدفعة ٣: تعميق الهوية والتوليد — بذرة لكل إصلاح.
// لا نداء حقيقي لمزوّد ولا GitHub: نقل وهمي فقط.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/blueprint.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/flagship.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/l10n.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/theme.dart';
import 'package:game_studio/ui/run_center_page.dart';

Map<String, dynamic> _weakModel() => {
      'flagshipContent': true,
      'title': 'قفزة النجم',
      'heroName': 'نجم السريع',
      'heroKind': 'star',
      'difficulty': 3,
      'levelCount': 5,
      'soundPack': 'soft',
      'colors': {
        'skyTop': '#1E3A8A', 'skyBottom': '#3B82F6', 'ground': '#4B5563',
        'grass': '#10B981', 'hero': '#F59E0B', 'scarf': '#EF4444',
        'coin': '#FACC15', 'enemy': '#8B5CF6', 'gate': '#FFFFFF',
      },
      'levelNames': ['أ', 'ب', 'ج', 'د', 'هـ'],
    };

class _Fake implements Transport {
  _Fake(this.statusFor);
  final Map<String, int> statusFor;
  final List<String> urls = [];

  int _status(String url) {
    for (final e in statusFor.entries) {
      if (url.contains(e.key)) return e.value;
    }
    return 200;
  }

  @override
  Future<HttpResult> get(String u, Map<String, String> h) async =>
      HttpResult(_status(u), '{}');
  @override
  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      HttpResult(_status(u), '{}');
  @override
  Future<HttpResult> post(String u, Map<String, String> h, String b) async {
    urls.add(u);
    final s = _status(u);
    if (s != 200) {
      return HttpResult(s, '{"error":{"message":"provider error $s"}}');
    }
    return HttpResult(
        200,
        jsonEncode({
          'choices': [
            {
              'message': {'content': 'رد من ${Uri.parse(u).host}'}
            }
          ]
        }));
  }

  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async =>
      const HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async =>
      const HttpResult(200, '{}');
}

ProviderConfig _primary() => const ProviderConfig(
    kind: ProviderKind.custom,
    apiKey: 'test-key',
    model: 'groq-model',
    baseUrl: 'https://api.groq.com/openai/v1');

void main() {
  tearDown(() => appLanguage = 'ar');

  group('مطابقة كلمات كاملة', () {
    test('«نقطة» ليست قطاً و«بنية» ليست بنياً وshop ليست hop', () {
      final m = materializeFlagshipContent(_weakModel(),
          ideaHint: 'لعبة منصات: اجمع نقطة بعد نقطة، بنية المراحل بسيطة، '
              'وعصير برتقال في الخلفية، وطائرة ورقية بعيدة');
      expect(m['heroKind'], isNot('cat'));
      expect((m['colors'] as Map)['skyBottom'], isNot('#8B5E3C'));
      expect(
          flagshipIntent(
              isGame: true, idea: 'a shop game about running a store'),
          isFalse);
      expect(
          flagshipIntent(
              isGame: true, idea: 'لعبة آلية الحساب: آلية بسيطة لجمع النقاط'),
          isFalse);
    });

    test('الكلمة الكاملة بسوابقها ولواحقها تُقرأ: القط والقطة وcats', () {
      for (final hint in ['القط يجري', 'قطة صغيرة تقفز', 'cats running']) {
        final m = materializeFlagshipContent(_weakModel(), ideaHint: hint);
        expect(m['heroKind'], 'cat', reason: hint);
      }
      final brown = materializeFlagshipContent(_weakModel(),
          ideaHint: 'ألوان بنية دافئة');
      expect((brown['colors'] as Map)['skyTop'], '#2B1A12');
    });

    test('hardly ليست hard و«ليست صعبة» ليست صعبة', () {
      final a = materializeFlagshipContent(_weakModel(),
          ideaHint: 'a hardly difficult platformer, easy levels');
      expect(a['difficulty'], 2);
      final b = materializeFlagshipContent(_weakModel(),
          ideaHint: 'لعبة ليست صعبة، سهلة للأطفال');
      expect(b['difficulty'], 2);
    });
  });

  group('الإنقاذ يرى التوجيه والأسلوب وينقذ الاسم والعنوان', () {
    test('سمات في التوجيه وحده تفوز على قيم النموذج', () {
      var p = Project.create(
          'ساعي البريد الفضائي', 'لعبة منصات بلمسة واحدة في محطة فضائية');
      p = p.withDirection('code',
          'البطل روبوت، سبع مراحل، ألوان بنفسجية وسماوية، صعوبة فوق المتوسطة');
      final plan =
          planRepoFiles(jsonEncode(_weakModel()), p.repoSlug, project: p);
      expect(plan.ok, isTrue, reason: plan.error);
      final main = plan.files['games/${p.repoSlug}/lib/main.dart']!;
      expect(main, contains('heroKind: "robot"'));
      expect(main, contains('title: "ساعي البريد الفضائي"'));
      expect(main, isNot(contains('title: "قفزة النجم"')));
    });

    test('ورقة الأسلوب وحدها تنقذ الألوان', () {
      var p = Project.create('لعبة الغيوم', 'لعبة منصات بلمسة واحدة');
      p = p.withStyleSheet('الهوية بصرية: وردية وذهبية دافئة');
      final plan =
          planRepoFiles(jsonEncode(_weakModel()), p.repoSlug, project: p);
      expect(plan.ok, isTrue, reason: plan.error);
      final main = plan.files['games/${p.repoSlug}/lib/main.dart']!;
      expect(main, contains('0xFF4A1942')); // وردي داكن
    });

    test('اسم البطل والعنوان الصريحان في الفكرة يفوزان', () {
      final m = materializeFlagshipContent(_weakModel(),
          ideaHint: 'لعبة منصات اسمها حارس الفنار: قط صغير اسمه مشمش '
              'يحرس الفنار، خمس مراحل');
      expect(m['title'], 'حارس الفنار');
      expect(m['heroName'], 'مشمش');
      expect(m['heroKind'], 'cat');
    });

    test('بذرة إبراهيم الحرفية بعد الدفعة ٣', () {
      const output =
          '{"flagshipContent":true,"title":"ساعي البريد الفضائي",'
          '"heroName":"نجم السريع","heroKind":"star","difficulty":3,'
          '"levelCount":5,"soundPack":"soft","colors":{'
          '"skyTop":"#1E3A8A","skyBottom":"#3B82F6","ground":"#4B5563",'
          '"grass":"#10B981","hero":"#F59E0B","scarf":"#EF4444",'
          '"coin":"#FACC15","enemy":"#8B5CF6","gate":"#FFFFFF"},'
          '"levelNames":["المدخل الكوني","المنطقة النجمية","حافة السحابة",'
          '"المدى المظلم","بوابة النهاية"],'
          '"levelHints":["ابدأ بالقفز لتجاوز الحواجز"]}';
      const idea =
          'لعبة منصات بلمسة واحدة اسمها ساعي البريد الفضائي: روبوت صغير '
          'يجري وحده فوق جسور محطة فضائية، يقفز بلمستي فوق فجوات وأشعة '
          'ليزر وحرّاس آليين، يجمع رسائل مضيئة ويوصلها لبوابة النقل في '
          'نهاية كل مرحلة، سبع مراحل تزداد صعوبة، ألوان بنفسجية '
          'وسماوية، وصعوبة فوق المتوسطة';
      final parsed = parseFlagshipContent(output,
          ideaHint: 'ساعي البريد الفضائي $idea',
          seedHint: 'ساعي البريد الفضائي $idea',
          projectTitle: 'ساعي البريد الفضائي');
      expect(parsed.ok, isTrue, reason: '${parsed.issues}');
      final m = parsed.content!;
      expect(m['title'], 'ساعي البريد الفضائي');
      expect(m['heroKind'], 'robot');
      expect(m['difficulty'], 4);
      expect((m['levels'] as List).length, 7);
      expect((m['colors'] as Map)['skyTop'], '#2A0A4A');
      expect((m['colors'] as Map)['skyBottom'], '#00B4D8');
    });
  });

  group('بذرة المراحل من الفكرة', () {
    test('نفس الفكرة نفس المراحل ولو تغيّرت هوية النموذج', () {
      const idea = 'لعبة منصات: روبوت في محطة فضائية، سبع مراحل';
      final a = materializeFlagshipContent(_weakModel(),
          ideaHint: idea, seedHint: idea);
      final other = _weakModel()
        ..['title'] = 'عنوان آخر تماماً'
        ..['heroName'] = 'بطل آخر'
        ..['levelNames'] = ['س', 'ص', 'ع', 'غ', 'ف'];
      final b = materializeFlagshipContent(other,
          ideaHint: idea, seedHint: idea);
      expect(a['seed'], b['seed']);
      // الهندسة نفسها؛ أسماء المراحل من النموذج فتختلف باختلافه.
      String geometry(Map<String, dynamic> m) => jsonEncode([
            for (final l in m['levels'] as List)
              {
                'width': (l as Map)['width'],
                'platforms': l['platforms'],
                'coins': l['coins'],
                'spikes': l['spikes'],
                'enemies': l['enemies'],
              }
          ]);
      expect(geometry(a), geometry(b));
    });

    test('فكرة مختلفة مراحل مختلفة ولو نسخ النموذج الهوية نفسها', () {
      final a = materializeFlagshipContent(_weakModel(),
          ideaHint: 'روبوت في محطة فضائية', seedHint: 'روبوت في محطة فضائية');
      final b = materializeFlagshipContent(_weakModel(),
          ideaHint: 'قط على ساحل البحر', seedHint: 'قط على ساحل البحر');
      expect(a['seed'], isNot(b['seed']));
      expect(jsonEncode(a['levels']), isNot(jsonEncode(b['levels'])));
    });
  });

  group('هوية البرمجة تُحدَّث من الفن والصوت عند التركيب', () {
    test('ألوان الفن وحزمة صوت الصوت تفوزان على قيم البرمجة', () {
      var p = Project.create('لعبة الغيوم', 'لعبة منصات بلمسة واحدة');
      p = p.withStage(const StageRun(
          deptId: 'art',
          status: StageStatus.done,
          output: 'اللوحة: skyTop: #112233, skyBottom: #445566, '
              'ground: #778899, grass: #AABBCC, hero: #DDEEFF, '
              'scarf: #102030, coin: #FFD93B, enemy: #FF3355, '
              'gate: #FFE9A8'));
      p = p.withStage(const StageRun(
          deptId: 'audio',
          status: StageStatus.done,
          output: 'حزمة الصوت: arcade — مزاج حماسي'));
      final plan =
          planRepoFiles(jsonEncode(_weakModel()), p.repoSlug, project: p);
      expect(plan.ok, isTrue, reason: plan.error);
      final main = plan.files['games/${p.repoSlug}/lib/main.dart']!;
      expect(main, contains('0xFF112233'));
      expect(main, contains('soundPack: SoundPack.arcade'));
    });

    test('لون مسمّى في الفكرة يفوز حتى على ألوان الفن', () {
      var p = Project.create(
          'لعبة الغيوم', 'لعبة منصات بلمسة واحدة، ألوان بنفسجية');
      p = p.withStage(const StageRun(
          deptId: 'art',
          status: StageStatus.done,
          output: 'skyTop: #112233'));
      final plan =
          planRepoFiles(jsonEncode(_weakModel()), p.repoSlug, project: p);
      final main = plan.files['games/${p.repoSlug}/lib/main.dart']!;
      expect(main, contains('0xFF2A0A4A'));
      expect(main, isNot(contains('0xFF112233')));
    });
  });

  group('الاحتياطي عند 500/401/404', () {
    for (final status in [500, 401, 404]) {
      test('$status من المضبوط: يُجرَّب الاحتياطي وينجح', () async {
        final t = _Fake({'api.groq.com': status});
        final p = Project.create('Calc', 'A calculator', lang: 'en');
        final res = await completeWithFallback(t, _primary(), p, 'sys', 'user',
            wait: (_) async {});
        expect(res.text, contains('ovh.net'));
      });
    }

    test('الاحتياطي مطفأ باختيار المستخدم: 401 يرجع كما هو ولا يُجرَّب أحد',
        () async {
      final t = _Fake({'api.groq.com': 401});
      final p = Project.create('Calc', 'A calculator', lang: 'en')
          .withFallbackOn(false);
      await expectLater(
        completeWithFallback(t, _primary(), p, 'sys', 'user',
            wait: (_) async {}),
        throwsA(predicate((e) => e.toString().contains('المفتاح غير صحيح'))),
      );
      expect(t.urls.length, 1);
    });

    test('رمز داخل رقم أكبر لا يُقرأ خطأً: 1410 ليست 410', () {
      expect(providerCannotServe(ApiException('x', raw: 'HTTP 400 — 1410 tokens')),
          isFalse);
      expect(providerFailedForFallback(ApiException('x', raw: 'HTTP 500 — down')),
          isTrue);
      expect(providerFailedForFallback(ApiException('x', raw: 'HTTP 402 — pay')),
          isFalse);
    });
  });

  group('مطالبة الإصلاح ولغة المشروع', () {
    test('مطالبة إصلاح القالب وغير القالب تريان الفكرة', () {
      final game = Project.create(
          'ساعي البريد', 'لعبة منصات بلمسة واحدة: روبوت يوصل الرسائل');
      final prompt = codeRepairPrompt(game, '{"flagshipContent":true}', 'نقطة');
      expect(prompt, contains('روبوت يوصل الرسائل'));
      expect(prompt.length, lessThanOrEqualTo(codeRepairPromptMaxChars));
      final app = Project.create('حاسبة', 'آلة حاسبة علمية بذاكرة',
          type: ProjectType.app);
      final prompt2 = codeRepairPrompt(app, 'void main() {}', 'نقطة');
      expect(prompt2, contains('آلة حاسبة علمية بذاكرة'));
    });

    test('لغة المشروع من الفكرة لا من لغة الاستوديو', () {
      appLanguage = 'en';
      expect(Project.create('حاسبة', 'آلة حاسبة علمية').lang, 'ar');
      appLanguage = 'ar';
      expect(Project.create('Calc', 'A scientific calculator').lang, 'en');
    });
  });

  group('التجريبي بلا مفاتيح', () {
    test('هوية التجريبي من الفكرة لا «قفزة النجم» لكل فكرة', () {
      final p = Project.create('ساعي البريد الفضائي',
          'لعبة منصات بلمسة واحدة: روبوت صغير، سبع مراحل، ألوان بنفسجية وسماوية');
      final out = demoOutput(departmentById('code')!, p);
      final parsed = parseFlagshipContent(out);
      expect(parsed.ok, isTrue, reason: '${parsed.issues}');
      expect(parsed.content!['title'], 'ساعي البريد الفضائي');
      expect(parsed.content!['heroKind'], 'robot');
      expect((parsed.content!['levels'] as List).length, 7);
      expect(out, isNot(contains('قفزة النجم')));
    });

    test('التشغيل بلا مفتاح لا يستبدل مخرجاً حقيقياً', () async {
      var p = Project.create('لعبة', 'لعبة منصات بلمسة واحدة');
      p = p.withStage(const StageRun(
          deptId: 'code',
          status: StageStatus.done,
          output: 'مخرج حقيقي من مزوّد',
          demo: false));
      final out = await StudioEngine(_Fake({}))
          .run(p, StudioSettings.defaults(), only: 'code', force: true);
      final code = out.stages.firstWhere((s) => s.deptId == 'code');
      expect(code.output, 'مخرج حقيقي من مزوّد');
      expect(code.demo, isFalse);
    });

    test('المراجعة بلا مفتاح لا تستبدل مخرجاً حقيقياً', () async {
      var p = Project.create('لعبة', 'لعبة منصات بلمسة واحدة');
      p = p.withStage(const StageRun(
          deptId: 'code',
          status: StageStatus.done,
          output: 'مخرج حقيقي من مزوّد',
          demo: false));
      final out =
          await StudioEngine(_Fake({})).runReview(p, StudioSettings.defaults());
      final code = out.stages.firstWhere((s) => s.deptId == 'code');
      expect(code.output, 'مخرج حقيقي من مزوّد');
      expect(code.demo, isFalse);
    });
  });

  group('غير القالب: إنقاذ هوية أساسي', () {
    test('عنوان عام وlocale مخالفة ولون مسمّى تُنقذ', () {
      final p = Project.create('حاسبة النجوم', 'آلة حاسبة بألوان بنفسجية',
          type: ProjectType.app);
      const code = '```dart\n'
          "import 'package:flutter/material.dart';\n"
          'void main() => runApp(const MaterialApp(\n'
          "  title: 'Flutter Demo',\n"
          "  locale: Locale('en'),\n"
          '  home: Scaffold(body: Text("x")),\n'
          '));\n'
          'final theme = ThemeData(colorScheme: '
          'ColorScheme.fromSeed(seedColor: Colors.blue));\n'
          '```';
      final plan = planRepoFiles(code, p.repoSlug, project: p);
      expect(plan.ok, isTrue, reason: plan.error);
      final main = plan.files['games/${p.repoSlug}/lib/main.dart']!;
      expect(main, contains('حاسبة النجوم'));
      expect(main, isNot(contains('Flutter Demo')));
      expect(main, contains("locale: Locale('ar')"));
      expect(main, contains('seedColor: const Color(0xFF7C3AED)'));
    });

    test('عنوان خاص ولون غير مسمّى لا يُلمسان', () {
      final p = Project.create('حاسبة', 'آلة حاسبة علمية',
          type: ProjectType.app);
      const code = '```dart\n'
          "import 'package:flutter/material.dart';\n"
          'void main() => runApp(const MaterialApp(\n'
          "  title: 'حاسبتي الخاصة',\n"
          '  home: Scaffold(body: Text("x")),\n'
          '));\n'
          'final theme = ThemeData(colorScheme: '
          'ColorScheme.fromSeed(seedColor: Colors.teal));\n'
          '```';
      final plan = planRepoFiles(code, p.repoSlug, project: p);
      final main = plan.files['games/${p.repoSlug}/lib/main.dart']!;
      expect(main, contains('حاسبتي الخاصة'));
      expect(main, contains('seedColor: Colors.teal'));
    });
  });

  testWidgets('مركز التشغيل لا يبني دون اعتماد مخطط', (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    final base = StudioSettings.defaults();
    await state.saveSettings(base.copyWith(
      github: const GitHubConfig(
          token: 'test-token', repo: 'me/games'),
    ));
    var p = Project.create('برج الأرقام', 'العب جولة واجمع نقاطاً');
    p = p.withStage(const StageRun(
        deptId: 'code',
        status: StageStatus.done,
        output: '```dart\n'
            "import 'package:flutter/material.dart';\n"
            "void main() => runApp(const MaterialApp(home: Text('x')));\n"
            '```'));
    await state.upsertProject(p);
    final fake = _Fake({});
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        theme: studioTheme(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RunCenterPage(
              project: state.projects.first,
              transport: fake,
              poll: Duration.zero),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابنِ فقط'));
    await tester.pumpAndSettle();
    expect(find.textContaining('اقترح المخطط واعتمده'), findsOneWidget);
    expect(fake.urls.any((u) => u.contains('api.github.com')), isFalse,
        reason: 'لا كتابة على GitHub دون اعتماد مخطط');
  });

  test('مخطط معتمد يمر حاجز مركز التشغيل (فحص الحالة)', () {
    final p = Project.create('برج', 'لعبة برج').withBlueprint(
        Blueprint.fallbackFor('برج', 'لعبة', 'برج'),
        approved: true);
    expect(p.blueprintApproved, isTrue);
  });
}
