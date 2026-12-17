// إصلاحات ملاحظات إبراهيم 2026-12-17 (studio-69):
// ١) «عن الاستوديو» تتبدل مع لغة التطبيق، ٢) قفل تنقل أثناء البناء،
// ٣) مرادفات شاشات المخطط («قصة القمر»)، ٤) طلب إصلاح نقطة واحدة بسقف،
// ٥) الثيم المعتمد مستعمل فعلًا لا مستورد فقط.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/blueprint.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/l10n.dart';
import 'package:game_studio/main.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/stubs.dart';
import 'package:game_studio/theme.dart';
import 'package:game_studio/ui/project_page.dart';

const _pubspec = '''
name: studio_game
dependencies:
  flutter:
    sdk: flutter
''';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({});
  final s = AppState(StudioStore());
  await s.load();
  s.onboarded = true;
  s.projects = [Project.create('قصة القمر', 'لعبة قفز')];
  return s;
}

Widget _shellApp(AppState state) => AppScope(
      state: state,
      child: AnimatedBuilder(
        animation: state,
        builder: (context, _) {
          appLanguage = state.settings.language;
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: Locale(appLanguage),
            theme: studioTheme(),
            builder: (context, child) => Directionality(
              textDirection:
                  appLanguage == 'en' ? TextDirection.ltr : TextDirection.rtl,
              child: child ?? const SizedBox.shrink(),
            ),
            home: const Shell(),
          );
        },
      ),
    );

Future<void> _loadFont() async {
  final f = File('assets/fonts/Cairo.ttf');
  if (!f.existsSync()) return;
  final loader = FontLoader('Cairo')
    ..addFont(Future.value(ByteData.view((await f.readAsBytes()).buffer)));
  await loader.load();
}

