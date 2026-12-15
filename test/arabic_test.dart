// العربية في الواجهة فصحى فقط. هذا الاختبار يمسك أي كلمة عامية تتسرّب.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// كلمات وأمارات عامية لا مكان لها في نصوص التطبيق.
const List<String> dialectMarkers = [
  'ما في',
  'ما بي',
  'ما بتر',
  'بدنا',
  'بدك',
  'بدو',
  'هاي',
  'هاد',
  'هال',
  'هلق',
  'شو ',
  'ليش',
  'منيح',
  'كتير',
  'هيك',
  'مو ',
  'عشان',
  'خلص',
  'زي ',
  'لسا',
  'رح ',
  'بس ',
  'كمان',
  'شغلة',
  'بتعرف',
  'بيصير',
  'بيطلع',
  'بتطلع',
  'بيوقف',
  'بيعمل',
  'بتعمل',
  'حط ',
  'شيل',
  'خلي',
  'ولا شي',
  'هالتلفون',
  // صيغ ظهرت فعلًا في التعديلات الأخيرة وما مسكها الفحص القديم.
  // ملاحظة: «حمّل الملف» و«جرّب» فصحى، فما بتنحظر؛ المنع للصيغة العامية نفسها
  // وللأفعال اللي بتبدأ بـ«بـ» (بيفتح، بتضغط…)، وهي علامة عامية لا فصحى.
  'نزّله وجرّبه',
  'نزّله وثبّته',
  'بيفتح',
  'بتفتح',
  'بتضغط',
  'بتلاقي',
  'بتشوف',
  'بتعرف',
];

/// نصوص الواجهة فقط: نتجاهل التعليقات، فهي ليست ما يقرأه المستخدم.
List<String> _uiStrings(String source) {
  final out = <String>[];
  for (final raw in source.split('\n')) {
    final line = raw.trimLeft();
    if (line.startsWith('//')) continue;
    for (final m in RegExp(r"'([^']*)'").allMatches(raw)) {
      out.add(m.group(1) ?? '');
    }
  }
  return out;
}

void main() {
  test('لا كلمات عامية في نصوص التطبيق', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final strings = _uiStrings(entity.readAsStringSync());
      for (final s in strings) {
        if (!RegExp(r'[\u0600-\u06FF]').hasMatch(s)) continue;
        for (final w in dialectMarkers) {
          // حدود الكلمة العربية: لا نطابق «بدو» داخل «بدون» ولا «هيك» داخل «هيكل».
          final re = RegExp(
              '(?<![\\u0600-\\u06FF])${RegExp.escape(w.trim())}(?![\\u0600-\\u06FF])');
          if (re.hasMatch(s)) {
            offenders.add('${entity.path}: «$w» → $s');
          }
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'عامية في النصوص:\n${offenders.join('\n')}');
  });
}
