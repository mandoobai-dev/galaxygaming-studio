// اختبار التغطية: كل نص عربي ظاهر في التطبيق له مقابل إنجليزي.
//
// القاعدة:
// - نص ملفوف بـtr(...) لازم يكون له مقابل: مفتاح حرفي في enStrings، أو نمط في
//   enPatterns إذا كان فيه قيمة متغيّرة.
// - نص مكتوب فوقه أو في آخر سطره // l10n:data هو نص بيانات (اسم قسم، اسم أصل،
//   عنوان خانة) يُترجم عند عرضه، فلازم يكون له مقابل أيضًا.
// - نص مكتوب فوقه أو في آخر سطره // l10n:content محتوى مقصود بالعربية: مطالبات
//   المزوّدين، المخرجات التجريبية، نص المتجر والفيسبوك، وملفات GitHub المولّدة.
//   هذا لا يُترجم.
// - أي نص عربي آخر يفشل الاختبار، حتى لا يبقى نص بلا مقابل.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/l10n.dart';

class _Lit {
  _Lit(this.start, this.end, this.inner, this.spans);
  final int start;
  final int end;
  final String inner;
  final List<(int, int)> spans;
}

bool _hasArabic(String s) => s.runes.any((r) => r >= 0x0600 && r <= 0x06FF);

/// هل في النص عربي خارج القيم المتغيّرة؟ النص الذي كل عربيته داخل tr(...)
/// ليس نصًا عربيًا في الواجهة.
bool _arabicOutside(String inner) {
  var i = 0;
  final out = StringBuffer();
  while (i < inner.length) {
    final c = inner[i];
    if (c == '\\') {
      i += 2;
      continue;
    }
    if (c == r'$') {
      if (inner.startsWith(r'${', i)) {
        var k = i + 2;
        var depth = 1;
        while (k < inner.length && depth > 0) {
          if (inner[k] == '{') depth++;
          if (inner[k] == '}') depth--;
          k++;
        }
        i = k;
      } else {
        var k = i + 1;
        while (k < inner.length && RegExp(r'[A-Za-z0-9_]').hasMatch(inner[k])) {
          k++;
        }
        i = k;
      }
      continue;
    }
    out.write(c);
    i++;
  }
  return _hasArabic(out.toString());
}

/// يقرأ نصوص Dart من المصدر: يقفز التعليقات، ويفهم النص الثلاثي والـraw،
/// ويسجّل مواضع ${...} و$name، ثم يعيد فحص ما داخل القيم المتغيّرة أيضًا.
List<_Lit> _scan(String src, [int offset = 0]) {
  final out = <_Lit>[];
  var i = 0;
  final n = src.length;
  while (i < n) {
    final c = src[i];
    if (c == '/' && i + 1 < n && src[i + 1] == '/') {
      final j = src.indexOf('\n', i);
      i = j < 0 ? n : j;
      continue;
    }
    if (c == '/' && i + 1 < n && src[i + 1] == '*') {
      final j = src.indexOf('*/', i + 2);
      i = j < 0 ? n : j + 2;
      continue;
    }
    if (c == "'" || c == '"') {
      final raw = i > 0 &&
          src[i - 1] == 'r' &&
          (i < 2 || !RegExp(r'[A-Za-z0-9_$]').hasMatch(src[i - 2]));
      final start = raw ? i - 1 : i;
      final rec = _readString(src, i, raw);
      if (rec == null) {
        i++;
        continue;
      }
      out.add(_Lit(start + offset, rec.$1 + offset, rec.$2, rec.$3));
      i = rec.$1;
      continue;
    }
    i++;
  }
  return out;
}

