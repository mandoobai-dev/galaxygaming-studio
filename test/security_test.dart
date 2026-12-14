import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/security.dart';

void main() {
  test('https مقبول', () {
    expect(baseUrlProblem('https://api.example.com/v1'), isNull);
    expect(baseUrlProblem('  https://api.example.com/v1  '), isNull);
    expect(isSecureBaseUrl('https://openrouter.ai/api/v1'), isTrue);
  });

  test('http مرفوض بسبب واضح', () {
    final p = baseUrlProblem('http://api.example.com/v1');
    expect(p, isNotNull);
    expect(p, contains('https'));
    expect(isSecureBaseUrl('http://api.example.com/v1'), isFalse);
  });

  test('العنوان الفارغ أو الناقص مرفوض', () {
    expect(baseUrlProblem(''), isNotNull);
    expect(baseUrlProblem('   '), isNotNull);
    expect(baseUrlProblem('api.example.com'), isNotNull);
    expect(baseUrlProblem('https://'), isNotNull);
  });

  test('اسم مستخدم داخل العنوان مرفوض', () {
    expect(baseUrlProblem('https://user:pass@api.example.com'), isNotNull);
  });

  test('بروتوكولات أخرى مرفوضة', () {
    expect(baseUrlProblem('ftp://api.example.com'), isNotNull);
    expect(baseUrlProblem('ws://api.example.com'), isNotNull);
  });
}
