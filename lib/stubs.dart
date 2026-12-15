// كاشف «المكان الفاضي»: يمنع أن يُسمّى البناء نجاحًا وفي وسطه شاشة فارغة.
//
// القاعدة: أي أثر لشاشة أو زر أو نص مكان فاضي = القسم لم ينتهِ بعد.
// لا نعتمد على التحليل (dart analyze) لأنه لا يرى المعنى: صندوق رمادي
// مكتوب فيه «Placeholder» يمرّ من كل الفحوص التقنية ويبقى تطبيقًا فارغًا.

import 'l10n.dart';

/// أثر واحد لمكان فاضي، بمكانه في الملفات.
class StubFinding {
  final String file;
  final int line;
  final String what;
  const StubFinding(this.file, this.line, this.what);

  String get where => '$file:$line';
}

/// عبارات تدل على مكان فاضي — عربية وإنجليزية، بحروف صغيرة.
const List<String> stubMarks = [
  'placeholder',
  'coming soon',
  'not implemented',
  'not yet implemented',
  'todo',
  'fixme',
  'lorem ipsum',
  'قريبًا', // l10n:content — نمط كشف في كود مولّد
  'قريبا', // l10n:content — نمط كشف في كود مولّد
  'غير منفّذ', // l10n:content — نمط كشف في كود مولّد
  'غير منفذ', // l10n:content — نمط كشف في كود مولّد
  'مكان فاضي', // l10n:content — نمط كشف في كود مولّد
  'مؤقتًا', // l10n:content — نمط كشف في كود مولّد
];

/// يفحص ملفات المشروع (مسار ← محتوى) ويرجّع كل أثر مكان فاضي.
/// يتجاهل الملفات غير Dart، والتعليقات التوثيقية ليست استثناءً:
/// تعليق «// Placeholder for the 3-D globe» هو اعتراف صريح بالنقص.
List<StubFinding> findStubs(Map<String, String> files) {
  final out = <StubFinding>[];
  for (final e in files.entries) {
    if (!e.key.endsWith('.dart')) continue;
    final lines = e.value.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final low = line.toLowerCase();
      // 1) نص ظاهر للمستخدم فيه عبارة مكان فاضي
      final isComment = low.trimLeft().startsWith('//') ||
          low.trimLeft().startsWith('*');
      for (final mark in stubMarks) {
        if (low.contains(mark)) {
          // 'todo' داخل كلمة مثل 'todos' لا تُحسب
          if (mark == 'todo' && !RegExp(r'\btodo\b').hasMatch(low)) continue;
          out.add(StubFinding(e.key, i + 1,
              isComment
                  // l10n:content — وصف داخلي في تقرير الفحص
                  ? 'تعليق يعترف بالنقص'
                  // l10n:content — وصف داخلي في تقرير الفحص
                  : 'نص مكان فاضي'));
          break;
        }
      }
      if (out.isNotEmpty && out.last.file == e.key && out.last.line == i + 1) {
        continue;
      }
      // 2) ويدجت Placeholder نفسها
      if (RegExp(r'\bPlaceholder\(').hasMatch(line)) {
        // l10n:content — وصف داخلي في تقرير الفحص
        out.add(StubFinding(e.key, i + 1, 'ويدجت Placeholder'));
      }
    }
  }
  return out;
}

/// ملاحظة إصلاح تُرسل إلى قسم البرمجة كما هي.
String stubRepairNote(List<StubFinding> findings) {
  final b = StringBuffer();
  // l10n:content — مطالبة مزوّد
  b.writeln('كودك يحتوي أماكن فاضية، والمشروع لا يُقبل بها:');
  for (final f in findings.take(12)) {
    b.writeln('- ${f.where} — ${f.what}');
  }
  // l10n:content — مطالبة مزوّد
  b.writeln('استبدل كل مكان فاضي بتنفيذ حقيقي يعمل بلا خدمة خارجية: '
      'بيانات محلية حقيقية داخل التطبيق، أو رسم فعلي، أو شاشة تقول للمستخدم '
      'بصراحة ما الذي تحتاجه الفكرة وما لا يستطيع التطبيق فعله الآن. '
      'لا تكتب كلمة placeholder ولا TODO ولا «قريبًا» ولا تترك حاوية بلا محتوى.');
  return b.toString();
}

/// الرسالة الصريحة للمستخدم حين يبقى مكان فاضي بعد الإصلاح.
String stubPlainMessage(List<StubFinding> findings) {
  final first = findings.isEmpty ? '' : findings.first.where;
  return tr('لم أعتبر هذا البناء ناجحًا: الشاشة الرئيسية مكان فاضي. '
      'بقيت ${findings.length} نقطة فارغة في الكود (أولها $first)، '
      'ولن أنشر بناءً في وسطه صندوق فارغ.');
}
