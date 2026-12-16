// الحلقة لا تدور: توقيع متكرر = توقف وبيان، ومحاولة بلا كوميت ليست محاولة.
import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/blueprint.dart';
import 'package:game_studio/engine.dart';

const _logA = '''
2026-12-16T09:01:00Z   error - calculator_engine.dart:162:16 - The method 'sinh' isn't defined for the type 'CalculatorEngine'. Try correcting the name to the name of an existing method, or defining a method named 'sinh'. - undefined_method
2026-12-16T09:01:00Z   error - calculator_engine.dart:164:16 - The method 'cosh' isn't defined for the type 'CalculatorEngine'. - undefined_method
''';

const _logB = '''
2026-12-16T09:20:00Z   error - calculator_engine.dart:210:9 - The method 'sinh' isn't defined for the type 'CalculatorEngine'. - undefined_method
2026-12-16T09:20:00Z   error - calculator_engine.dart:212:9 - The method 'cosh' isn't defined for the type 'CalculatorEngine'. - undefined_method
''';

const _logC = '''
2026-12-16T09:30:00Z   error - main.dart:11:5 - Undefined name 'x'. - undefined_identifier
''';

void main() {
  test('نفس الأخطاء في أسطر أخرى = نفس التوقيع', () {
    final a = failureSignature(analyzeNoteFromLog(_logA));
    final b = failureSignature(analyzeNoteFromLog(_logB));
    expect(a, isNotEmpty);
    expect(a, b, reason: 'تغيّر أرقام الأسطر لا يعني تغيّر العطل');
  });

  test('خطأ مختلف = توقيع مختلف', () {
    final a = failureSignature(analyzeNoteFromLog(_logA));
    final c = failureSignature(analyzeNoteFromLog(_logC));
    expect(a, isNot(c));
  });

  test('ملاحظة الإصلاح تشرح أن الدالة غير الموجودة تُنفَّذ لا تُستورد', () {
    final note = analyzeNoteFromLog(_logA);
    expect(note, contains('undefined_method'));
    expect(note, contains('نفّذه أنت'));
    expect(note, contains('sinh'));
    expect(note, contains('(exp(x) - exp(-x)) / 2'));
    expect(note, contains('tanh'));
  });

  test('خطأ ليس «غير معرّف» لا يُضاف له توجيه الأسماء', () {
    final note = analyzeNoteFromLog(
        '2026-12-16T09:30:00Z   error - main.dart:11:5 - The argument type int can\'t be assigned to String - argument_type_not_assignable');
    expect(note, isNot(contains('نفّذه أنت')));
  });

  test('رسالة التكرار تسمّي الخطأ المتكرر ولا تدّعي محاولة جديدة', () {
    final msg = repeatedFailureMessage(analyzeNoteFromLog(_logA));
    expect(msg, contains('نفس الخطأ'));
    expect(msg, contains('sinh'));
    expect(msg, isNot(contains('محاولة ٥')));
  });

  test('مخطط قديم بغرض طويل يُقرأ بديلًا', () {
    final old = {
      'appName': 'scientific calculator',
      'template': 'أداة',
      'direction': 'داكن هادئ',
      'primary': '#1E90FF',
      'palette': ['#0A1F44'],
      'radius': 16,
      'spacing': 8,
      'screens': [
        {'name': 'الشاشة الرئيسية', 'purpose': 'ط' * 5000}
      ],
    };
    expect(Blueprint.fromJson(old).fallback, isTrue);
    final short = Map<String, dynamic>.from(old);
    short['screens'] = [
      {'name': 'الرئيسية', 'purpose': 'يحسب'}
    ];
    expect(Blueprint.fromJson(short).fallback, isFalse);
  });
}
