// تشغيل الأقسام كلها من مشروع جديد: لا حوار «قبل قسم الجودة»، والأقسام تعمل بالترتيب.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  testWidgets('مشروع جديد بلا مفاتيح: التشغيل الكامل يبدأ ولا يسأل عن نواقص',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState(StudioStore());
    await state.load();
    await state.markOnboarded();
    final p = Project.create('آلة حاسبة علمية', 'حاسبة كاملة بسجل للعمليات.',
        type: ProjectType.app);
    await state.upsertProject(p);

    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(home: ProjectPage(project: p)),
    ));
    await tester.pump(const Duration(milliseconds: 400));

    // كل الأقسام في الانتظار قبل التشغيل.
    expect(state.projects.first.doneCount, 0);

    // زر التشغيل الكامل (شغّل أقسام التطبيق) في أعلى الصفحة.
    await tester.tap(find.text('شغّل أقسام التطبيق'));
    await tester.pump(const Duration(milliseconds: 500));
    // ورقة «الخطة قبل البدء» تظهر أولًا؛ نبدأ منها.
    expect(find.text('الخطة قبل البدء'), findsOneWidget);
    final start = find.byType(FilledButton).last;
    await tester.ensureVisible(start);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(start, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('قبل قسم الجودة'), findsNothing,
        reason: 'لا حوار نواقص قبل تشغيل الأقسام كلها');

    // الخطة أُغلقت والتشغيل انطلق: لا حوار نواقص، ولا ورقة خطة مفتوحة.
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('الخطة قبل البدء'), findsNothing);
    expect(find.text('قبل قسم الجودة'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });
}
