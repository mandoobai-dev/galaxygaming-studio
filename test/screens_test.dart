// يرسم شاشات التطبيق لصور، عشان الواجهة تتراجع بالعين قبل التسليم.
// يحتاج خط عربي على الجهاز؛ إذا ما في، الاختبار بيتخطى نفسه.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/lock.dart';
import 'package:game_studio/manifest.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/theme.dart';
import 'package:game_studio/ui/home_page.dart';
import 'package:game_studio/ui/library_page.dart';
import 'package:game_studio/ui/lock_page.dart';
import 'package:game_studio/ui/onboarding_page.dart';
import 'package:game_studio/ui/project_page.dart';
import 'package:game_studio/ui/settings_page.dart';

const _fontPath = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';
String get _iconPath {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && root.isNotEmpty) {
    return '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  }
  return '/tmp/feas/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
}

/// الصور المرجعية تُقارَن فقط إذا كان خط الأيقونات موجودًا؛ بدونه تختلف
/// الأيقونات بين الأجهزة ويصير الفشل ضجيجًا لا عيبًا.
bool get _canGolden =>
    File(_iconPath).existsSync() && File(_fontPath).existsSync();
const _boldPath = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf';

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
        titleTextStyle: t.appBarTheme.titleTextStyle?.copyWith(fontFamily: 'UIFont')),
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

