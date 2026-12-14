import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'store.dart';
import 'theme.dart';
import 'ui/home_page.dart';
import 'ui/limits_page.dart';
import 'ui/settings_page.dart';

const String kBuildLine = 'بناء ١ · ١٤ كانون الأول ٢٠٢٦';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState(StudioStore());
  await state.load();
  runApp(StudioApp(state: state));
}

class StudioApp extends StatelessWidget {
  final AppState state;
  const StudioApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: MaterialApp(
        title: 'استوديو الألعاب',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: studioTheme(),
        home: const Shell(),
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

  static const _pages = [HomePage(), SettingsPage(), LimitsPage()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _tab, children: _pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.grid_view_rounded), label: 'الاستوديو'),
          NavigationDestination(icon: Icon(Icons.key_rounded), label: 'المفاتيح'),
          NavigationDestination(
              icon: Icon(Icons.rule_rounded), label: 'الحدود'),
        ],
      ),
    );
  }
}
