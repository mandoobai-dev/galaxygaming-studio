// مكان القسم الذي بدأ التشغيل يبقى ثابتًا على الشاشة أثناء التشغيل.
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

  testWidgets('التشغيل لا يزحزح العرض', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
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

    final scrollable = find.byType(Scrollable).first;
    final alone = find.text('شغّل هذا القسم بمفرده');
    for (var i = 0; i < 15 && alone.evaluate().isEmpty; i++) {
      await tester.drag(scrollable, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(alone.evaluate().isNotEmpty, isTrue, reason: 'زر القسم غير ظاهر');
    final atPress = tester.state<ScrollableState>(scrollable).position.pixels;

    await tester.tap(alone.first, warnIfMissed: false);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    final after = tester.state<ScrollableState>(scrollable).position.pixels;
    expect((after - atPress).abs() < 24, isTrue,
        reason: 'الإزاحة تحرّكت من $atPress إلى $after');
  });
}