void main() {
  final hasFont = File(_fontPath).existsSync();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await _loadFonts();
  });

  testWidgets('الرئيسية', (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState(StudioStore());
    await state.load();
    await state.upsertProject(Project.create(
        'برج الأرقام', 'لعبة قصيرة: العب جولة، اجمع نقاط، ورقّي البرج.'));

    await tester.pumpWidget(_wrap(state, const HomePage()));
    await tester.pumpAndSettle();

    await expectLater(
        find.byType(HomePage), matchesGoldenFile('goldens/home.png'));
  }, skip: !hasFont);

  testWidgets('المفاتيح', (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState(StudioStore());
    await state.load();
    await tester.pumpWidget(_wrap(state, const SettingsPage()));
    await tester.pumpAndSettle();

    await expectLater(
        find.byType(SettingsPage), matchesGoldenFile('goldens/settings.png'));
  }, skip: !hasFont);

  testWidgets('المفاتيح — الصفحة كاملة', (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState(StudioStore());
    await state.load();
    await tester.pumpWidget(_wrap(state, const SettingsPage()));
    await tester.pumpAndSettle();

    await expectLater(find.byType(SettingsPage),
        matchesGoldenFile('goldens/settings-full.png'));
  }, skip: !hasFont);

  testWidgets('المفاتيح — قسم GitHub', (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState(StudioStore());
    await state.load();
    await tester.pumpWidget(_wrap(state, const SettingsPage()));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -1500));
    await tester.pumpAndSettle();

    await expectLater(find.byType(SettingsPage),
        matchesGoldenFile('goldens/settings-github.png'));
  }, skip: !hasFont);

  testWidgets('مشروع بعد التشغيل التجريبي', (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState(StudioStore());
    await state.load();
    final p = Project.create('برج الأرقام', 'لعبة قصيرة: جولة، نقاط، ترقية.');
    final done = Project(
      id: p.id,
      title: p.title,
      idea: p.idea,
      createdAt: p.createdAt,
      stages: [
        for (final s in p.stages)
          s.copyWith(
            status: s.deptId == 'design' ? StageStatus.done : StageStatus.pending,
            output: s.deptId == 'design'
                ? '# وثيقة تصميم\n\n## الفكرة بجملة\nلعبة قصيرة بجولة واحدة.\n\n## الحلقة الأساسية\nاضغط، اجمع، رقّي.'
                : '',
            providerName: 'ChatGPT',
            demo: true,
          ),
      ],
    );
    await state.upsertProject(done);
    await tester.pumpWidget(_wrap(state, ProjectPage(project: done)));
    await tester.pumpAndSettle();

    await expectLater(
        find.byType(ProjectPage), matchesGoldenFile('goldens/project.png'));
  }, skip: !hasFont);

  testWidgets('المكتبة', (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    final app = AppState(StudioStore());
    await app.load();
    await tester.pumpWidget(_wrap(app, const LibraryPage()));
    await tester.pumpAndSettle();
    expect(find.text('مكتبة الأصول'), findsWidgets);
    expect(find.text('KayKit — حزم شخصيات وبيئات'), findsOneWidget);
    expect(find.byType(LibraryPage),
        matchesGoldenFile('goldens/library.png'));
  });

  testWidgets('الإعدادات — اللغة والصوت والمشاريع والمسح وعن التطبيق', (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    tester.view.physicalSize = const Size(1080, 5200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState(StudioStore());
    await state.load();
    await tester.pumpWidget(_wrap(state, const SettingsPage()));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.text('اللغة'), findsOneWidget);
    expect(find.text('كتم كل الأصوات'), findsOneWidget);
    expect(find.text('امسح كل البيانات'), findsOneWidget);
    expect(find.text('تراخيص الأصول المرفقة'), findsOneWidget);
    await expectLater(find.byType(SettingsPage),
        matchesGoldenFile('goldens/settings-sections.png'));
  });

  testWidgets('البيان المشترك على صفحة المشروع', (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState(StudioStore());
    await state.load();
    var p = Project.create('برج الأرقام', 'لعبة قصيرة: جولة، نقاط، ترقية.');
    p = p.withManifest(const ProjectManifest({
      'idea': 'لعبة برج أرقام بجولة قصيرة',
      'loop': 'اسحب رقم وافلت في مكانه',
      'controls': 'لمس وسحب',
      'tech': 'Flutter بلا حزم خارجية',
      'style': 'مسطّح ونظيف',
      'palette': '#0E141B · #E3B341',
      'assets': 'Kenney UI Pack · Cairo',
    }));
    await tester.pumpWidget(_wrap(state, ProjectPage(project: p)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('السجل'));
    await tester.pumpAndSettle();
    expect(find.text('البيان المشترك'), findsOneWidget);
    await expectLater(find.byType(ProjectPage),
        matchesGoldenFile('goldens/project-manifest.png'));
  });

  testWidgets('بطاقة النشر على صفحة المشروع', (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    await tester.binding.setSurfaceSize(const Size(360, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final state = AppState(StudioStore());
    await state.load();
    final p = Project(
      id: 'pub1',
      title: 'حارس المدينة',
      idea: 'لعبة دفاع قصيرة: تحمي بوابة المدينة من موجات قصيرة.',
      createdAt: DateTime(2026, 12, 14),
      stages: const [
        StageRun(
            deptId: 'design',
            status: StageStatus.done,
            output: 'وثيقة تصميم: جولة ٦٠ ثانية، ثلاث موجات، ترقية واحدة.'),
        StageRun(
            deptId: 'code',
            status: StageStatus.done,
            output: 'main.dart — ١٨٠ سطرًا، بلا حزم خارجية.'),
        StageRun(
          deptId: 'quality',
          status: StageStatus.done,
          output: 'نص صفحة المتجر: لعبة دفاع سريعة بجولة قصيرة، تناسب الجوال.\n'
              'Store text: a short tower-defense game built for phones.\n'
              'جلب التنزيلات مسؤولية صاحب المشروع.',
        ),
      ],
    );
    await tester.pumpWidget(_wrap(state, ProjectPage(project: p)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('النتيجة'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -880));
    await tester.pumpAndSettle();
    expect(find.text('النشر'), findsOneWidget);
    await expectLater(find.byType(ProjectPage),
        matchesGoldenFile('goldens/project-publish.png'));
  });

  testWidgets('شاشة القفل', (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    await tester.binding.setSurfaceSize(const Size(360, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final store = LockStore();
    await store.setPin('1234', biometric: true);
    final state = AppState(StudioStore());
    await state.load();
    await tester.pumpWidget(
        _wrap(state, LockPage(next: const SizedBox(), store: store)));
    await tester.pumpAndSettle();
    expect(find.text('استوديو الألعاب مقفول'), findsOneWidget);
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    await expectLater(find.byType(LockPage),
        matchesGoldenFile('goldens/lock-screen.png'));
  });

  testWidgets('شاشة اسم المشروع', (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    await tester.binding.setSurfaceSize(const Size(360, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    await tester.pumpWidget(_wrap(state, const OnboardingPage()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'برج الأرقام');
    await tester.pumpAndSettle();
    await expectLater(find.byType(OnboardingPage),
        matchesGoldenFile('goldens/name-screen.png'));
  });
}
