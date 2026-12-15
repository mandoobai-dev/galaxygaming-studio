// اعتماد المخطط يرفع إيقاف البناء في الحين: لا «فشل» عالق ولا زر معطّل.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/blueprint.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/theme.dart';
import 'package:game_studio/ui/project_page.dart';

import 'ui_harness.dart';

Future<AppState> _state({required bool withKey}) async {
  SharedPreferences.setMockInitialValues({});
  final s = AppState(StudioStore());
  await s.load();
  s.settings = StudioSettings(
    providers: s.settings.providers,
    assignment: s.settings.assignment,
    github: const GitHubConfig(token: 'gh-token', repo: 'owner/repo'),
    cfToken: withKey ? 'cf-key' : '',
  );
  return s;
}

Blueprint _bp() => const Blueprint(
      appName: 'برج الأرقام',
      template: 'لعبة',
      direction: 'داكن هادئ',
      primary: '#1E90FF',
      palette: ['#0A1F44', '#00BFA5', '#FFB300'],
      radius: 16,
      spacing: 8,
      screens: [BlueprintScreen(name: 'الرئيسية', purpose: 'يبدأ منها اللاعب')],
    );

Project _project({required bool approved}) {
  var p = Project.create('برج الأرقام', 'لعبة قصيرة.').withBlueprint(_bp());
  p = p.withStage(const StageRun(
      deptId: 'design', status: StageStatus.done, output: 'ورقة أسلوب'));
  p = p.withStage(const StageRun(
      deptId: 'code', status: StageStatus.done, output: 'void main() {}'));
  return approved ? p.withBlueprintApproved(true) : p;
}

Widget _wrap(AppState state, Widget child) => AppScope(
      state: state,
      child: MaterialApp(theme: studioTheme(), home: child),
    );

void main() {
  testWidgets('المخطط غير المعتمد يوقف البناء، والاعتماد يرفع الإيقاف فورًا',
      (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 2600);
    final state = await _state(withKey: true);
    final p = _project(approved: false);
    await state.upsertProject(p);
    await tester.pumpWidget(_wrap(state, ProjectPage(project: p)));
    await tester.pumpAndSettle();

    const gate = 'قبل البناء: اقترح المخطط واعتمده من بطاقة «المخطط» في هذه الصفحة — بطاقة واحدة تحدّد الشكل والشاشات.';
    expect(find.text(gate), findsOneWidget, reason: 'السبب ظاهر من الحالة');
    expect(find.text('البناء متوقف'), findsOneWidget,
        reason: 'الزر معطّل بسبب المخطط');
    expect(find.text('ابنِ على GitHub'), findsNothing);

    await tester.tap(find.text('اعتمد المخطط'));
    await tester.pumpAndSettle();

    expect(find.text(gate), findsNothing, reason: 'زوال السبب يزيل الرسالة');
    expect(find.text('معتمد'), findsWidgets);
    expect(find.text('ابنِ على GitHub'), findsOneWidget,
        reason: 'الاعتماد وحده يفتح الزر بلا مغادرة الصفحة');
  });

  testWidgets('بلا توكن: السبب هو التوكن لا المخطط', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 2400);
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    final p = _project(approved: true);
    await state.upsertProject(p);
    await tester.pumpWidget(_wrap(state, ProjectPage(project: p)));
    await tester.pumpAndSettle();
    expect(find.text('يلزم توكن ومستودع في «المفاتيح» أولًا.'), findsWidgets);
    expect(
        find.text('قبل البناء: اقترح المخطط واعتمده من بطاقة «المخطط» في هذه الصفحة — بطاقة واحدة تحدّد الشكل والشاشات.'),
        findsNothing);
  });
}