void main() {
  setUp(_loadFont);
  tearDown(() => appLanguage = 'ar');

  testWidgets('عن الاستوديو تتحول للإنجليزية عند تبديل لغة التطبيق',
      (tester) async {
    tester.view.physicalSize = const Size(420, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final state = await _state();
    await tester.pumpWidget(_shellApp(state));
    await tester.pumpAndSettle();

    await tester.tap(find.text('عن الاستوديو').last);
    await tester.pumpAndSettle();
    expect(find.text('عن الاستوديو'), findsWidgets);
    expect(find.text('الحدود'), findsWidgets);

    // تبديل اللغة كما يفعل زر المفاتيح: حفظ فوري وإشعار.
    await state.saveSettings(state.settings.copyWith(language: 'en'));
    await tester.pumpAndSettle();

    expect(find.text('About the studio'), findsWidgets);
    expect(find.text('Limits'), findsWidgets);
    await tester.scrollUntilVisible(find.text('The agent does it'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('The agent does it'), findsWidgets);
    await tester.scrollUntilVisible(
        find.text('Asset library and licenses'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('Asset library and licenses'), findsWidgets);
    expect(find.text('عن الاستوديو'), findsNothing);
    expect(find.text('الحدود'), findsNothing);
  });

  testWidgets('أثناء البناء التنقل مقفل مع رسالة واضحة', (tester) async {
    tester.view.physicalSize = const Size(420, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final state = await _state();
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: studioTheme(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ProjectPage(
            project: state.projects.first,
            debugPhase: 'building',
            debugMsg: 'التشغيل رقم 70 يبني الآن…',
          ),
        ),
      ),
    ));
    await tester.pump();

    final popFinder =
        find.byWidgetPredicate((w) => w is PopScope, skipOffstage: false);
    expect(popFinder, findsWidgets);
    final pop = tester.widget(popFinder.first) as PopScope;
    expect(pop.canPop, isFalse);
    expect(find.byIcon(Icons.lock_outline_rounded), findsWidgets);
    expect(find.textContaining('البناء جارٍ الآن'), findsWidgets);
  });

  test('بذرة قصة القمر: القائمة الرئيسية مبنية كقائمة اللعبة في main_menu',
      () {
    final issues = checkCompleteness(
      {
        'pubspec.yaml': _pubspec,
        'lib/main.dart': [
          "import 'package:flutter/material.dart';",
          "import 'screens/main_menu.dart';",
          'class App extends StatelessWidget {',
          '  const App({super.key});',
          '  @override',
          '  Widget build(BuildContext c) => const MaterialApp(home: MainMenuScreen());',
          '}',
        ].join('\n'),
        'lib/screens/main_menu.dart': [
          "import 'package:flutter/material.dart';",
          'class MainMenuScreen extends StatelessWidget {',
          '  const MainMenuScreen({super.key});',
          '  @override',
          "  Widget build(BuildContext c) => const Scaffold(body: Text('قائمة اللعبة'));",
          '}',
        ].join('\n'),
      },
      blueprintScreens: const [
        'القائمة الرئيسية',
        'شاشة اللعب',
        'الإعدادات',
        'المتجر',
      ],
    );
    final missing = issues
        .where((i) => i.kind == CompletenessKind.missingScreen)
        .map((i) => i.detail)
        .toList();
    expect(missing.where((d) => d.contains('القائمة الرئيسية')), isEmpty,
        reason: 'مرادف مبني لا يُرفض ظلمًا: $missing');
    // الشاشات الوهمية فعلًا ما زالت تُمسك.
    expect(missing.where((d) => d.contains('المتجر')), isNotEmpty,
        reason: 'متجر بلا أي دليل بناء يُمسك: $missing');
  });

  test('مرادفات: الشاشة الرئيسية وmain وhome نفس الشاشة', () {
    for (final title in ['الشاشة الرئيسية', 'القائمة الرئيسية', 'البداية']) {
      final issues = checkCompleteness(
        {
          'pubspec.yaml': _pubspec,
          'lib/main.dart':
              "import 'package:flutter/material.dart';\nclass HomePage extends StatelessWidget { const HomePage({super.key}); @override Widget build(BuildContext c) => const Scaffold(body: Text('ابدأ')); }",
        },
        blueprintScreens: [title, 'المتجر', 'الإعدادات', 'المساعدة'],
      );
      expect(
        issues.where((i) =>
            i.kind == CompletenessKind.missingScreen &&
            i.detail.contains(title)),
        isEmpty,
        reason: title,
      );
    }
  });

  test('بذرة نهاية اللعبة: انتهت اللعبة وGameOverDialog يمرّان، والمتجر يُمسك',
      () {
    Map<String, String> game(String endUi) => {
          'pubspec.yaml': _pubspec,
          'lib/main.dart': [
            "import 'package:flutter/material.dart';",
            'class App extends StatelessWidget {',
            '  const App({super.key});',
            '  @override',
            "  Widget build(BuildContext c) => const MaterialApp(home: Scaffold(body: Text('قائمة اللعبة')));",
            '}',
            endUi,
          ].join('\n'),
        };
    const blueprint = ['القائمة الرئيسية', 'شاشة اللعب', 'نهاية اللعبة', 'المتجر'];
    for (final endUi in [
      "class EndScreen extends StatelessWidget { const EndScreen({super.key}); @override Widget build(BuildContext c) => const Scaffold(body: Text('انتهت اللعبة')); }",
      "class GameOverDialog extends StatelessWidget { const GameOverDialog({super.key}); @override Widget build(BuildContext c) => const AlertDialog(title: Text('النتيجة')); }",
      "void showEnd(BuildContext c) => showDialog(context: c, builder: (_) => const AlertDialog(title: Text('انتهت اللعبة')));",
    ]) {
      final missing = checkCompleteness(game(endUi), blueprintScreens: blueprint)
          .where((i) => i.kind == CompletenessKind.missingScreen)
          .map((i) => i.detail)
          .toList();
      expect(missing.where((d) => d.contains('نهاية اللعبة')), isEmpty,
          reason: 'نهاية مبنية بمرادف/حوار لا تُرفض: $missing');
      expect(missing.where((d) => d.contains('المتجر')), isNotEmpty,
          reason: 'متجر بلا أي دليل ما زال يُمسك: $missing');
    }
  });

  test('عائلات شاشات شائعة بمرادفاتها لا تُرفض', () {
    const cases = {
      'شاشة الفوز': 'فزت',
      'شاشة الخسارة': 'خسرت',
      'شاشة النتيجة': 'النقاط',
      'الإيقاف المؤقت': 'استراحة',
      'الإعدادات': 'التفضيلات',
      'المستويات': 'اختر مرحلة',
      'التعليمات': 'كيف تلعب',
    };
    cases.forEach((title, ui) {
      final issues = checkCompleteness(
        {
          'pubspec.yaml': _pubspec,
          'lib/main.dart':
              "import 'package:flutter/material.dart';\nclass HomePage extends StatelessWidget { const HomePage({super.key}); @override Widget build(BuildContext c) => const Scaffold(body: Text('$ui')); }",
        },
        blueprintScreens: [title, 'المتجر', 'الملف الشخصي', 'المفضلة'],
      );
      expect(
        issues.where((i) =>
            i.kind == CompletenessKind.missingScreen &&
            i.detail.contains(title)),
        isEmpty,
        reason: '$title ← $ui',
      );
    });
  });

  test('ملاحظة إصلاح البوابة: نقطة واحدة وبسقف حجم آمن', () {
    final note = stubRepairNote([
      for (var i = 0; i < 20; i++)
        CompletenessIssue(CompletenessKind.placeholder, 'lib/a$i.dart', 1,
            'نص مكان فارغ ${'طويل ' * 100}'),
      const CompletenessIssue(CompletenessKind.themeIgnored,
          'lib/theme/app_theme.dart', 0, 'لا شاشة تستورد ملف السمة'),
    ]);
    // الأعلى أولوية وحدها (الثيم)، لا عشرون نقطة.
    expect(note, contains('AppTheme.theme()'));
    expect(note, isNot(contains('lib/a0.dart')));
    expect(note.length, lessThanOrEqualTo(stubRepairNoteMaxChars));
  });

  test('طلب إصلاح الكود مركّز وبسقف، وبلا بيان وورقة أسلوب', () {
    final p = Project.create('قصة القمر', 'لعبة قفز')
        .withStyleSheet('ورقة أسلوب طويلة ' * 500);
    final prompt = codeRepairPrompt(
        p, 'كود حالي ' * 5000, '- lib/main.dart نقطة واحدة ${'شرح ' * 500}');
    expect(prompt.length, lessThanOrEqualTo(codeRepairPromptMaxChars));
    expect(prompt, contains('نقطة واحدة'));
    expect(prompt, isNot(contains('ورقة أسلوب طويلة ورقة')));
  });

  test('الثيم: استيراد بلا استعمال يُمسك، واستعمال AppTheme يمرّ', () {
    Map<String, String> files(String main) => {
          'pubspec.yaml': _pubspec,
          'lib/theme/app_theme.dart':
              'class AppTheme { static Object theme() => Object(); }',
          'lib/main.dart': main,
        };
    final unused = checkCompleteness(
      files([
        "import 'package:flutter/material.dart';",
        "import 'theme/app_theme.dart';",
        'class App extends StatelessWidget { const App({super.key}); @override Widget build(BuildContext c) => MaterialApp(theme: ThemeData.light()); }',
      ].join('\n')),
      requireTheme: true,
    );
    expect(unused.where((i) => i.kind == CompletenessKind.themeIgnored),
        isNotEmpty);

    final used = checkCompleteness(
      files([
        "import 'package:flutter/material.dart';",
        "import 'theme/app_theme.dart';",
        'class App extends StatelessWidget { const App({super.key}); @override Widget build(BuildContext c) => MaterialApp(theme: AppTheme.theme()); }',
      ].join('\n')),
      requireTheme: true,
    );
    expect(used.where((i) => i.kind == CompletenessKind.themeIgnored),
        isEmpty);
  });

  test('مطالبة الإصلاح تحمل قاعدة الثيم المعتمد عند اعتماد المخطط', () {
    const bp = Blueprint(
      appName: 'قصة القمر',
      template: 'لعبة',
      direction: 'داكن هادئ',
      primary: '#1E90FF',
      palette: ['#0A1F44'],
      radius: 16,
      spacing: 8,
      screens: [BlueprintScreen(name: 'القائمة الرئيسية', purpose: 'يبدأ')],
    );
    final p = Project.create('قصة القمر', 'لعبة قفز')
        .withBlueprint(bp, approved: true);
    final prompt = codeRepairPrompt(p, 'void main() {}', '- أصلح الثيم');
    expect(prompt, contains("'theme/app_theme.dart'"));
    expect(prompt, contains('AppTheme.theme()'));
    expect(prompt, contains('الاستيراد بلا استعمال مرفوض'));
  });

  test('بذرة الإيقاف المؤقت: نصا إيقاف مشروعان يمران، وstub حقيقي يُمسك', () {
    final pause = checkCompleteness({
      'pubspec.yaml': _pubspec,
      'lib/screens/main_menu.dart': [
        "import 'package:flutter/material.dart';",
        'class MainMenu extends StatelessWidget { const MainMenu({super.key});',
        '  @override Widget build(BuildContext c) => Scaffold(body: Column(children: [',
        "    const Text('توقف مؤقتاً'),",
        "    ElevatedButton(onPressed: () {}, child: const Text('ابدأ اللعبة')),",
        '  ])); }',
      ].join('\n'),
      'lib/screens/pause_screen.dart': [
        "import 'package:flutter/material.dart';",
        'class PauseScreen extends StatelessWidget { const PauseScreen({super.key});',
        '  @override Widget build(BuildContext c) => Scaffold(body: Column(children: [',
        "    const Text('اللعبة متوقفة مؤقتاً'),",
        "    ElevatedButton(onPressed: () {}, child: const Text('متابعة')),",
        '  ])); }',
      ].join('\n'),
    });
    expect(
        pause.where((i) => i.kind == CompletenessKind.placeholder), isEmpty);

    final stub = checkCompleteness({
      'pubspec.yaml': _pubspec,
      'lib/screens/settings_screen.dart': [
        "import 'package:flutter/material.dart';",
        'class SettingsScreen extends StatelessWidget { const SettingsScreen({super.key});',
        '  @override Widget build(BuildContext c) => Scaffold(body: Center(',
        "    child: Text('الإعدادات غير منفذة حالياً'))); }",
      ].join('\n'),
    });
    expect(
        stub.where((i) => i.kind == CompletenessKind.placeholder), isNotEmpty);
  });

  test('بذرة primary المهجور: كود إبراهيم يُصلح حتميًا ولا يُمسّ AppTheme.primary', () {
    // من لعبة إبراهيم المولدة 2026-12-17 حرفيًا (main_menu/level_screen/pause_screen).
    const menu = '''
ElevatedButton(
  style: ElevatedButton.styleFrom(
    primary: AppTheme.color2,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTheme.radius),
    ),
    padding: const EdgeInsetsDirectional.all(16),
  ),
  onPressed: () {},
  child: const Text('ابدأ اللعب'),
)
''';
    final fixed = fixDeprecatedApis(menu);
    expect(fixed, contains('backgroundColor: AppTheme.color2'));
    expect(fixed, isNot(contains('primary:')));
    expect(fixed, contains('AppTheme.radius'));

    // AppTheme.primary وprimaryColor خارج styleFrom لا يُمسان.
    const themeUse = "AppBar(backgroundColor: AppTheme.primary, "
        "title: Text('القائمة الرئيسية'))";
    expect(fixDeprecatedApis(themeUse), themeUse);
    const themeData = 'ThemeData(primaryColor: primary)';
    expect(fixDeprecatedApis(themeData), themeData);

    // onPrimary وwithOpacity، وهدف موجود أصلًا لا يتكرر.
    expect(
        fixDeprecatedApis(
            'TextButton.styleFrom(onPrimary: Colors.white)'),
        contains('foregroundColor: Colors.white'));
    expect(fixDeprecatedApis('Colors.black.withOpacity(0.5)'),
        'Colors.black.withValues(alpha: 0.5)');
    final both = fixDeprecatedApis(
        'ElevatedButton.styleFrom(primary: Colors.red, backgroundColor: Colors.blue)');
    expect(both, contains('backgroundColor: Colors.blue'));
    expect(both, isNot(contains('primary:')));
    expect('backgroundColor'.allMatches(both).length, 1);

    // التجميع نفسه يطبّق الإصلاح: planRepoFiles لا يسلّم primary: للبناء.
    final plan = planRepoFiles(
        '### lib/main.dart\n```dart\n$menu\n```', 'seed-game');
    final main = plan.files['games/seed-game/lib/main.dart'] ?? '';
    expect(main, contains('backgroundColor: AppTheme.color2'));
    expect(main, isNot(contains('primary:')));
  });

  test('قاعدة الواجهات الحديثة في التوليد والإصلاح، ورسالة الفشل تعرض الخطأ نفسه', () {
    expect(modernApiRule, contains('backgroundColor'));
    expect(modernApiRule, contains('ممنوع primary وonPrimary'));

    const log = '2026-12-17T20:54:31.0000000Z   error - screens/main_menu.dart:22:13 - '
        "The named parameter 'primary' isn't defined. - undefined_named_parameter\n"
        '2026-12-17T20:54:31.5243136Z Post job cleanup.\n'
        '2026-12-17T20:54:31.6105227Z [command]/usr/bin/git version\n';
    final note = analyzeNoteFromLog(log);
    expect(note, contains('lib/screens/main_menu.dart:22:13'));
    expect(note, contains('backgroundColor:'));

    // رسالة الاستنفاد: أخطاء المحلّل، لا ترويسة الملاحظة.
    final msg = autoFixExhaustedMessage(note);
    expect(msg, contains('main_menu.dart:22:13'));
    expect(msg, contains('undefined_named_parameter'));
    expect(msg, isNot(contains('هذه الأخطاء كما رجعت')));

    // السجل المعروض: الخطأ، لا ذيل التنظيف.
    final shown = buildLogForDisplay(log);
    expect(shown, contains('main_menu.dart:22:13'));
    expect(shown, isNot(contains('Post job cleanup')));
    expect(shown, isNot(contains('git version')));
  });
}
