import 'package:flutter/material.dart';
// لغة المخرجات تتبع لغة الطلب لا لغة واجهة الاستوديو.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/engine.dart';
import 'package:game_studio/gate.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/kind.dart';
import 'package:game_studio/l10n.dart';
import 'package:game_studio/main.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/ui/project_page.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    appLanguage = 'ar';
  });
  tearDown(() => appLanguage = 'ar');

  test('طلب إنجليزي وواجهة عربية: المطالبة تطلب تقريرًا إنجليزيًّا', () {
    final p = Project.create('Scientific Calculator',
        'A full scientific calculator with history.', lang: 'en');
    final prompt = buildUserPrompt(departments.first, p, const []);
    expect(prompt.contains('Write every part of your output in English only'),
        isTrue);
    expect(prompt.contains('لغة هذا المشروع كلها عربية'), isFalse);
  });

  test('طلب عربي: المطالبة تطلب تقريرًا عربيًّا حتى لو الواجهة إنجليزية', () {
    appLanguage = 'en';
    final p = Project.create('آلة حاسبة علمية', 'حاسبة كاملة بسجل للعمليات.',
        lang: 'ar');
    final prompt = buildUserPrompt(departments.first, p, const []);
    expect(prompt.contains('لغة هذا المشروع كلها عربية واحدة'), isTrue);
    expect(prompt.contains('Write every part of your output in English only'),
        isFalse);
  });

  test('طلب بلا حروف: اللغة من إعداد المشروع لا من نص الطلب', () {
    final p = Project.create('123', '456 789', lang: 'en');
    expect(requestIsArabic(p), isFalse);
    expect(p.withLang('ar').isArabicOutput, isTrue);
  });

  test('النسخة التجريبية بلغة الطلب ومعلَّمة بأنها تجريبية', () {
    final en = Project.create('Scientific Calculator',
        'A full scientific calculator.', lang: 'en');
    final enText = demoOutput(departments.first, en);
    expect(enText.contains('Trial output'), isTrue);
    expect(enText.contains('نسخة تجريبية'), isFalse);
    expect(RegExp(r'[\u0600-\u06FF]').hasMatch(enText), isFalse,
        reason: 'لا عربي في نسخة إنجليزية');

    final ar = Project.create('آلة حاسبة علمية', 'حاسبة كاملة بسجل للعمليات.',
        lang: 'ar');
    final arText = demoOutput(departments.first, ar);
    expect(arText.contains('نسخة تجريبية'), isTrue);
    expect(arText.contains('Trial output'), isFalse);
  });

  _typeWording();

  testWidgets('تغيير نوع المشروع من الشارة يثبت ويحفظ', (tester) async {
    final state = AppState(StudioStore());
    await state.load();
    await state.markOnboarded();
    final p = Project.create('آلة حاسبة علمية', 'حاسبة كاملة بسجل للعمليات.');
    await state.upsertProject(p);

    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(home: ProjectPage(project: p)),
    ));
    await tester.pump(const Duration(milliseconds: 400));

    expect(p.type, ProjectType.game);
    await tester.tap(find.text('لعبة').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('نوع المشروع'), findsOneWidget);

    await tester.tap(find.text('تطبيق').last);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('احفظ'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(state.projects.first.type, ProjectType.app);
    expect(appIdFor(state.projects.first).startsWith('com.galaxyapp.'), isTrue);
  });
}

// كلام النوع: تحذير ما قبل الجودة لا يقول «اللاعب» في تطبيق أو أداة.
void _typeWording() {
  test('تحذير الجودة يستعمل كلام النوع', () {
    final app = Project.create('Calc', 'A calculator', type: ProjectType.app);
    final appIssues = qualityPreflight(app).join(' | ');
    expect(appIssues.contains('ما يفعله المستخدم'), isTrue);
    expect(appIssues.contains('ما يفعله اللاعب'), isFalse);

    final game = Project.create('Tower', 'A tower game', type: ProjectType.game);
    final gameIssues = qualityPreflight(game).join(' | ');
    expect(gameIssues.contains('ما يفعله اللاعب'), isTrue);
  });

  test('نص المتجر بلغة الطلب وحدها', () {
    for (final t in ProjectType.values) {
      final d = departmentFor(t, 'quality')!;
      expect(d.systemPrompt.contains('بلغة الطلب وحدها'), isTrue, reason: '$t');
      expect(d.systemPrompt.contains('بالعربية وبالإنجليزية'), isFalse,
          reason: 'لا نطلب لغتين دائمًا — $t');
    }
    final en = Project.create('Calc', 'A calculator', type: ProjectType.app);
    expect(demoOutput(departmentFor(ProjectType.app, 'quality')!, en)
        .contains('(English)'), isFalse);
  });
}
