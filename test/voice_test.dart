import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/voice.dart';

void main() {
  test('الجواب الكود بينتعرف عليه', () {
    const code = '''
import 'package:flutter/material.dart';
void main() {
  runApp(const MyApp());
}
class MyApp extends StatelessWidget {}
''';
    expect(looksLikeCode(code), isTrue);
  });

  test('النص العادي ما بينحسب كود', () {
    expect(looksLikeCode('وثيقة تصميم: الفكرة بجملة، الحلقة الأساسية، الاقتصاد.'),
        isFalse);
  });

  test('ملخص الكود بيقول إنه ملخص وما بيقرأ الكود', () {
    final s = codeSummary('void main() {\n  runApp(1);\n}\n// lib/main.dart');
    expect(s, contains('كود'));
    expect(s, contains('ملخّص') , skip: false);
    expect(s, contains('lib/main.dart'));
    expect(s.length, lessThan(400));
  });

  test('النص للقراءة بينشال منه الرموز والروابط', () {
    final t = cleanForSpeech('## عنوان\n**مهم** https://example.com/x `code`');
    expect(t, isNot(contains('#')));
    expect(t, isNot(contains('http')));
    expect(t, contains('رابط'));
  });

  test('النص الطويل بينقص قبل القراءة', () {
    final long = 'كلمة ' * 1000;
    expect(cleanForSpeech(long).length, lessThan(1300));
  });
}
