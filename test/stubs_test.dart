// كاشف المكان الفارغ: لا يُسمّى بناءٌ ناجحًا وفي وسطه شاشة فارغة.
import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/stubs.dart';

Map<String, String> _f(String code) => {'lib/main.dart': code};

void main() {
  test('نص «Placeholder» في واجهة = مكان فارغ', () {
    final f = findStubs(_f('''
class A extends StatelessWidget {
  Widget build(c) => const Center(child: Text('Globe Placeholder'));
}
'''));
    expect(f, isNotEmpty);
    expect(f.first.line, 2);
  });

  test('تعليق يعترف بالنقص = مكان فارغ', () {
    final f = findStubs(_f('''
Widget build(c) {
  // Placeholder for the 3-D globe
  return Container(color: Colors.black12);
}
'''));
    expect(f, isNotEmpty);
    expect(f.first.detail, contains('تعليق'));
  });

  test('ويدجت Placeholder نفسها = مكان فارغ', () {
    expect(findStubs(_f('Widget b(c) => const Placeholder(fallbackHeight: 80);')),
        isNotEmpty);
  });

  test('TODO و«قريبًا» و«not implemented» كلها تُكشف', () {
    for (final mark in ['// TODO: wire the API', "Text('Coming soon')", "Text('not implemented')", "Text('قريبًا')"]) {
      expect(findStubs(_f('Widget x(c) { $mark; return Container(); }')),
          isNotEmpty, reason: mark);
    }
  });

  test('كود حقيقي بلا علامات = نظيف', () {
    final f = findStubs(_f('''
class Counter extends StatefulWidget {
  const Counter({super.key});
  @override
  State<Counter> createState() => _CounterState();
}
class _CounterState extends State<Counter> {
  int n = 0;
  @override
  Widget build(BuildContext c) => Scaffold(
        body: Center(child: Text('count')),
        floatingActionButton: FloatingActionButton(
            onPressed: () => setState(() => n++), child: const Icon(Icons.add)),
      );
}
'''));
    expect(f, isEmpty);
  });

  test('«todos» في اسم لا تُحسب TODO', () {
    expect(findStubs(_f('final todos = <String>[];')), isEmpty);
  });

  test('ملفات غير Dart لا تُفحص', () {
    expect(findStubs({'README.md': 'placeholder'}), isEmpty);
  });

  test('الرسالة الصريحة تقول إن الشاشة مكان فارغ ولا تنشر', () {
    final f = findStubs(_f("Text('Placeholder')"));
    final msg = stubPlainMessage(f);
    expect(msg, contains('مكان فارغ'));
    expect(msg, contains('لن أنشر'));
  });

  test('ملاحظة الإصلاح تطلب تنفيذًا حقيقيًا بلا خدمة خارجية', () {
    final note = stubRepairNote(findStubs(_f("Text('Placeholder')")));
    expect(note, contains('تنفيذ حقيقي'));
    expect(note, contains('بلا خدمة خارجية'));
  });

  test('Airport Way: البوابة تجد الستة كلها', () {
    final issues = checkCompleteness(_airportFiles, design: _designAirport);
    final kinds = issues.map((i) => i.kind).toSet();
    expect(kinds.contains(CompletenessKind.placeholder), isTrue);
    expect(kinds.contains(CompletenessKind.missingScreen), isTrue,
        reason: 'شاشة موعودة بلا كود');
    expect(kinds.contains(CompletenessKind.liveClaim), isTrue,
        reason: 'ادعاء بيانات حية بلا شبكة');
    expect(kinds.contains(CompletenessKind.unusedSettings), isTrue,
        reason: 'إعدادات تُحفظ ولا تُقرأ');
    expect(kinds.contains(CompletenessKind.neverFilled), isTrue,
        reason: 'قائمة لا تُملأ');
    expect(kinds.contains(CompletenessKind.deadCode), isTrue);
    expect(stubPlainMessage(issues), contains('مكان فارغ'));
  });

  test('مشروع سليم: البوابة صامتة تمامًا', () {
    expect(checkCompleteness(_cleanFiles), isEmpty);
  });
}

// ---- البوابة الكاملة: نفس ما جُرّب على مشاريع حقيقية ----
const _airportFiles = {
  'games/airport/lib/main.dart': '''
import 'package:flutter/material.dart';
import 'screens/map_screen.dart';
void main() => runApp(const App());
class App extends StatelessWidget {
  Widget build(c) => MaterialApp(routes: {MapScreen.routeName: (_) => const MapScreen()});
}
''',
  'games/airport/lib/data_repository.dart': '''
import 'dart:io';
class DataRepository {
  Future<List<Aircraft>> loadAircraft() async {
    try {
      final f = File('aircraft_data.json');
      return [];
    } catch (_) {
      return [];
    }
  }
  Future<void> saveAircraft(List<Aircraft> l) async {}
}
''',
  'games/airport/lib/screens/map_screen.dart': '''
class MapScreen extends StatefulWidget {
  static const String routeName = '/map';
  Widget build(c) => Scaffold(
    body: Column(children: [
      // Placeholder for the 3-D globe
      Expanded(child: Container(color: Colors.black12,
          child: const Center(child: Text('Globe Placeholder')))),
      Expanded(child: ListView.builder(itemCount: 0, itemBuilder: (c, i) => null)),
    ]),
  );
}
''',
  'games/airport/lib/screens/filters_screen.dart': '''
class FiltersScreen extends StatefulWidget {
  Future<void> _saveFilters() async {
    final map = {'showCommercial': true, 'minAltitude': 0};
  }
  Widget build(c) => Scaffold(body: SwitchListTile(value: true, onChanged: (_) {}));
}
''',
  'games/airport/lib/screens/about_screen.dart': '''
class AboutScreen extends StatelessWidget {
  Widget build(c) => const Text('Data source: public flight-tracking APIs.');
}
''',
  'games/airport/pubspec.yaml': 'name: airport\ndependencies:\n  flutter:\n    sdk: flutter\n',
};

const _designAirport = '''
| # | Screen | Core Function |
|---|--------|----------------|
| 1 | **Splash / Loading** | logo |
| 2 | **Map Overview** | globe |
| 3 | **Aircraft Detail** | details |
| 4 | **Filters & Settings** | filters |
| 5 | **About / Help** | about |
''';

const _cleanFiles = {
  'games/calc/lib/main.dart': '''
import 'package:flutter/material.dart';
void main() => runApp(const CalcApp());
class CalcApp extends StatelessWidget {
  Widget build(c) => MaterialApp(home: const CalculatorScreen());
}
''',
  'games/calc/lib/screens/calculator_screen.dart': '''
class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}
class _CalculatorScreenState extends State<CalculatorScreen> {
  int value = 0;
  void increment() => setState(() => value++);
  @override
  Widget build(BuildContext c) => Scaffold(
        body: Center(child: Text('count')),
        floatingActionButton: FloatingActionButton(onPressed: increment),
      );
}
''',
  'games/calc/pubspec.yaml': 'name: calc\ndependencies:\n  flutter:\n    sdk: flutter\n',
};

