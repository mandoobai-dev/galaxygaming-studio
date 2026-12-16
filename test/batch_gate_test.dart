// الأربعة معًا: مخطط بديل لا يُعتمد، معرّفات لاتينية، تنظيف المجلد، سمة مستوردة.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/blueprint.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';
import 'package:game_studio/stubs.dart';

const _pubspec = '''
name: studio_game
dependencies:
  flutter:
    sdk: flutter
''';


class _Bp implements Transport {
  _Bp(this.bodies);
  final List<String> bodies;
  int calls = 0;
  @override
  Future<HttpResult> post(String u, Map<String, String> h, String b) async {
    final body = bodies[calls < bodies.length ? calls : bodies.length - 1];
    calls++;
    return HttpResult(200, body);
  }

  @override
  Future<HttpResult> get(String u, Map<String, String> h) async => HttpResult(200, '{}');
  @override
  Future<HttpResult> getOnce(String u, Map<String, String> h) async => HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async => HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async => HttpResult(200, '{}');
}

ProviderConfig _cfg() => const ProviderConfig(
    kind: ProviderKind.custom, apiKey: 'k', model: 'm', baseUrl: 'https://x.test/v1');

Project _p() => Project(
    id: 'p', title: 'حاسبة', idea: 'حساب علمي',
    createdAt: DateTime.utc(2026, 12, 16), stages: const []);

String _validJson() => '{"appName":"حاسبة","template":"أداة","direction":"داكن هادئ",'
    '"primary":"#1E90FF","palette":["#0A1F44","#1E90FF","#00BFA5"],"radius":16,"spacing":8,'
    '"screens":[{"name":"الرئيسية","purpose":"يحسب"}]}';

/// جسم رد مزوّد بصيغة OpenAI يحمل [text] كمحتوى.
String _wrap(String text) => jsonEncode({
      'choices': [
        {
          'message': {'content': text}
        }
      ]
    });

void _bpTests() {
  test('نصّ بلا JSON: محاولة ثانية تنجح', () async {
    final t = _Bp([_wrap('أهلًا، هذا مخططي: لا شيء'), _wrap(_validJson())]);
    final b = await draftBlueprint(t, _cfg(), _p());
    expect(t.calls, 2);
    expect(b.fallback, isFalse);
    expect(b.appName, 'حاسبة');
  });

  test('نصّان بلا JSON: بديل موسوم بعد محاولتين', () async {
    final t = _Bp([_wrap('لا JSON'), _wrap('ولا هنا أيضًا')]);
    final b = await draftBlueprint(t, _cfg(), _p());
    expect(t.calls, 2);
    expect(b.fallback, isTrue);
    expect(b.screens.first.purpose.length, lessThanOrEqualTo(91));
  });
}

