import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'l10n.dart';
import 'lock.dart';
import 'store.dart';
import 'theme.dart';
import 'ui/home_page.dart';
import 'ui/about_page.dart';
import 'ui/lock_page.dart';
import 'ui/onboarding_page.dart';
import 'ui/splash_page.dart';
import 'ui/settings_page.dart';

const String kVersion = '1.11.10';

/// رقم البناء في pubspec — يُستخدم عند التشغيل المحلي بلا CI.
const int kBuildNumber = 56;

/// رقم البناء اللي انبنى فيه هذا الـAPK فعلًا. CI بيمرّره بـ--dart-define
/// (نفس رقم التشغيل الذي يحدث versionCode ووسم الإصدار)، فالسطر اللي بيشوفه
/// هو رقمه الحقيقي، لا رقم مكتوب في الكود قد يُنسى تحديثه.
const int kCompiledBuild =
    int.fromEnvironment('BUILD_NUMBER', defaultValue: kBuildNumber);

/// تاريخ الإصدار الظاهر — يتحدّث مع كل إصدار.
// l10n:data
const String kBuildDate = '١٥ كانون الأول ٢٠٢٦';

/// سطر البناء الظاهر: الرقم من kCompiledBuild، فما بيقدر يسبق البناء.
String buildLine() => tr('بناء ${numText(kCompiledBuild)} · ${tr(kBuildDate)}');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState(StudioStore());
  await state.load();
  final lock = LockStore();
  final locked = await lock.isEnabled();
  runApp(StudioApp(state: state, lock: lock, locked: locked));
}

class StudioApp extends StatelessWidget {
  final AppState state;
  final LockStore? lock;
  final bool locked;
  const StudioApp({super.key, required this.state, this.lock, this.locked = false});

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: AnimatedBuilder(
        animation: state,
        builder: (context, _) {
          final lang = state.settings.language;
          appLanguage = lang;
          final rtl = lang != 'en';
          return MaterialApp(
        title: tr('استوديو الألعاب'),
        debugShowCheckedModeBanner: false,
        locale: Locale(lang),
        builder: (context, child) => Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: child ?? const SizedBox.shrink(),
        ),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: studioTheme(),
        home: SplashPage(
          next: locked && lock != null
              ? LockPage(next: const Shell(), store: lock!)
              : const Shell(),
        ),
          );
        },
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  bool _noticeShown = false;

  void _maybeShowDataNotice(AppState app) {
    if (_noticeShown || app.dataNotice.isEmpty) return;
    _noticeShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('بيانات محفوظة تحتاج انتباهك')),
          content: Text(app.dataNotice),
          actions: [
            FilledButton(
              onPressed: () {
                app.acknowledgeDataNotice();
                Navigator.pop(ctx);
              },
              child: Text(tr('فهمت')),
            ),
          ],
        ),
      );
    });
  }

  // الصفحات ليست const عمدًا: اللغة تُقرأ من متغيّر عام (tr)، ولو كانت
  // الصفحة const لما أُعيد بناؤها عند تبديل اللغة وبقيت «عن الاستوديو»
  // عربية. مثيلات جديدة كل بناء تُبقي الحالة (نفس النوع بلا مفتاح)
  // وتعيد رسم النصوص باللغة الحالية.
  // (انظر التعليق أعلاه: لا const هنا حتى تتبدل كل الصفحات مع اللغة.)
  List<Widget> get _pages => [HomePage(), SettingsPage(), AboutPage()];

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    _maybeShowDataNotice(app);
    if (!app.onboarded && app.projects.isEmpty) {
      return const OnboardingPage();
    }
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: IndexedStack(index: _tab, children: _pages)),
            const PrivacyLine(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
              icon: Icon(Icons.grid_view_rounded), label: tr('الاستوديو')),
          NavigationDestination(
              icon: Icon(Icons.key_rounded), label: tr('المفاتيح')),
          NavigationDestination(
              icon: Icon(Icons.info_outline_rounded),
              label: tr('عن الاستوديو')),
        ],
      ),
    );
  }
}
