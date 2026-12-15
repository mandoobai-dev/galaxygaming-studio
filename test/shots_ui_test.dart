// صورة مرجعية: صفحة المشروع تقول من أين تكتب الجودة ملاحظاتها،
// وعدد لقطات آخر بناء ظاهر قبل الضغط على المراجعة.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/l10n.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/theme.dart';
import 'package:game_studio/ui/project_page.dart';
import 'package:game_studio/ui/settings_page.dart';

const _fontPath = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';
const _boldPath = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf';
String get _iconPath {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && root.isNotEmpty) {
    return '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  }
  return '/tmp/feas/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
}

bool get _canGolden =>
    File(_iconPath).existsSync() && File(_fontPath).existsSync();

Future<void> _loadFonts() async {
  final loader = FontLoader('UIFont');
  for (final path in [_fontPath, _boldPath]) {
    final f = File(path);
    if (!f.existsSync()) continue;
    final bytes = await f.readAsBytes();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
  final icons = FontLoader('MaterialIcons');
  final iconFile = File(_iconPath);
  if (iconFile.existsSync()) {
    final bytes = await iconFile.readAsBytes();
    icons.addFont(Future.value(ByteData.view(bytes.buffer)));
    await icons.load();
  }
}

ThemeData _uiTheme() {
  final t = studioTheme();
  const style = TextStyle(fontFamily: 'UIFont');
  return t.copyWith(
    textTheme: t.textTheme.apply(fontFamily: 'UIFont'),
    primaryTextTheme: t.primaryTextTheme.apply(fontFamily: 'UIFont'),
    appBarTheme: t.appBarTheme.copyWith(
        titleTextStyle:
            t.appBarTheme.titleTextStyle?.copyWith(fontFamily: 'UIFont')),
    filledButtonTheme: FilledButtonThemeData(
        style: t.filledButtonTheme.style?.copyWith(
            textStyle: const WidgetStatePropertyAll(TextStyle(
                fontFamily: 'UIFont', fontSize: 16, fontWeight: FontWeight.w700)))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: t.outlinedButtonTheme.style
            ?.copyWith(textStyle: const WidgetStatePropertyAll(style))),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
            textStyle: const TextStyle(fontFamily: 'UIFont'))),
    snackBarTheme: t.snackBarTheme.copyWith(
        contentTextStyle: const TextStyle(fontFamily: 'UIFont', color: kText)),
    inputDecorationTheme: t.inputDecorationTheme.copyWith(
      labelStyle: const TextStyle(color: kDim, fontFamily: 'UIFont'),
      hintStyle: const TextStyle(color: kDim, fontFamily: 'UIFont'),
    ),
  );
}

Widget _wrap(AppState state, Widget child) => AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        theme: _uiTheme(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: SafeArea(child: child)),
        ),
      ),
    );

Widget _wrapEn(AppState state, Widget child) => AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('en'),
        theme: _uiTheme(),
        home: Directionality(
          textDirection: TextDirection.ltr,
          child: Scaffold(body: SafeArea(child: child)),
        ),
      ),
    );