void main() {
  _bpTests();

  test('البديل موسوم، وغرضه سطر واحد لا نصّ الطلب كله', () {
    final idea = 'اصنع آلة حاسبة علمية كاملة. ' * 300;
    final b = Blueprint.fallbackFor('حاسبة', 'أداة', idea);
    expect(b.fallback, isTrue);
    expect(b.screens, hasLength(1));
    expect(b.screens.first.purpose.length, lessThanOrEqualTo(91));
    expect(b.screens.first.purpose, isNot(contains('اصنع آلة حاسبة علمية كاملة. اصنع')));
  });

  test('المخطط العادي ليس بديلًا', () {
    const b = Blueprint(
      appName: 'أ', template: 'أداة', direction: 'داكن هادئ',
      primary: '#000000', palette: ['#111111'], radius: 16, spacing: 8,
      screens: [BlueprintScreen(name: 'الرئيسية', purpose: 'يبدأ')],
    );
    expect(b.fallback, isFalse);
    expect(Blueprint.fromJson(b.toJson()).fallback, isFalse);
    expect(Blueprint.fromJson(Blueprint.fallbackFor('x', 'أداة', 'y').toJson()).fallback, isTrue);
  });

  test('معرّف عربي يُمسك، والعربية في النص والتعليق لا', () {
    final issues = checkCompleteness({
      'pubspec.yaml': _pubspec,
      'lib/main.dart': [
        "import 'package:flutter/material.dart';",
        '// تعليق عربي مباح',
        'class تطبيق extends StatelessWidget {',
        "  String get اسم => 'نص عربي مباح';",
        '}',
      ].join('\n'),
    });
    final ids = issues.where((i) => i.kind == CompletenessKind.nonAsciiIdentifier).toList();
    expect(ids, isNotEmpty);
    expect(ids.first.file, 'lib/main.dart');
  });

  test('ملف كله لاتيني بلا ملاحظة معرّفات', () {
    final issues = checkCompleteness({
      'pubspec.yaml': _pubspec,
      'lib/main.dart': [
        "import 'package:flutter/material.dart';",
        '// شرح عربي',
        'class CalculatorPage extends StatelessWidget {',
        "  const CalculatorPage({super.key});",
        "  static const String label = 'آلة حاسبة';",
        '  @override',
        '  Widget build(BuildContext context) => const Text(label);',
        '}',
      ].join('\n'),
    });
    expect(issues.where((i) => i.kind == CompletenessKind.nonAsciiIdentifier), isEmpty);
  });

  test('سمة غير مستوردة = فشل عند البوابة حين تكون مطلوبة', () {
    final files = {
      'pubspec.yaml': _pubspec,
      'lib/theme/app_theme.dart': 'class AppTheme { static const double radius = 16; }',
      'lib/main.dart': [
        "import 'package:flutter/material.dart';",
        'class App extends StatelessWidget {',
        '  const App({super.key});',
        '  @override',
        "  Widget build(BuildContext c) => MaterialApp(theme: ThemeData.light());",
        '}',
      ].join('\n'),
    };
    final required = checkCompleteness(files, requireTheme: true);
    expect(required.where((i) => i.kind == CompletenessKind.themeIgnored), isNotEmpty);
    final notRequired = checkCompleteness(files);
    expect(notRequired.where((i) => i.kind == CompletenessKind.themeIgnored), isEmpty);
  });

  test('استيراد السمة يرفع الملاحظة', () {
    final issues = checkCompleteness({
      'pubspec.yaml': _pubspec,
      'lib/theme/app_theme.dart': 'class AppTheme { static const double radius = 16; }',
      'lib/main.dart': [
        "import 'package:flutter/material.dart';",
        "import 'theme/app_theme.dart';",
        'class App extends StatelessWidget {',
        '  const App({super.key});',
        '  @override',
        '  Widget build(BuildContext c) => MaterialApp(theme: AppTheme.theme());',
        '}',
      ].join('\n'),
    }, requireTheme: true);
    expect(issues.where((i) => i.kind == CompletenessKind.themeIgnored), isEmpty);
  });

  test('مطالبة البرمجة تحمل قاعدة الأسماء اللاتينية', () {
    final p = Project(
      id: 'p', title: 'حاسبة', idea: 'حساب',
      createdAt: DateTime.utc(2026, 12, 16),
      stages: const [],
    );
    final prompt = buildUserPrompt(departmentById('code')!, p, const []);
    expect(prompt, contains('أسماء الأنواع والدوال والمتغيّرات والملفات بالإنجليزية'));
    expect(prompt, contains('class تطبيق'));
    expect(prompt, contains('package:path'));
  });

  test('ملف سمة ثانٍ باسم AppTheme يُمسك', () {
    final issues = checkCompleteness({
      'pubspec.yaml': _pubspec,
      'lib/theme/app_theme.dart': 'class AppTheme { static const double radius = 16; }',
      'lib/app_theme.dart': 'class AppTheme { static ThemeData light() => ThemeData(); }',
      'lib/main.dart': [
        "import 'package:flutter/material.dart';",
        "import 'theme/app_theme.dart';",
        'class App extends StatelessWidget {',
        '  const App({super.key});',
        '  @override',
        '  Widget build(BuildContext c) => MaterialApp(theme: AppTheme.theme());',
        '}',
      ].join('\n'),
    }, requireTheme: true);
    expect(issues.where((i) => i.kind == CompletenessKind.duplicateTheme), isNotEmpty);
    expect(issues.where((i) => i.kind == CompletenessKind.themeIgnored), isEmpty);
  });
}
