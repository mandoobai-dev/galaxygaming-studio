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
}