Project _project() => Project(
      id: 'shots1',
      title: 'ظل السقوف',
      idea: 'لعبة جمع آثار في سقوف المدينة قبل نهاية الجولة.',
      createdAt: DateTime(2026, 12, 15),
      stages: const [
        StageRun(
            deptId: 'design',
            status: StageStatus.done,
            output: 'وثيقة تصميم: جولة ٦٠ ثانية، ثلاث موجات، ترقية واحدة.'),
        StageRun(
            deptId: 'code',
            status: StageStatus.done,
            output: '```dart\nvoid main() {}\n```'),
        StageRun(
            deptId: 'art', status: StageStatus.done, output: 'اتجاه بصري: ظل وضوء.'),
        StageRun(
            deptId: 'audio',
            status: StageStatus.done,
            output: 'مؤثرات CC0 من Kenney Audio.'),
        StageRun(
            deptId: 'quality',
            status: StageStatus.done,
            output: 'خطة إنتاج وفحص جودة.'),
      ],
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await _loadFonts();
  });

  testWidgets('صفحة المشروع: المراجعة تقول إنها تقرأ لقطات البناء',
      (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState(StudioStore());
    await state.load();
    final p = _project();
    await state.upsertProject(p);
    await tester
        .pumpWidget(_wrap(state, ProjectPage(project: p, debugShots: 3)));
    await tester.pumpAndSettle();

    expect(find.text('المراجعة تقرأ ٣ لقطات من آخر بناء'), findsOneWidget);
    await expectLater(find.byType(ProjectPage),
        matchesGoldenFile('goldens/project-shots.png'));
  });

  testWidgets('صفحة المشروع: dart analyze رفض الكود والتطبيق يصلحه تلقائيًا',
      (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState(StudioStore());
    await state.load();
    final p = _project();
    await state.upsertProject(p);
    await tester.pumpWidget(_wrap(
        state,
        ProjectPage(
          project: p,
          debugShots: 3,
          debugPhase: 'analyzing',
          debugMsg:
              'dart analyze رفض الكود — أرسلت الأخطاء إلى قسم البرمجة ليصلحها، ثم أعيد البناء.',
        )));
    await tester.pumpAndSettle();

    expect(find.text('يصلح الكود'), findsOneWidget);
    await expectLater(find.byType(ProjectPage),
        matchesGoldenFile('goldens/project-analyzing.png'));
  });

  testWidgets('المفاتيح: Cerebras مزوّد ثانٍ موجّه لقسم البرمجة', (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState(StudioStore());
    await state.load();
    final preset = endpointPresets.firstWhere((p) => p.name == 'Cerebras');
    final custom = CustomProvider(
      id: 'cere',
      name: preset.name,
      baseUrl: preset.baseUrl,
      model: preset.model,
      apiKey: 'csk-test',
      dailyCap: 0,
    );
    await state.saveSettings(StudioSettings.defaults()
        .withCustom(custom)
        .assignCustom('code', 'cere'));
    await tester.pumpWidget(_wrap(state, const SettingsPage()));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -1500));
    await tester.pumpAndSettle();

    expect(find.text('Cerebras'), findsWidgets);
    await expectLater(find.byType(SettingsPage),
        matchesGoldenFile('goldens/settings-cerebras.png'));
  });

  testWidgets('المفاتيح: سطر وسيلة الدفع يظهر عند اختيار Cerebras ويختفي مع Groq',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    EditableText.debugDeterministicCursor = true;
    addTearDown(() => EditableText.debugDeterministicCursor = false);

    final state = AppState(StudioStore());
    await state.load();
    await state.saveSettings(StudioSettings.defaults());
    await tester.pumpWidget(_wrap(state, const SettingsPage()));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.scrollUntilVisible(
        find.widgetWithText(TextButton, 'أضف موديلًا'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.widgetWithText(TextButton, 'أضف موديلًا'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    const note = 'يتطلب الوصول التجريبي وسيلة دفع موثّقة.';
    expect(find.text(note), findsNothing,
        reason: 'لا يظهر سطر الشرط قبل اختيار مزوّد');

    await tester.tap(find.widgetWithText(ActionChip, 'Cerebras'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(note), findsOneWidget);
    if (_canGolden) {
      await expectLater(find.byType(AlertDialog),
          matchesGoldenFile('goldens/add-model-cerebras.png'));
    }

    await tester.tap(find.widgetWithText(ActionChip, 'Groq'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(note), findsNothing,
        reason: 'Groq مجاني بلا بطاقة، فلا سطر شرط له');

    // المفتاح المكتوب يبقى عند تبديل المزوّد.
    await tester.enterText(find.byType(TextField).at(2), 'csk-typed');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.widgetWithText(ActionChip, 'Cerebras'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('csk-typed'), findsOneWidget,
        reason: 'تبديل المزوّد لا يمسح المفتاح المكتوب');

    appLanguage = 'en';
    addTearDown(() => appLanguage = 'ar');
    expect(tr('يتطلب الوصول التجريبي وسيلة دفع موثّقة.'),
        'Trial access requires a verified payment method.');

    // إنجليزي بعرض صغير: نفس السطر واتجاه لاتيني.
    await tester.tap(find.widgetWithText(TextButton, 'إلغاء'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpWidget(_wrapEn(state, const SettingsPage()));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.scrollUntilVisible(find.text('Add a model'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(TextButton, 'Add a model'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(ActionChip, 'Cerebras'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Trial access requires a verified payment method.'),
        findsOneWidget);
    if (_canGolden) {
      await expectLater(find.byType(AlertDialog),
          matchesGoldenFile('goldens/add-model-cerebras-en.png'));
    }
    // إزالة الشجرة قبل نهاية الاختبار: حقول مفتوحة تُبقي مؤقتات معلّقة.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
  });
}