(int, String, List<(int, int)>)? _readString(String src, int i, bool raw) {
  final q = src[i];
  final triple = src.startsWith(q * 3, i);
  final delim = triple ? q * 3 : q;
  var j = i + delim.length;
  final buf = StringBuffer();
  final spans = <(int, int)>[];
  while (j < src.length) {
    if (src.startsWith(delim, j)) return (j + delim.length, buf.toString(), spans);
    final ch = src[j];
    if (!raw && ch == '\\') {
      buf.write(src.substring(j, j + 2));
      j += 2;
      continue;
    }
    if (!raw && ch == r'$') {
      if (src.startsWith(r'${', j)) {
        var k = j + 2;
        var depth = 1;
        while (k < src.length && depth > 0) {
          final c2 = src[k];
          if (c2 == "'" || c2 == '"') {
            final rec = _readString(src, k, false);
            if (rec != null) {
              k = rec.$1;
              continue;
            }
          }
          if (c2 == '{') depth++;
          if (c2 == '}') depth--;
          k++;
        }
        buf.write(src.substring(j, k));
        spans.add((j + 2, k - 1));
        j = k;
      } else {
        var k = j + 1;
        while (k < src.length && RegExp(r'[A-Za-z0-9_]').hasMatch(src[k])) {
          k++;
        }
        buf.write(src.substring(j, k));
        j = k;
      }
      continue;
    }
    if (!triple && ch == '\n') return null;
    buf.write(ch);
    j++;
  }
  return null;
}

/// يفكّ تهريب نص Dart إلى قيمته وقت التشغيل.
String _unescape(String s) {
  final b = StringBuffer();
  var i = 0;
  while (i < s.length) {
    final c = s[i];
    if (c != '\\' || i + 1 >= s.length) {
      b.write(c);
      i++;
      continue;
    }
    switch (s[i + 1]) {
      case 'n':
        b.write('\n');
      case 't':
        b.write('\t');
      case 'r':
        b.write('\r');
      case '\\':
        b.write('\\');
      case "'":
        b.write("'");
      case '"':
        b.write('"');
      case r'$':
        b.write(r'$');
      default:
        b.write(s[i + 1]);
    }
    i += 2;
  }
  return b.toString();
}

/// يستبدل كل قيمة متغيّرة بـ«» حتى يقارن بالنمط.
String _toPattern(String inner) {
  final b = StringBuffer();
  var i = 0;
  while (i < inner.length) {
    final c = inner[i];
    if (c == '\\') {
      b.write(inner.substring(i, i + 2));
      i += 2;
      continue;
    }
    if (c == r'$') {
      if (inner.startsWith(r'${', i)) {
        var k = i + 2;
        var depth = 1;
        while (k < inner.length && depth > 0) {
          if (inner[k] == '{') depth++;
          if (inner[k] == '}') depth--;
          k++;
        }
        i = k;
      } else {
        var k = i + 1;
        while (k < inner.length &&
            RegExp(r'[A-Za-z0-9_]').hasMatch(inner[k])) {
          k++;
        }
        i = k;
      }
      b.write('«»');
      continue;
    }
    b.write(c);
    i++;
  }
  return b.toString();
}

bool _covered(String rawInner) {
  final text = _unescape(rawInner);
  if (enStrings.containsKey(text)) return true;
  final pattern = _toPattern(rawInner);
  if (pattern.contains('«»')) return enPatterns.containsKey(pattern);
  return false;
}

bool _wrapped(String before) =>
    before.endsWith('tr(') ||
    before.endsWith('bilingual(') ||
    RegExp(r'tr\([^()]*$').hasMatch(before);

