// دمج قالب «قفزة النجم»: كشف نية المنصات يفعّل القالب، وغير المنصات
// لا يفعّله، والهوية من الأقسام وهندسة المراحل توليد إجرائي مضمون،
// والمحتوى الصالح ينتج
// ملفات مشروع كاملة تمر بوابة الجودة.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/flagship.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/stubs.dart';

Project _project(String idea, {ProjectType type = ProjectType.game}) =>
    Project.create('لعبة اختبار', idea, type: type);

void main() {
  group('كشف نية المنصات', () {
    test('فكرة منصات بلمسة واحدة تفعّل القالب', () {
      final p = _project(
          'لعبة منصات بلمسة واحدة: بطل يجري ويقفز فوق الأشواك ويجمع العملات');
      expect(flagshipForProject(p), isTrue);
      final prompt = buildUserPrompt(departmentById('code')!, p, const []);
      expect(prompt, contains('flagshipContent'));
      expect(prompt, contains('لا تكتب أي كود Dart'));
      expect(prompt, isNot(contains('### lib/main.dart')));
    });

    test('فكرة إنجليزية one-touch platformer تفعّل القالب', () {
      final p = Project.create('Star Runner',
          'A one-touch platformer: tap to jump over spikes and collect coins');
      expect(flagshipForProject(p), isTrue);
    });

    test('فكرة غير منصات لا تفعّل القالب ولا يتغير سلوكها', () {
      final p = _project('لعبة ذاكرة بطاقات للأطفال بصور حيوانات');
      expect(flagshipForProject(p), isFalse);
      final prompt = buildUserPrompt(departmentById('code')!, p, const []);
      expect(prompt, contains('### lib/main.dart'));
      expect(prompt, isNot(contains('flagshipContent')));
    });

    test('تطبيق منصات تعليمية لا يفعّل قالب لعبة', () {
      final p = _project('تطبيق منصات تعليمية للقفز بين الدروس',
          type: ProjectType.app);
      expect(flagshipForProject(p), isFalse);
    });

    test('الأقسام الأخرى تعبّئ خاناتها من المحتوى فقط', () {
      final p = _project('لعبة منصات بلمسة واحدة فوق الغيوم');
      final art = buildUserPrompt(departmentById('art')!, p, const []);
      expect(art, contains('skyTop'));
      final audio = buildUserPrompt(departmentById('audio')!, p, const []);
      expect(audio, contains('none/soft/arcade'));
    });
  });

  group('توليد المراحل الإجرائي', () {
    test('هندسة مستحيلة من النموذج تُستبدل بمراحل مضمونة', () {
      // بذرة «حارس الفنار» على هاتف إبراهيم: حرّاس خارج مسار دوريتهم،
      // نابض خارج الحدود، سرعة منشار خارج المدى — رُفضت بعد ٤ محاولات.
      // الآن الأقسام تكتب الهوية والمحرك يولّد الهندسة، فلا رفض أصلاً.
      final content = <String, dynamic>{
        'flagshipContent': true,
        'title': 'حارس الفنار',
        'heroName': 'القط الصغير',
        'difficulty': 3,
        'soundPack': 'soft',
        'levels': [
          {
            'name': 'الخطوة الأولى',
            'width': 1500,
            'start': [90, 430],
            'goal': [1360, 368, 64, 92],
            'platforms': [
              [0, 460, 300, 80],
              [1100, 460, 400, 80],
            ],
            'enemies': [
              [200, 460, 600, 700, 55],
            ],
          },
          {
            'name': 'الساحل',
            'width': 1500,
            'start': [90, 430],
            'goal': [1360, 368, 64, 92],
            'platforms': [
              [0, 460, 1500, 80],
            ],
            'springs': [
              [9999, 9999],
            ],
            'saws': [
              [700, 404, 80, 2.5, 0],
            ],
          },
        ],
      };
      final parsed = parseFlagshipContent(jsonEncode(content));
      expect(parsed.ok, isTrue, reason: parsed.issues.join('\n'));
      final levels = parsed.content!['levels'] as List;
      expect(
          levels.map((l) => (l as Map)['name']), ['الخطوة الأولى', 'الساحل']);
      // خطة البناء نفسها تمر: مشروع قائم يكمل دون إعادة أقسامه.
      final p = _project('لعبة منصات بلمسة واحدة: قط يحرس فناراً');
      final plan = planRepoFiles(jsonEncode(content), p.repoSlug, project: p);
      expect(plan.ok, isTrue, reason: plan.error);
    });

    test('بذور وصعوبات متعددة كلها تمر المدقق', () {
      for (var seed = 1; seed <= 30; seed++) {
        for (var difficulty = 1; difficulty <= 5; difficulty++) {
          final content = materializeFlagshipContent({
            'flagshipContent': true,
            'title': 'لعبة $seed',
            'heroName': 'بطل',
            'difficulty': difficulty,
            'levelCount': 6,
            'seed': seed * 7919,
            'levelNames': ['أ', 'ب', 'ج', 'د', 'هـ', 'و'],
          });
          expect(validateFlagshipContent(content), isEmpty,
              reason: 'seed=$seed difficulty=$difficulty');
        }
      }
    });

    test('هوية عربية وإنجليزية، وقيم خارج المدى تُقيَّد لا تُرفض', () {
      final ar = parseFlagshipContent(jsonEncode({
        'flagshipContent': true,
        'title': 'حارس الفنار',
        'heroName': 'القط الصغير',
        'difficulty': 3,
        'levelCount': 5,
        'soundPack': 'arcade',
        'levelNames': [
          'الخطوة الأولى',
          'الساحل',
          'سلم الفنار',
          'الغرفة المظلمة',
          'القمة'
        ],
      }));
      expect(ar.ok, isTrue, reason: ar.issues.join('\n'));
      expect((ar.content!['levels'] as List).length, 5);

      final en = parseFlagshipContent(
          jsonEncode({
            'flagshipContent': true,
            'title': 'Lighthouse Cat',
            'heroName': 'Pip',
            'difficulty': 9,
            'soundPack': 'loud',
            'levelCount': 5,
            'colors': {'skyTop': '#112244', 'bogus': '#000000'},
            'levelNames': [
              'First Step',
              'The Shore',
              'Ladder',
              'Dark Room',
              'The Top'
            ],
          }),
          arabic: false);
      expect(en.ok, isTrue, reason: en.issues.join('\n'));
      expect(en.content!['difficulty'], 5);
      expect(en.content!['soundPack'], 'soft');
      expect((en.content!['colors'] as Map).keys, ['skyTop']);
    });

    test('فكرة مختلفة مراحل مختلفة، ونفس الهوية نفس المراحل', () {
      Map<String, dynamic> identity(String title) => {
            'flagshipContent': true,
            'title': title,
            'heroName': 'بطل',
            'difficulty': 2,
            'levelCount': 5,
            'levelNames': ['أ', 'ب', 'ج', 'د', 'هـ'],
          };
      final a = jsonEncode(
          materializeFlagshipContent(identity('حارس الفنار'))['levels']);
      final b = jsonEncode(
          materializeFlagshipContent(identity('نجم الغيوم'))['levels']);
      final a2 = jsonEncode(
          materializeFlagshipContent(identity('حارس الفنار'))['levels']);
      expect(a, isNot(b));
      expect(a, a2);
    });
  });

  group('محتوى صالح ينتج مشروعاً كاملاً', () {
    test('ملفات كاملة تمر بوابة الجودة مع الحفظ وRTL', () {
      final p = _project('لعبة منصات بلمسة واحدة: نجم صغير يقفز بين الغيوم');
      final plan = planRepoFiles(
          flagshipDemoContent(arabicUi: true), p.repoSlug,
          project: p);
      expect(plan.ok, isTrue, reason: plan.error);
      final base = 'games/${p.repoSlug}';
      expect(plan.files.keys, contains('$base/lib/main.dart'));
      expect(plan.files.keys, contains('$base/lib/storage/app_store.dart'));
      expect(plan.files.keys, contains('$base/lib/storage/app_store_io.dart'));
      expect(
          plan.files.keys, contains('$base/lib/storage/app_store_stub.dart'));
      expect(plan.files.keys, contains('$base/test/flagship_test.dart'));
      expect(plan.files['$base/lib/main.dart'], contains('GameContent'));
      expect(plan.files['$base/lib/main.dart'], contains('TextDirection.rtl'));
      final issues = checkCompleteness(plan.files,
          arabicUi: true, persistenceRequired: true);
      expect(issues, isEmpty,
          reason:
              issues.map((i) => '${i.kind} ${i.where} ${i.detail}').join('\n'));
    });

    test('محتوى إنجليزي ينتج واجهة LTR', () {
      final p = Project.create(
          'Star Runner', 'A one-touch platformer over the clouds',
          lang: 'en');
      final plan = planRepoFiles(
          flagshipDemoContent(arabicUi: false), p.repoSlug,
          project: p);
      expect(plan.ok, isTrue, reason: plan.error);
      final main = plan.files['games/${p.repoSlug}/lib/main.dart']!;
      expect(main, contains('const bool kArabicUi = false;'));
      // العنوان العام Star Leap يُنقذ بعنوان المشروع (الدفعة ٣).
      expect(main, contains('Star Runner'));
    });

    test('pubspec اللعبة المولّدة يحمل flutter_test لفحص القالب', () {
      // بذرة خطأ studio-78 على هاتف إبراهيم: flutter test رفض العمل
      // لأن pubspec اللعبة المولّدة بلا اعتماد flutter_test.
      final p = _project('لعبة منصات بلمسة واحدة: نجم يقفز بين الغيوم');
      final plan = planRepoFiles(
          flagshipDemoContent(arabicUi: true), p.repoSlug,
          project: p);
      final pubspec = plan.files['games/${p.repoSlug}/pubspec.yaml']!;
      expect(pubspec, contains('dev_dependencies:'));
      expect(pubspec, contains('flutter_test:'));
      expect(pubspec, contains('sdk: flutter'));
      // pubspec كتبه النموذج بلا الاعتماد يُستكمل، والموجود لا يتكرر.
      const modelPubspec = 'name: x\n'
          'dependencies:\n  flutter:\n    sdk: flutter\n'
          'flutter:\n  uses-material-design: true\n';
      final fixed = ensureFlutterTestDependency(modelPubspec);
      expect(fixed, contains('dev_dependencies:\n  flutter_test:'));
      expect(ensureFlutterTestDependency(fixed), fixed);
      const withDev = 'name: x\ndev_dependencies:\n  test: ^1.0.0\n';
      expect(ensureFlutterTestDependency(withDev),
          contains('dev_dependencies:\n  flutter_test:'));
    });

    test('سير عمل اللعبة يشغّل فحص القالب حاجباً قبل البناء', () {
      final wf = gameWorkflow('star-runner');
      expect(wf, contains('flutter test test/flagship_test.dart'));
      expect(wf.indexOf('flagship_test.dart'),
          lessThan(wf.indexOf('Build release APK')));
    });

    test('بلا مفتاح: مخرج البرمجة التجريبي محتوى قالب صالح', () {
      final p = _project('لعبة منصات بلمسة واحدة');
      final out = demoOutput(departmentById('code')!, p);
      expect(parseFlagshipContent(out).ok, isTrue);
    });

    test('إصلاح الكود في مشروع منصات يطلب JSON لا Dart', () {
      final p = _project('لعبة منصات بلمسة واحدة');
      final prompt = codeRepairPrompt(
          p, flagshipDemoContent(arabicUi: true), 'فجوة أكبر من ١٧٠');
      expect(prompt, contains('flagshipContent'));
      expect(prompt.length, lessThanOrEqualTo(codeRepairPromptMaxChars));
    });

    test('هويتان مختلفتان تخرجان لعبتين مختلفتين مظهراً ومراحل', () {
      Map<String, dynamic> identity(String title, String hero, int diff,
              int count, List<String> names) =>
          {
            'flagshipContent': true,
            'title': title,
            'heroName': hero,
            'difficulty': diff,
            'levelCount': count,
            'soundPack': 'soft',
            'levelNames': names,
          };
      final cat = materializeFlagshipContent(identity(
          'حارس الفنار', 'القط الصغير', 3, 6,
          ['الميناء', 'الساحل', 'سلم الفنار', 'الغرفة', 'العاصفة', 'القمة']));
      final robot = materializeFlagshipContent(identity(
          'ساعي البريد الفضائي', 'الروبوت ساعي', 4, 7,
          ['محطة الإطلاق', 'جسر الليزر', 'الكويكبات', 'برج الاتصالات',
           'المفاعل', 'بوابة النقل', 'المدار الأخير']));
      expect(cat['heroKind'], 'cat');
      expect(robot['heroKind'], 'robot');
      expect(cat['seed'], isNot(robot['seed']));
      expect((cat['levels'] as List).length, 6);
      expect((robot['levels'] as List).length, 7);
      expect(cat['colors'], isNot(robot['colors']));
      expect(jsonEncode(cat['levels']), isNot(jsonEncode(robot['levels'])));
      final catMain = renderFlagshipFiles(cat, arabicUi: true)['lib/main.dart']!;
      final robotMain =
          renderFlagshipFiles(robot, arabicUi: true)['lib/main.dart']!;
      expect(catMain, contains("heroKind: \"cat\""));
      expect(robotMain, contains("heroKind: \"robot\""));
      expect(catMain, isNot(robotMain));
    });

    test('نسخ هوية المثال لا يمر: ألوان وأسماء مشتقة من الفكرة', () {
      final copied = materializeFlagshipContent({
        'flagshipContent': true,
        'title': 'ساعي البريد الفضائي',
        'heroName': 'الروبوت ساعي',
        'difficulty': 2,
        'levelCount': 5,
        'soundPack': 'soft',
        'colors': {
          'skyTop': '#1B2A5E', 'skyBottom': '#4A3A8C', 'ground': '#3D2C63',
          'grass': '#37C978', 'hero': '#FFC94D', 'scarf': '#E5484D',
          'coin': '#FFD93B', 'enemy': '#7C5CD6', 'gate': '#FFE9A8',
        },
        'levelNames': ['الخطوة الأولى', 'الساحل', 'سلم الفنار',
            'الغرفة المظلمة', 'القمة'],
      });
      expect((copied['colors'] as Map)['skyTop'], isNot('#1B2A5E'));
      final names = [
        for (final l in copied['levels'] as List) (l as Map)['name']
      ];
      expect(names, isNot(contains('سلم الفنار')));
      expect(copied['heroKind'], 'robot');
    });

    test('تعليمات القالب بلا هوية مثال جاهزة للنسخ', () {
      final instruction = flagshipCodeInstruction(arabicUi: true);
      expect(instruction, isNot(contains('سلم الفنار')));
      expect(instruction, isNot(contains('#1B2A5E')));
      expect(instruction, contains('heroKind'));
    });
    test('موديل ضعيف: الفكرة تنقذ البطل والعدد والصعوبة والأسماء', () {
      final weak = {
        'flagshipContent': true,
        'title': 'ساعي البريد الفضائي',
        'heroName': 'ساعي البريد',
        'difficulty': 3,
        'levelCount': 6,
        'soundPack': 'soft',
        'levelNames': ['المرحلة الأولى', 'المرحلة الثانية', 'المرحلة الثالثة',
            'المرحلة الرابعة', 'المرحلة الخامسة', 'المرحلة السادسة'],
      };
      final m = materializeFlagshipContent(weak,
          ideaHint:
              'لعبة منصات: روبوت صغير في محطة فضائية، سبع مراحل، صعوبة فوق المتوسطة');
      expect(m['heroKind'], 'robot');
      expect(m['difficulty'], 4);
      expect((m['levels'] as List).length, 7);
      final names = [for (final l in m['levels'] as List) (l as Map)['name']];
      expect(names, isNot(contains('المرحلة الأولى')));
      final main = renderFlagshipFiles(m, arabicUi: true)['lib/main.dart']!;
      expect(main, contains('heroKind: "robot"'));
      expect(main, contains('_drawWorldMotif'));
      expect(validateFlagshipContent(m), isEmpty);
    });

    test('بذرة إبراهيم الحرفية: سمات الفكرة تفوز على قيم النموذج', () {
      // مخرجات قسم البرمجة كما لصقها إبراهيم من studio-86 حرفياً،
      // وفكرته: روبوت، سبع مراحل، بنفسجية وسماوية، فوق المتوسطة.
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
          ideaHint: 'ساعي البريد الفضائي $idea');
      expect(parsed.ok, isTrue, reason: '${parsed.issues}');
      final m = parsed.content!;
      expect(m['heroKind'], 'robot');
      expect(m['difficulty'], 4);
      expect((m['levels'] as List).length, 7);
      final colors = m['colors'] as Map;
      expect(colors['skyTop'], '#2A0A4A'); // بنفسجي داكن
      expect(colors['skyBottom'], '#00B4D8'); // سماوي
      final names = [for (final l in m['levels'] as List) (l as Map)['name']];
      expect(names, isNot(contains('المرحلة 6')));
      expect(names, isNot(contains('المرحلة 7')));
      final main = renderFlagshipFiles(m, arabicUi: true)['lib/main.dart']!;
      expect(main, contains('heroKind: "robot"'));
      expect(validateFlagshipContent(m), isEmpty);
    });

    test('اسم مرحلة طويل لا يفيض بالشريط العلوي (فيض ١٣ بكسل)', () {
      // العقد يسمح باسم مرحلة حتى ٤٠ محرفاً؛ الشريط العلوي بعرض ثابت
      // كان يفيض يميناً باسم طويل فيسقط اختبار اللعبة المولدة ويوقف
      // البناء. الاسم الآن يُختصر بنقاط داخل مساحة متمددة.
      const longName = 'محطة البريد الفضائي عند بوابة النجوم';
      const output = '{"flagshipContent":true,"title":"ساعي البريد الفضائي",'
          '"heroName":"روبوت البريد","heroKind":"robot","difficulty":4,'
          '"levelCount":7,"soundPack":"soft","colors":{'
          '"skyTop":"#2A0A4A","skyBottom":"#00B4D8","ground":"#3B2A5E",'
          '"grass":"#22D3EE","hero":"#C0C8D8","scarf":"#00B4D8",'
          '"coin":"#FACC15","enemy":"#8B5CF6","gate":"#FFFFFF"},'
          '"levelNames":["$longName","جسر الرسائل المضيئة فوق محطة النقل",'
          '"برج الهوائيات العالي عند حافة المجرة","$longName ٢",'
          '"ممر الليزر الأحمر بين أبراج المحطة","$longName ٣",'
          '"بوابة النقل الأخيرة إلى قلب المجرة"],'
          '"levelHints":["اقفز فوق الفجوات"]}';
      final parsed = parseFlagshipContent(output);
      expect(parsed.ok, isTrue, reason: '${parsed.issues}');
      for (final arabic in const [true, false]) {
        final files = renderFlagshipFiles(parsed.content!, arabicUi: arabic);
        final main = files['lib/main.dart']!;
        expect(main, contains(longName));
        expect(main, contains('overflow: TextOverflow.ellipsis'));
        expect(main, contains('maxLines: 1'));
        final generatedTest = files['test/flagship_test.dart']!;
        expect(generatedTest, contains('Size(320, 640)'));
        expect(generatedTest, contains('Size(800, 360)'));
      }
    });

    test('فكرة إنجليزية بروح ملك اللصوص: منصات و3 مراحل بالضبط', () {
      // برومبت إبراهيم الإنجليزي: لص صغير وقفز جدران ومناشير وأشواك
      // وليزر ومنصات متحركة وذهب وكنز، بثلاث مراحل بالضبط. اختبار
      // اللعبة المولدة أعطى 7 ناجحة و1 فاشلة بالفيض: ٤ عقد + ٣ بوت.
      const idea = 'A one-touch puzzle platformer in the spirit of King '
          'of Thieves: a tiny thief wall-jumps past sawblades, spikes, '
          'lasers and moving platforms to steal gold and reach the '
          'treasure, exactly 3 levels';
      final p = Project.create('Midnight Thief', idea);
      expect(flagshipForProject(p), isTrue);
      const longName = 'The Sawblade Treasury of the Midnight Thief';
      const output = '{"flagshipContent":true,'
          '"title":"The Midnight Thief and the Golden Treasury",'
          '"heroName":"Tiny Thief","heroKind":"fox","difficulty":4,'
          '"levelCount":5,"soundPack":"arcade","colors":{'
          '"skyTop":"#14102E","skyBottom":"#3B2A5E","ground":"#2A2140",'
          '"grass":"#F5C542","hero":"#2E2A3A","scarf":"#C0392B",'
          '"coin":"#FACC15","enemy":"#7C5CD6","gate":"#FFE9A8"},'
          '"levelNames":["$longName","Laser Vault of the Silent '
          'Sawblades","$longName"],'
          '"levelHints":["Wall-jump past the sawblades"]}';
      final parsed = parseFlagshipContent(output, ideaHint: idea);
      expect(parsed.ok, isTrue, reason: '${parsed.issues}');
      final m = parsed.content!;
      expect((m['levels'] as List).length, 3);
      final files = renderFlagshipFiles(m, arabicUi: false);
      expect(files['lib/main.dart'],
          contains('overflow: TextOverflow.ellipsis'));
      expect(validateFlagshipContent(m), isEmpty);
    });
  });
}