// الفصحى قاعدة: لا لهجة في نصوص الاستوديو، ولا في مطالبات التطبيقات المولَّدة.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/l10n.dart';
import 'package:game_studio/model.dart';

/// كلمات لهجية لا تظهر في نص يراه المستخدم.
const List<String> dialectWords = [
  'بدي', 'بدك', 'بدها', 'بدنا', 'منيح', 'هلق', 'هلأ', 'شو', 'ليش', 'منشان',
  'عشان', 'هيك', 'شوي', 'خلص', 'حدا', 'مش', 'كتير', 'هاد', 'هاي', 'هدول',
  'وين', 'لسا', 'بكرا', 'امبارح', 'بصير', 'بتصير', 'بيصير', 'تعا', 'هون',
  'بلكي', 'تاني', 'فيك', 'بتقدر', 'اللي', 'تبع', 'فاضي', 'فاضية', 'فاضيين', 'برضو', 'أوكي',
];

bool hasDialect(String text) {
  final tokens = RegExp(r'[\u0600-\u06FF]+')
      .allMatches(text)
      .map((m) => m.group(0)!)
      .toSet();
  return dialectWords.any(tokens.contains);
}

void main() {
  test('نصوص الواجهة في الجدولين بلا كلمات لهجية', () {
    final bad = <String>[];
    for (final e in enStrings.entries) {
      if (hasDialect(e.key)) bad.add(e.key);
    }
    for (final e in enPatterns.entries) {
      if (hasDialect(e.key)) bad.add(e.key);
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('لا نص واجهة في lib يحمل لهجة خارج التعليقات والمطالبات', () {
    final bad = <String>[];
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      for (final line in f.readAsLinesSync()) {
        if (line.trimLeft().startsWith('//')) continue;
        if (line.contains('// l10n:content')) continue;
        for (final m in RegExp(r"'([^'\n]*)'").allMatches(line)) {
          final t = m.group(1)!;
          if (!RegExp(r'[\u0600-\u06FF]').hasMatch(t)) continue;
          if (hasDialect(t)) bad.add('${f.path}: $t');
        }
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('مطالبة الأقسام التي تكتب واجهة تحمل قاعدة الفصحى', () {
    final p = Project(
      id: 'p', title: 'حاسبة', idea: 'حساب',
      createdAt: DateTime.utc(2026, 12, 16), stages: const [],
    );
    for (final id in ['code', 'art', 'quality']) {
      final prompt = buildUserPrompt(departmentById(id)!, p, const []);
      expect(prompt, contains('العربية الفصحى وحدها'), reason: id);
      expect(prompt, contains('لا «بدك»'), reason: id);
    }
    final audio = buildUserPrompt(departmentById('audio')!, p, const []);
    expect(audio, isNot(contains('ممنوع أي لهجة عامية')),
        reason: 'الصوت لا يكتب نصًّا يراه مستخدم التطبيق');
  });
}
