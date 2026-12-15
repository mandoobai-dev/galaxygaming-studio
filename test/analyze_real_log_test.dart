// الصيغة الحقيقية من سجل GitHub Actions (مأخوذة من تشغيل فعلي)، لا صيغة مخترعة.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';

const _real = '''
2026-12-15T06:40:27.8777408Z ##[group]Run dart analyze --no-fatal-warnings lib
2026-12-15T06:40:28.1377900Z Analyzing lib...
2026-12-15T06:40:34.0370650Z 
2026-12-15T06:40:34.0371911Z   error - main.dart:11:15 - The method 'GameState2' isn't defined for the type 'App'. Try correcting the name to the name of an existing method, or defining a method named 'GameState2'. - undefined_method
2026-12-15T06:40:34.0373317Z warning - main.dart:3:8 - Unused import: 'game_state.dart'. Try removing the import directive. - unused_import
2026-12-15T06:40:34.0374786Z    info - main.dart:1:1 - 'package:flutter/material.dart' is deprecated. - deprecated_member_use
2026-12-15T06:40:34.0375954Z 
2026-12-15T06:40:34.0376276Z 3 issues found.
2026-12-15T06:40:34.0380000Z ##[error]Process completed with exit code 3.
''';

void main() {
  test('صيغة dart analyze الحقيقية تُقرأ: error - path:line:col - message - code', () {
    final note = analyzeNoteFromLog(_real);
    expect(note, isNotEmpty);
    expect(note, contains('lib/main.dart:11:15'));
    expect(note, contains("GameState2"));
    expect(note, contains('undefined_method'));
    expect(note, contains('أصلح كل خطأ'));
    expect(note, isNot(contains('2026-12-15T')));
  });

  test('التحذيرات والملاحظات لا تدخل الملاحظة — البوابة على الأخطاء فقط', () {
    final note = analyzeNoteFromLog(_real);
    expect(note, isNot(contains('unused_import')));
    expect(note, isNot(contains('deprecated_member_use')));
  });

  test('الشكل النقطي القديم يبقى مقروءًا', () {
    const dotted = '  error • Undefined name x • lib/a.dart:4:3 • undefined_identifier';
    final note = analyzeNoteFromLog(dotted);
    expect(note, contains('lib/a.dart:4:3'));
    expect(note, contains('Undefined name x'));
  });

  test('سجل حقيقي محفوظ على القرص يُقرأ كما يقرأه التطبيق', () {
    final f = File('/tmp/anprobe/analyze2.log');
    if (!f.existsSync()) {
      markTestSkipped('real log not present on this machine');
      return;
    }
    final note = analyzeNoteFromLog(f.readAsStringSync());
    // ignore: avoid_print
    print('NOTE-FROM-REAL-LOG:\n$note');
    expect(note, contains('lib/main.dart:11:15'));
    expect(note, contains('GameState2'));
  });
}
