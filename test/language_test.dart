// لغة واحدة للمشروع كله: إعداد محفوظ مع المشروع (`Project.lang`)،
// يأتي من فكرة المشروع وقت الإنشاء (الدفعة ٣)، ويقرأه كل قسم.
// لا استنتاج لكل قسم، ولا مخرجات بلغتين.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/l10n.dart';
import 'package:game_studio/model.dart';

Project _p(String title, String idea, {String? lang, String uiLang = 'auto'}) =>
    Project.create(title, idea, lang: lang).withUiLang(uiLang);

String _promptFor(Project p, String deptId) {
  final dept = departmentFor(p.type, deptId)!;
  return buildUserPrompt(dept, p, const []);
}

void main() {
  tearDown(() => appLanguage = 'ar');

  group('لغة واحدة محفوظة مع المشروع', () {
    test('فكرة إنجليزية في استوديو عربي: المشروع إنجليزي', () {
      appLanguage = 'ar';
      final p = Project.create('Calc', 'A calculator');
      expect(p.lang, 'en');
      final prompt = _promptFor(p, 'design');
      expect(prompt, contains('Write every part of your output in English only'));
      expect(prompt.contains('لغة هذا المشروع كلها عربية واحدة'), isFalse);
    });

    test('فكرة عربية في استوديو إنجليزي: المشروع عربي', () {
      appLanguage = 'en';
      final p = Project.create('آلة حاسبة', 'آلة حاسبة علمية');
      expect(p.lang, 'ar');
      expect(_promptFor(p, 'design'),
          contains('لغة هذا المشروع كلها عربية واحدة'));
    });

    test('تبديل لغة المشروع يغيّر كل الأقسام مرة واحدة', () {
      appLanguage = 'ar';
      final p = Project.create('Calc', 'A calculator').withLang('en');
      for (final id in ['design', 'code', 'art', 'audio', 'quality']) {
        final prompt = _promptFor(p, id);
        expect(prompt,
            contains('Write every part of your output in English only'),
            reason: id);
        expect(prompt.contains('لغة هذا المشروع كلها عربية'), isFalse,
            reason: id);
      }
    });

    test('لا لغتين: النص ينهى عن الفقرة الثانية والقائمة بلغتين', () {
      appLanguage = 'ar';
      final prompt =
          _promptFor(Project.create('حاسبة', 'آلة حاسبة علمية'), 'quality');
      expect(prompt, contains('ولا فقرة بلغة ثانية'));
      expect(prompt, contains('ولا قائمة متجر بلغتين'));
      expect(prompt, contains('ولا عنوان إنجليزي مع وصف عربي'));
    });

    test('البيان المشترك يتبع لغة المشروع', () {
      expect(Project.create('Calc', 'A calculator', lang: 'ar')
          .manifest
          .promptBlock('design', arabic: true), contains('عربية'));
      expect(Project.create('Calc', 'A calculator', lang: 'en')
          .manifest
          .promptBlock('design', arabic: false), contains('English'));
    });

    test('اللغة تُحفظ مع المشروع وتعود بعد الحفظ', () {
      final p = Project.create('Calc', 'A calculator', lang: 'en');
      final back = Project.fromJson(
          jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
      expect(back.lang, 'en');
      expect(back.outputLang, 'en');
    });

    test('مشروع قديم بلا حقل اللغة: تُشتق مرة واحدة من نص الطلب', () {
      final p = Project.create('آلة حاسبة', 'آلة حاسبة علمية').withLang('');
      expect(p.outputLang, 'ar');
      expect(Project.create('Calc', 'A calculator').withLang('').outputLang, 'en');
    });

    test('الأقسام اللي ما بتكتب واجهة ما بتاخذ سطر لغة الواجهة', () {
      for (final id in ['design', 'audio']) {
        final prompt = _promptFor(_p('Calc', 'A calculator', lang: 'en'), id);
        expect(prompt.contains('واجهة التطبيق الناتج'), isFalse, reason: id);
      }
    });

    test('البرمجة والفن والجودة بياخذوا سطر لغة الواجهة', () {
      for (final id in ['code', 'art', 'quality']) {
        expect(_promptFor(_p('Calc', 'A calculator', lang: 'en'), id),
            contains('واجهة التطبيق الناتج'),
            reason: id);
      }
    });

    test('مطالبة مراجعة الجودة بلغة المشروع', () {
      appLanguage = 'ar';
      final prompt =
          reviewNotesPrompt(Project.create('حاسبة', 'آلة حاسبة علمية'));
      expect(prompt, contains('لغة هذا المشروع كلها عربية واحدة'));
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
