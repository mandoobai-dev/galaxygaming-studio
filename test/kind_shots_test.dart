// صور مرجعية لنوع المشروع: نفس الشاشة ونفس التشغيل، ونوع مختلف.
//
// الغرض: يُرى بالعين أن اختيار «لعبة / تطبيق / أداة» يغيّر الخانة المشتركة،
// وزر التشغيل، وأسماء الأقسام، وكلام كل قسم، والمخرج نفسه — لا الشكل العام.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/engine.dart';
import 'package:game_studio/kind.dart';
import 'package:game_studio/l10n.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/theme.dart';
import 'package:game_studio/ui/project_page.dart';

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

/// مشروع قبل التشغيل: خمسة أقسام بالانتظار، وخانة الشكل فارغة.
Project _fresh(ProjectType t) => Project(
      id: 'kind-${t.name}',
      title: switch (t) {
        ProjectType.game => 'ظل السقوف',
        ProjectType.app => 'مصروف الشهر',
        ProjectType.tool => 'حوّل الأرقام',
      },
      idea: switch (t) {
        ProjectType.game => 'لعبة جمع آثار في سقوف المدينة قبل نهاية الجولة.',
        ProjectType.app => 'تطبيق يسجّل مصاريف الشهر ويعرض مجموعها بالرسم.',
        ProjectType.tool => 'أداة تحوّل الأرقام العربية إلى لاتينية بضغطة.',
      },
      type: t,
      createdAt: DateTime(2026, 12, 15),
      stages: [for (final d in departmentOrder) StageRun(deptId: d)],
    );

/// ناقل لا يتصل بأحد: مسار «بلا مفتاح» لا يستخدمه أصلًا.
class _NoNet implements Transport {
  @override
  Future<HttpResult> post(String url, Map<String, String> h, String b) async =>
      HttpResult(500, '');
  @override
  Future<HttpResult> get(String url, Map<String, String> h) async =>
      HttpResult(500, '');
  @override
  Future<HttpResult> patch(String url, Map<String, String> h, String b) async =>
      HttpResult(500, '');
  @override
  Future<HttpResult> put(String url, Map<String, String> h, String b) async =>
      HttpResult(500, '');
  @override
  Future<HttpResult> getOnce(String url, Map<String, String> h) async =>
      HttpResult(500, '');
}

/// نفس التشغيل بلا مفاتيح: كل قسم يخرج نسخته التجريبية بكلام نوعه.
Future<Project> _runDemo(ProjectType t) async {
  final settings = StudioSettings.defaults();
  return StudioEngine(_NoNet()).run(_fresh(t), settings);
}

/// ينزل بالصفحة حتى يظهر ما نبحث عنه — الصورة تلتقط ما في الشاشة فقط.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find.byType(Scrollable).first,
    maxScrolls: 200,
  );
  await tester.pumpAndSettle();
  // شريط التمرير يختفي بعد ثانية — ننتظره ليصير الرسم ثابتًا.
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await _loadFonts();
  });

  for (final t in ProjectType.values) {
    testWidgets('نوع ${t.name}: شاشة المشروع قبل التشغيل', (tester) async {
      if (!_canGolden) {
        markTestSkipped('golden fonts missing on this machine');
        return;
      }
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final state = AppState(StudioStore());
      await state.load();
      final p = _fresh(t);
      await state.upsertProject(p);
      await tester.pumpWidget(_wrap(state, ProjectPage(project: p)));
      await tester.pumpAndSettle();

      // الخانة المشتركة وزر التشغيل يتكلمان لغة هذا النوع.
      expect(find.text(profileFor(t).runAll), findsOneWidget);
      expect(find.text(profileFor(t).sheetTitle), findsOneWidget);

      await expectLater(find.byType(ProjectPage),
          matchesGoldenFile('goldens/kind-${t.name}-fresh.png'));
    });

    testWidgets('نوع ${t.name}: نفس التشغيل، مخرج القسم الأول', (tester) async {
      if (!_canGolden) {
        markTestSkipped('golden fonts missing on this machine');
        return;
      }
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final state = AppState(StudioStore());
      await state.load();
      final p = await _runDemo(t);
      await state.upsertProject(p);
      await tester.pumpWidget(_wrap(state, ProjectPage(project: p)));
      await tester.pumpAndSettle();

      final designName = departmentFor(t, 'design')!.name;
      await _scrollTo(tester, find.text(designName));
      await tester.pumpAndSettle();
      expect(find.text(designName), findsWidgets);

      await expectLater(find.byType(ProjectPage),
          matchesGoldenFile('goldens/kind-${t.name}-run.png'));
    });
  }

  testWidgets('الأداة بالإنجليزية: نفس الشاشة بكلام إنجليزي', (tester) async {
    if (!_canGolden) {
      markTestSkipped('golden fonts missing on this machine');
      return;
    }
    appLanguage = 'en';
    addTearDown(() => appLanguage = 'ar');
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState(StudioStore());
    await state.load();
    final p = _fresh(ProjectType.tool);
    await state.upsertProject(p);
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('en'),
        theme: _uiTheme(),
        home: const Directionality(
          textDirection: TextDirection.ltr,
          child: Scaffold(body: SafeArea(child: SizedBox())),
        ),
      ),
    ));
    await tester.pumpWidget(_wrapEn(state, ProjectPage(project: p)));
    await tester.pumpAndSettle();

    expect(find.text(tr(profileFor(ProjectType.tool).runAll)), findsOneWidget);
    await expectLater(find.byType(ProjectPage),
        matchesGoldenFile('goldens/kind-tool-fresh-en.png'));
  });

  test('كل نوع يخرج مخرجًا بكلامه: اللعبة لاعب، والأداة مهمة', () async {
    final game = await _runDemo(ProjectType.game);
    final tool = await _runDemo(ProjectType.tool);
    String out(Project p, String id) =>
        p.stages.firstWhere((s) => s.deptId == id).output;
    expect(out(game, 'design'), contains('اللاعب'));
    expect(out(game, 'code'), contains('شاشة اللعب'));
    expect(out(tool, 'design'), isNot(contains('اللاعب')));
    expect(out(tool, 'design'), contains('أداة'));
    expect(out(tool, 'audio'), contains('لا تحتاج صوتًا'));
  });
}
