// كاشف المكان الفاضي: لا يُسمّى بناءٌ ناجحًا وفي وسطه شاشة فارغة.
import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/stubs.dart';

Map<String, String> _f(String code) => {'lib/main.dart': code};

void main() {
  test('نص «Placeholder» في واجهة = مكان فاضي', () {
    final f = findStubs(_f('''
class A extends StatelessWidget {
  Widget build(c) => const Center(child: Text('Globe Placeholder'));
}
'''));
    expect(f, isNotEmpty);
    expect(f.first.line, 2);
  });

  test('تعليق يعترف بالنقص = مكان فاضي', () {
    final f = findStubs(_f('''
Widget build(c) {
  // Placeholder for the 3-D globe
  return Container(color: Colors.black12);
}
'''));
    expect(f, isNotEmpty);
    expect(f.first.what, contains('تعليق'));
  });

  test('ويدجت Placeholder نفسها = مكان فاضي', () {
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

  test('الرسالة الصريحة تقول إن الشاشة مكان فاضي ولا تنشر', () {
    final f = findStubs(_f("Text('Placeholder')"));
    final msg = stubPlainMessage(f);
    expect(msg, contains('مكان فاضي'));
    expect(msg, contains('لن أنشر'));
  });

  test('ملاحظة الإصلاح تطلب تنفيذًا حقيقيًا بلا خدمة خارجية', () {
    final note = stubRepairNote(findStubs(_f("Text('Placeholder')")));
    expect(note, contains('تنفيذ حقيقي'));
    expect(note, contains('بلا خدمة خارجية'));
  });
}
