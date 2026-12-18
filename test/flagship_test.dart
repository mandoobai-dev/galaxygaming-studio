// دمج قالب «قفزة النجم»: كشف نية المنصات يفعّل القالب، وغير المنصات
// لا يفعّله، والمحتوى المستحيل يُرفض ويُصلح، والمحتوى الصالح ينتج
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
      final p = _project('لعبة منصات بلمسة واحدة: بطل يجري ويقفز فوق الأشواك ويجمع العملات');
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

  group('مدقق المحتوى', () {
    test('محتوى مستحيل يُرفض قبل البناء ويُصلح', () {
      final content =
          jsonDecode(flagshipDemoContent(arabicUi: true)) as Map<String, dynamic>;
      final level = (content['levels'] as List).first as Map<String, dynamic>;
      level['platforms'] = [
        [0, 460, 300, 80],
        [1100, 460, 400, 80], // فجوة ٨٠٠ > قدرة القفزة
      ];
      final rejected = parseFlagshipContent(jsonEncode(content));
      expect(rejected.ok, isFalse);
      expect(rejected.issues.join(' '), contains('غير قابلة للوصول'));

      // خطة البناء نفسها ترفض: لا ملفات تصل GitHub.
      final p = _project('لعبة منصات بلمسة واحدة');
      final plan = planRepoFiles(jsonEncode(content), p.repoSlug, project: p);
      expect(plan.ok, isFalse);
      expect(plan.files, isEmpty);
      expect(plan.error, contains('غير قابلة للوصول'));

      // ملاحظة الإصلاح نقطة واحدة وتطلب JSON كاملاً.
      final note = flagshipRepairNote(rejected.issues);
      expect(note, contains('flagshipContent'));

      // بعد الإصلاح يمر المحتوى نفسه.
      level['platforms'] = [
        [0, 460, 520, 80],
        [620, 460, 380, 80],
        [1120, 460, 380, 80],
      ];
      expect(parseFlagshipContent(jsonEncode(content)).ok, isTrue);
    });

    test('مدىات الحقول والصوت والألوان تُفرض', () {
      final content =
          jsonDecode(flagshipDemoContent(arabicUi: true)) as Map<String, dynamic>;
      content['difficulty'] = 9;
      content['soundPack'] = 'loud';
      content['colors'] = {'skyTop': 'blue', 'bogus': '#112233'};
      final parsed = parseFlagshipContent(jsonEncode(content));
      expect(parsed.ok, isFalse);
      expect(parsed.issues.length, greaterThanOrEqualTo(3));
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
      expect(plan.files.keys, contains('$base/lib/storage/app_store_stub.dart'));
      expect(plan.files.keys, contains('$base/test/flagship_test.dart'));
      expect(plan.files['$base/lib/main.dart'], contains('GameContent'));
      expect(plan.files['$base/lib/main.dart'], contains('TextDirection.rtl'));
      final issues = checkCompleteness(plan.files,
          arabicUi: true, persistenceRequired: true);
      expect(issues, isEmpty,
          reason: issues.map((i) => '${i.kind} ${i.where} ${i.detail}').join('\n'));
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
      expect(main, contains('Star Leap'));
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
  });
}
