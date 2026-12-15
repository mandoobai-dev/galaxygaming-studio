// اللغة مفصولة: تقرير الأقسام يتبع **لغة الطلب** لا لغة واجهة الاستوديو،
// وواجهة التطبيق الناتج تتبع الطلب أيضًا. الاختبار يقرأ الطلب الفعلي
// اللي بينبعث للمزوّد.
import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/l10n.dart';
import 'package:game_studio/model.dart';

Project _p(String title, String idea, {String uiLang = 'auto'}) =>
    Project.create(title, idea).withUiLang(uiLang);

String _promptFor(Project p, String deptId) {
  final dept = departmentFor(p.type, deptId)!;
  return buildUserPrompt(dept, p, const []);
}

void main() {
  tearDown(() => appLanguage = 'ar');

  group('لغة التقرير تتبع لغة الطلب', () {
    test('طلب إنجليزي + استوديو عربي: التقرير إنجليزي', () {
      appLanguage = 'ar';
      final prompt = _promptFor(_p('Calc', 'A calculator'), 'design');
      expect(prompt, contains('Write this report in English.'));
      expect(prompt.contains('اكتب هذا التقرير بالعربية'), isFalse);
    });

    test('طلب عربي + استوديو إنجليزي: التقرير عربي', () {
      appLanguage = 'en';
      final prompt = _promptFor(_p('آلة حاسبة', 'آلة حاسبة علمية للطلاب'), 'design');
      expect(prompt, contains('اكتب هذا التقرير بالعربية الفصحى'));
      expect(prompt.contains('Write this report in English.'), isFalse);
    });

    test('مطالبة القسم ما بتفرض لغة ثابتة من عندها', () {
      final dept = departmentFor(ProjectType.game, 'design')!;
      expect(dept.systemPrompt.contains('اكتب بالعربية'), isFalse);
    });
  });

  group('لغة واجهة التطبيق تتبع الطلب', () {
    test('فكرة عربية + استوديو إنجليزي: الواجهة عربية والتقرير عربي', () {
      appLanguage = 'en';
      final prompt = _promptFor(_p('آلة حاسبة', 'آلة حاسبة علمية للطلاب'), 'code');
      expect(prompt, contains('اكتب هذا التقرير بالعربية الفصحى'));
      expect(prompt, contains('واجهة التطبيق الناتج وكل نص يراه مستخدمه: بالعربية'));
    });

    test('فكرة إنجليزية + استوديو عربي: الواجهة إنجليزية والتقرير إنجليزي', () {
      appLanguage = 'ar';
      final prompt = _promptFor(_p('Calc', 'A scientific calculator'), 'code');
      expect(prompt, contains('Write this report in English.'));
      expect(prompt, contains('واجهة التطبيق الناتج وكل نص يراه مستخدمه: بالإنجليزية'));
    });

    test('اختيار صريح بيغلب نص الفكرة', () {
      final p = _p('Calc', 'آلة حاسبة علمية', uiLang: 'en');
      expect(p.arabicUi, isFalse);
      expect(p.uiLangCode, 'en');
      expect(_promptFor(p, 'code'), contains('بالإنجليزية'));
    });

    test('الاختيار الصريح بالعربي بيغلب فكرة إنجليزية', () {
      final p = _p('Calc', 'A calculator', uiLang: 'ar');
      expect(p.arabicUi, isTrue);
      expect(_promptFor(p, 'code'), contains('بالعربية'));
    });

    test('الأقسام اللي ما بتكتب واجهة ما بتاخذ سطر لغة الواجهة', () {
      for (final id in ['design', 'audio']) {
        final prompt = _promptFor(_p('Calc', 'A calculator'), id);
        expect(prompt.contains('واجهة التطبيق الناتج'), isFalse, reason: id);
      }
    });

    test('البرمجة والفن والجودة بياخذوا سطر لغة الواجهة', () {
      for (final id in ['code', 'art', 'quality']) {
        expect(_promptFor(_p('Calc', 'A calculator'), id),
            contains('واجهة التطبيق الناتج'),
            reason: id);
      }
    });

    test('مطالبة مراجعة الجودة فيها السطرين', () {
      appLanguage = 'en';
      final prompt = reviewNotesPrompt(_p('آلة حاسبة', 'آلة حاسبة علمية'));
      expect(prompt, contains('اكتب هذا التقرير بالعربية الفصحى'));
      expect(prompt, contains('بالعربية'));
    });
  });

  group('الافتراضي', () {
    test('مشروع جديد: auto، واللغة من نص الفكرة', () {
      expect(Project.create('Calc', 'A calculator').uiLang, 'auto');
      expect(Project.create('Calc', 'A calculator').arabicUi, isFalse);
      expect(Project.create('آلة', 'آلة حاسبة').arabicUi, isTrue);
    });

    test('عنوان عربي وفكرة إنجليزية: عربية، لأن العنوان جزء من الطلب', () {
      expect(Project.create('آلة حاسبة', 'A calculator').arabicUi, isTrue);
    });
  });

  group('حالة الجودة بعد البناء', () {
    Project withCode(String code) => Project.create('Calc', 'A calculator')
        .withStage(StageRun(
            deptId: 'code', status: StageStatus.done, output: code))
        .withStage(const StageRun(
            deptId: 'quality', status: StageStatus.done, output: 'خطة'));

    Project withReview(Project p, String seen) => p.withReview(ReviewRound(
          n: 1,
          at: DateTime.fromMillisecondsSinceEpoch(0),
          notes: const {'code': 'ملاحظة'},
          before: const {'code': 'قديم'},
          after: {'code': seen},
        ));

    test('الجودة ما اشتغلت: البناء ليس دليل جودة', () {
      final p = Project.create('Calc', 'A calculator').withStage(StageRun(
          deptId: 'code', status: StageStatus.done, output: 'void main() {}'));
      final line = qualityStateLine(p);
      expect(line, contains('لم تراجعه'));
      expect(line, contains('تم بناء ملف APK'));
    });

    test('جولة على كود قديم ما بتنحسب لهذا البناء', () {
      final p = withReview(withCode('void main() {}'), 'void main() { old }');
      expect(qualityStateLine(p), contains('بلا جولة مراجعة على هذا الكود'));
    });

    test('جولة على نفس الكود بتنحسب', () {
      final p = withReview(withCode('void main() {}'), 'void main() {}');
      final line = qualityStateLine(p);
      expect(line, contains('راجعته في الجولة 1'));
      expect(line.contains('بلا جولة مراجعة'), isFalse);
    });

    test('قسم الجودة فاشل: ما في مراجعة', () {
      final p = Project.create('Calc', 'A calculator')
          .withStage(const StageRun(
              deptId: 'quality', status: StageStatus.failed, error: 'فشل'));
      expect(qualityStateLine(p), contains('قسم الجودة فشل'));
    });

    test('الجودة قيد التشغيل: بتقال بصراحة', () {
      final p = Project.create('Calc', 'A calculator').withStage(
          const StageRun(deptId: 'quality', status: StageStatus.running));
      expect(qualityStateLine(p), contains('قيد التشغيل'));
    });
  });
}
