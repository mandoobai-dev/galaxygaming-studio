// الفصل بين الشاشتين: صفحة المشروع ما بتكرّر بطاقة التنزيل، وبتوصّلك للمركز.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/theme.dart';
import 'package:game_studio/ui/project_page.dart';

import 'ui_harness.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({});
  final s = AppState(StudioStore());
  await s.load();
  return s;
}

Widget _wrap(AppState state, Widget child) => AppScope(
      state: state,
      child: MaterialApp(theme: studioTheme(), home: child),
    );

void main() {
  testWidgets('بطاقة التنزيل ما بتتكرر بصفحة المشروع، وفي طريق للمركز',
      (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 2400);
    final state = await _state();
    final p = Project.create('برج الأرقام', 'لعبة قصيرة.');
    await tester.pumpWidget(_wrap(
        state,
        ProjectPage(
          project: p,
          debugAssets: const {
            'app-release.apk': 'https://example.test/a.apk',
            'app-release.aab': 'https://example.test/a.aab',
          },
          debugReleaseUrl: 'https://example.test/release',
        )));
    await tester.pumpAndSettle();

    // البناء ظاهر كحالة، مش كبطاقة تنزيل.
    expect(find.text('تم بناء ملف APK. حمّل الملف وثبّته على جهازك لتجربته.'),
        findsOneWidget);
    expect(find.text('رابط APK'), findsNothing);
    expect(find.text('انسخ الرابط'), findsNothing);

    // وفي طريق واضح لمركز التشغيل.
    expect(find.text('الذهاب إلى مركز التشغيل لمعاينة النتيجة والتحميل'), findsOneWidget);
  });

  testWidgets('القسم اللي جاي من المركز بينفتح مميّزًا', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 2400);
    final state = await _state();
    final p = Project.create('برج الأرقام', 'لعبة قصيرة.');
    await tester.pumpWidget(_wrap(
        state, ProjectPage(project: p, initialDeptId: 'code')));
    await tester.pumpAndSettle();
    // الصفحة فتحت على قسم البرمجة: عنوان القسم ظاهر.
    expect(find.text('البرمجة والتطوير'), findsOneWidget);
  });
}
