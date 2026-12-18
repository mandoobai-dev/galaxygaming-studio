// بذرة عيب studio-79 (2026-12-18): بعد لصق توكن GitHub ظهر شريط
// الحفظ مربعًا كبيرًا فارغًا بإطار ذهبي يغطي نصف الشاشة ويحجب حقول
// المستودعين. السبب: حدّ ثيم FilledButton الأدنى Size.fromHeight(52)
// عرضه لا نهائي، وداخل Row بلا حدّ عرض يكسر التخطيط.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/l10n.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/theme.dart';
import 'package:game_studio/ui/settings_page.dart';

void main() {
  tearDown(() => appLanguage = 'ar');

  testWidgets(
      'مفاتيح GitHub على 360x800: الحقول ظاهرة وشريط الحفظ لا يحجب',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    state.onboarded = true;
    state.projects = [Project.create('حارس الفنار', 'لعبة منصات')];

    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        theme: studioTheme(),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: SafeArea(child: SettingsPage())),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('GitHub'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('التوكن (PAT)'), findsOneWidget);
    expect(find.text('تحقّق'), findsOneWidget);
    expect(find.text('مستودع الكود (عام)'), findsOneWidget);
    expect(find.text('مستودع أعمالك (خاص)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // لصق التوكن يجعل الصفحة «غير محفوظة» فيظهر شريط الحفظ:
    // يجب أن يكون شريطًا صغيرًا أسفل الشاشة لا مربعًا حاجبًا.
    await tester.enterText(find.byType(TextField).first, 'github_pat_test');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull,
        reason: 'شريط الحفظ كسر التخطيط (عرض لا نهائي داخل Row)');
    expect(find.text('تغييرات غير محفوظة'), findsOneWidget);
    expect(find.text('احفظ'), findsOneWidget);
    final bar = find.ancestor(
      of: find.text('احفظ'),
      matching: find.byType(Container),
    );
    expect(bar, findsWidgets);
    final barSize = tester.getSize(bar.first);
    expect(barSize.height, lessThan(160),
        reason: 'شريط الحفظ يتمدد عموديًا ويحجب الحقول: $barSize');
    expect(barSize.width, lessThanOrEqualTo(328));

    // حقلا المستودعين قابلان للوصول بالتمرير وبلا حاجب فوقهما.
    await tester.scrollUntilVisible(
      find.text('مستودع أعمالك (خاص)'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    final workRect = tester.getRect(find.text('مستودع أعمالك (خاص)'));
    expect(workRect.top, greaterThanOrEqualTo(0));
    expect(workRect.bottom, lessThanOrEqualTo(800));
    expect(tester.takeException(), isNull);
  });
}