void main() {
  test('كل نص عربي ظاهر له مقابل إنجليزي', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.endsWith('l10n.dart'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

    final problems = <String>[];
    var checked = 0;

    for (final f in files) {
      final src = f.readAsStringSync();
      final lines = src.split('\n');
      final lits = _scan(src);

      String where(int start) =>
          '${f.path}:${'\n'.allMatches(src.substring(0, start)).length + 1}';
      String marksAt(int start) {
        final ln = '\n'.allMatches(src.substring(0, start)).length + 1;
        return '${ln >= 2 ? lines[ln - 2] : ''}\n${lines[ln - 1]}';
      }

      /// فحص نص واحد: ملفوف أو مُعلَّم.
      void checkOne(_Lit l, {required bool parentContent}) {
        if (parentContent) return;
        if (!_arabicOutside(l.inner)) return;
        final marks = marksAt(l.start);
        if (marks.contains('// l10n:content')) return;
        final isData = marks.contains('// l10n:data');
        final wrapped = _wrapped(src.substring(0, l.start).trimRight());
        final text = _unescape(l.inner);
        if (!wrapped && !isData) {
          problems.add('${where(l.start)} — بلا tr() وبلا علامة: '
              '${text.replaceAll('\n', '⏎')}');
          return;
        }
        checked++;
        if (!_covered(l.inner)) {
          problems.add('${where(l.start)} — بلا مقابل إنجليزي: '
              '${text.replaceAll('\n', '⏎')}');
        }
      }

      // النصوص المتلاصقة نص واحد وقت التشغيل.
      final groups = <List<_Lit>>[];
      for (final l in lits) {
        if (groups.isNotEmpty &&
            src.substring(groups.last.last.end, l.start).trim().isEmpty) {
          groups.last.add(l);
        } else {
          groups.add([l]);
        }
      }

      for (final g in groups) {
        if (!g.any((l) => _arabicOutside(l.inner))) {
          // عربي داخل قيم متغيّرة فقط: يُفحص ما في داخلها.
          for (final l in g) {
            for (final span in l.spans) {
              for (final n in _scan(src.substring(span.$1, span.$2), span.$1)) {
                checkOne(n, parentContent: false);
              }
            }
          }
          continue;
        }
        final marks = marksAt(g.first.start);
        final isContent = marks.contains('// l10n:content');
        final isData = marks.contains('// l10n:data');
        final wrapped = _wrapped(src.substring(0, g.first.start).trimRight());
        final text = _unescape(g.map((l) => l.inner).join());
        if (!isContent) {
          if (!wrapped && !isData) {
            problems.add('${where(g.first.start)} — بلا tr() وبلا علامة: '
                '${text.replaceAll('\n', '⏎')}');
          } else {
            checked++;
            if (!_covered(g.map((l) => l.inner).join())) {
              problems.add('${where(g.first.start)} — بلا مقابل إنجليزي: '
                  '${text.replaceAll('\n', '⏎')}');
            }
          }
        }
        // ما داخل القيم المتغيّرة: يُفحص، ويرث علامة content من الأب.
        for (final l in g) {
          for (final span in l.spans) {
            for (final n in _scan(src.substring(span.$1, span.$2), span.$1)) {
              checkOne(n, parentContent: isContent);
            }
          }
        }
      }
    }

    expect(problems, isEmpty,
        reason: 'نصوص بلا مقابل إنجليزي:\n${problems.join('\n')}');
    expect(checked, greaterThan(350),
        reason: 'الاختبار لازم يفحص نصوص الواجهة كلها، والعدد المقروء صغير');
  });

  test('الجدولان بلا نص عربي في القيم وبلا مواضع ناقصة', () {
    for (final e in enStrings.entries) {
      expect(e.value.trim(), isNotEmpty, reason: e.key);
      expect(_hasArabic(e.value), isFalse, reason: 'قيمة عربية: ${e.key}');
    }
    for (final e in enPatterns.entries) {
      expect(e.value.trim(), isNotEmpty, reason: e.key);
      expect(_hasArabic(e.value), isFalse, reason: 'قيمة عربية: ${e.key}');
      expect(e.key.contains('«»'), isTrue, reason: 'نمط بلا موضع: ${e.key}');
      expect(e.key.split('«»').length, e.value.split('«').length,
          reason: 'عدد المواضع لا يطابق: ${e.key}');
    }
  });

  test('النص ذو القيمة المتغيّرة يُترجم كاملًا', () {
    appLanguage = 'en';
    addTearDown(() => appLanguage = 'ar');
    expect(tr('التشغيل رقم 32 يبني الآن…'), 'Run 32 is building…');
    expect(tr('التشغيل رقم 32 بالانتظار…'), 'Run 32 is queued…');
    expect(tr('المزوّد: Claude · Anthropic'), 'Provider: Claude · Anthropic');
    expect(tr('اليوم: 3 · باقي 12'), 'Today: 3 · 12 left');
    expect(tr('نص ما له مقابل'), 'نص ما له مقابل');
  });

  test('نص القسم يترجم عند العرض، ومطالبة المزوّد تبقى عربية', () {
    appLanguage = 'en';
    addTearDown(() => appLanguage = 'ar');
    expect(tr('اكتب وثيقة تصميم اللعبة لهذا المشروع.'),
        'Write the game design document for this project.');
    expect(tr('مشروع جديد'), 'New project');
  });
}
