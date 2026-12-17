// القاعدة: الموديل يكتب على واجهة أُعطيت له، لا على واجهة خمّنها.
import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/blueprint.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/stubs.dart';

const _pubspec = '''
name: studio_game
dependencies:
  flutter:
    sdk: flutter
''';

void main() {
  test('استيراد حزمة ليست في pubspec يُمسك قبل البناء', () {
    final issues = checkCompleteness({
      'pubspec.yaml': _pubspec,
      'lib/main.dart': "import 'package:flutter/material.dart';\nimport 'package:path/path.dart';\nvoid main() {}",
    });
    final unknown = issues.where((i) => i.kind == CompletenessKind.unknownImport).toList();
    expect(unknown, hasLength(1));
    expect(unknown.first.detail, contains('path'));
    expect(unknown.first.file, 'lib/main.dart');
  });

  test('flutter وdart مسموحان بلا ملاحظة', () {
    final issues = checkCompleteness({
      'pubspec.yaml': _pubspec,
      'lib/main.dart': "import 'dart:math';\nimport 'package:flutter/material.dart';\nvoid main() {}",
    });
    expect(issues.where((i) => i.kind == CompletenessKind.unknownImport), isEmpty);
  });

  test('مطالبة قسم البرمجة تحمل واجهة السمة بالحرف وقاعدة الاستيراد', () {
    final p = Project(
      id: 'p',
      title: 'آلة',
      idea: 'حاسبة',
      createdAt: DateTime.utc(2026, 12, 15),
      stages: const [StageRun(deptId: 'design', status: StageStatus.done, output: 'ورقة')],
    ).withBlueprint(
      const Blueprint(
        appName: 'آلة',
        template: 'أداة',
        direction: 'رصين مهني',
        primary: '#004E92',
        palette: ['#004E92', '#00A8E8', '#FFFFFF'],
        radius: 16,
        spacing: 8,
        screens: [BlueprintScreen(name: 'الرئيسية', purpose: 'يحسب')],
      ),
      approved: true,
    );
    final prompt = buildUserPrompt(departmentById('code')!, p, const []);
    expect(prompt, contains('static ThemeData theme()'));
    expect(prompt, contains('static const Color primary'));
    expect(prompt, contains('AppTheme.light()'));
    expect(prompt, contains('لا تكتب'));
    expect(prompt, contains('package:path'));
    expect(prompt, contains('pubspec.yaml'));
  });

  test('مطالبة قسم البرمجة لمشروع عربي تحمل قاعدة اتجاه RTL', () {
    final p = Project(
      id: 'p',
      title: 'آلة',
      idea: 'حاسبة',
      createdAt: DateTime.utc(2026, 12, 16),
      stages: const [],
      uiLang: 'ar',
    );
    final prompt = buildUserPrompt(departmentById('code')!, p, const []);
    expect(prompt, contains('Directionality'));
    expect(prompt, contains('TextDirection.rtl'));
  });

  test('واجهة عربية بلا غلاف RTL تُمسك في فحص الاكتمال', () {
    final issues = checkCompleteness({
      'pubspec.yaml': _pubspec,
      'lib/main.dart':
          "import 'package:flutter/material.dart';\nvoid main() { runApp(const MaterialApp(home: Scaffold())); }",
    }, arabicUi: true);
    final missing =
        issues.where((i) => i.kind == CompletenessKind.missingRtl).toList();
    expect(missing, hasLength(1));
    expect(missing.first.file, 'lib/main.dart');
  });

  test('واجهة عربية مع Directionality RTL تمرّ بلا ملاحظة اتجاه', () {
    final issues = checkCompleteness({
      'pubspec.yaml': _pubspec,
      'lib/main.dart':
          "import 'package:flutter/material.dart';\nvoid main() { runApp(MaterialApp(builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child ?? const SizedBox.shrink()), home: const Scaffold())); }",
    }, arabicUi: true);
    expect(
        issues.where((i) => i.kind == CompletenessKind.missingRtl), isEmpty);
  });

  test('واجهة إنجليزية لا تُجبر على RTL', () {
    final issues = checkCompleteness({
      'pubspec.yaml': _pubspec,
      'lib/main.dart':
          "import 'package:flutter/material.dart';\nvoid main() { runApp(const MaterialApp(home: Scaffold())); }",
    }, arabicUi: false);
    expect(
        issues.where((i) => i.kind == CompletenessKind.missingRtl), isEmpty);
  });

  test('ملاحظة إصلاح missingRtl تحمل مقطع builder المطلوب', () {
    final note = stubRepairNote(const [
      CompletenessIssue(CompletenessKind.missingRtl, 'lib/main.dart', 1,
          'الواجهة عربية ولا يوجد Directionality مع TextDirection.rtl في lib/main.dart'),
    ]);
    expect(
        note,
        contains(
            'builder: (context, child) => Directionality(textDirection: TextDirection.rtl,'));
  });

  test('مفاتيح ببادئة games وعربية مع غلاف RTL تمرّ بلا missingRtl', () {
    final issues = checkCompleteness({
      'games/game-1/pubspec.yaml': _pubspec,
      'games/game-1/lib/main.dart':
          "import 'package:flutter/material.dart';\nvoid main() { runApp(MaterialApp(builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child ?? const SizedBox.shrink()), home: const Scaffold())); }",
    }, arabicUi: true);
    expect(
        issues.where((i) => i.kind == CompletenessKind.missingRtl), isEmpty);
  });

  test('مفاتيح ببادئة games وعربية بلا غلاف RTL تُمسك بمسار مُطبَّع', () {
    final issues = checkCompleteness({
      'games/game-1/pubspec.yaml': _pubspec,
      'games/game-1/lib/main.dart':
          "import 'package:flutter/material.dart';\nvoid main() { runApp(const MaterialApp(home: Scaffold())); }",
    }, arabicUi: true);
    final missing =
        issues.where((i) => i.kind == CompletenessKind.missingRtl).toList();
    expect(missing, hasLength(1));
    expect(missing.first.where, 'lib/main.dart:1');
  });

  test('استيراد intl ببادئة games يُبلَّغ بمسار مُطبَّع', () {
    final issues = checkCompleteness({
      'games/game-1/pubspec.yaml': _pubspec,
      'games/game-1/lib/screens/history_screen.dart':
          "import 'package:flutter/material.dart';\nimport 'package:intl/intl.dart';\nclass HistoryScreen {}",
    });
    final unknown =
        issues.where((i) => i.kind == CompletenessKind.unknownImport).toList();
    expect(unknown, hasLength(1));
    expect(unknown.first.where, startsWith('lib/screens/history_screen.dart:'));
  });

  test('مفاتيح بلا بادئة تبقى كما هي بعد التطبيع', () {
    final issues = checkCompleteness({
      'pubspec.yaml': _pubspec,
      'lib/main.dart':
          "import 'package:flutter/material.dart';\nvoid main() { runApp(MaterialApp(builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child ?? const SizedBox.shrink()), home: const Scaffold())); }",
    }, arabicUi: true);
    expect(
        issues.where((i) => i.kind == CompletenessKind.missingRtl), isEmpty);
  });

  test('مطالبة إصلاح البرمجة تحمل منع intl وغير البرمجة لا', () {
    final p = Project(
      id: 'p',
      title: 'تسوق',
      idea: 'قائمة تسوق',
      createdAt: DateTime.utc(2026, 12, 17),
      stages: const [],
      uiLang: 'ar',
    );
    final codePrompt =
        revisionPrompt(departmentById('code')!, p, 'مخرج', 'ملاحظة');
    expect(codePrompt, contains('package:intl'));
    final designPrompt =
        revisionPrompt(departmentById('design')!, p, 'مخرج', 'ملاحظة');
    expect(designPrompt, isNot(contains('package:intl')));
  });
}
