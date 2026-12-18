// دمج قالب «قفزة النجم»: لعبة منصات بلمسة واحدة لا تُولَّد من الصفر،
// بل تبدأ من محرك القالب المختبر، والأقسام تكتب الهوية فقط (اسم، بطل،
// ألوان، أسماء مراحل، صعوبة، عدد مراحل، صوت من قائمة مغلقة)، والمحرك
// يولّد هندسة المراحل إجرائياً من بذرة وصعوبة بمنصات وحرّاس ونوابض
// ومناشير مضمونة ضمن المدىات وقابلة للإنهاء — فلا يغلط النموذج في
// إحداثيات لا يجيدها، ولا يُرفض محتوى بعد محاولات إصلاح. المدقق هنا
// مرآة مدقق القالب نفسه ويفحص المراحل المولّدة قبل البناء. الأفكار غير المنصات لا تمسّها
// هذه الوحدة إطلاقاً وتستمر بالتوليد الحالي كما هي.
//
// وحدة نقية بلا Flutter: تُختبر بسكربت Dart مستقل، وتستعملها المطالبات
// (engine.dart) وخطة البناء (github.dart) معاً.

import 'dart:convert';

import 'flagship_engine.dart';

/// مطابقة كلمات كاملة لا جزئية: «نقطة» ليست قطاً، و«بنية» ليست لوناً
/// بنياً، وshop ليست hop. النص يُقطَّع كلمات، وكل كلمة تُجرَّد من سوابق
/// عربية ملتصقة (ال/و/ب/ل) ولواحق خفيفة (ة/ات/ين، s/es/ing/ed) ثم
/// تُقارن كاملة بكلمة الكشف — فلا يمرّ جزء من كلمة أخرى أبداً.
String _normWord(String w) => w
    .toLowerCase()
    .replaceAll(RegExp(r'[ً-ٰٟ]'), '')
    .replaceAll(RegExp(r'[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي');

List<String> _wordsOf(String text) => [
      for (final m
          in RegExp(r'[0-9A-Za-zء-ي٠-٩]+').allMatches(text.toLowerCase()))
        _normWord(m.group(0)!),
    ];

/// كلمات تبدو مشتقة من كلمة كشف وليست هي: تُستبعد قبل التجريد.
const Set<String> _wordExclusions = {
  'بنيه', // بنية = تركيب، لا لون بني
  'اليه', // آلية = طريقة عمل، لا بطل آلي
  'طائره', 'طائرات', // طائرة، لا طائر
  'فارسيه', // فارسية، لا فارس
  'نقطه', 'نقاط', // نقطة/نقاط، لا قط
  'قطار', 'قطره', 'قطر',
  'برتقال', // فاكهة؛ اللون برتقالي
};

Set<String> _stemsOf(String token) {
  if (_wordExclusions.contains(token)) return {token};
  final out = <String>{token};
  var bases = <String>{token};
  // سوابق ملتصقة: ال وال وبال وبالل... طبقة أو طبقتان على الأكثر.
  for (var round = 0; round < 2; round++) {
    final next = <String>{};
    for (final b in bases) {
      for (final p in const ['وال', 'بال', 'فال', 'كال', 'لل', 'ال', 'و', 'ف', 'ب', 'ل', 'ك']) {
        if (b.length > p.length + 1 && b.startsWith(p)) {
          final rest = b.substring(p.length);
          if (!_wordExclusions.contains(rest)) next.add(rest);
        }
      }
    }
    if (next.isEmpty) break;
    bases = next;
    out.addAll(bases);
  }
  // لواحق خفيفة مرة واحدة على كل أساس.
  for (final b in [...out]) {
    for (final s in const ['ات', 'ين', 'ون', 'ان', 'ها', 'هم', 'ه', 'ي']) {
      if (b.length > s.length + 1 && b.endsWith(s)) {
        out.add(b.substring(0, b.length - s.length));
      }
    }
    for (final s in const ['ing', 'ed', 'es', 'er', 's']) {
      if (b.length > s.length + 2 && b.endsWith(s)) {
        var stem = b.substring(0, b.length - s.length);
        out.add(stem);
        // running → runn → run، hopping → hop
        if (stem.length > 2 &&
            stem[stem.length - 1] == stem[stem.length - 2]) {
          out.add(stem.substring(0, stem.length - 1));
        }
      }
    }
  }
  return out;
}

/// موضع أول كلمة كاملة تطابق إحدى كلمات الكشف، أو -1. الكلمة المفتاحية
/// نفسها تمر بالتجريد نفسه، فتطابق «القط» و«قطة» وcats ولا تطابق «نقطة».
int _wordAt(String text, List<String> hints) {
  final wanted = <String>{for (final h in hints) _normWord(h)};
  final words = _wordsOf(text);
  for (var i = 0; i < words.length; i++) {
    if (_wordExclusions.contains(words[i])) continue;
    if (_stemsOf(words[i]).any(wanted.contains)) return i;
  }
  return -1;
}

bool _hasWord(String text, List<String> hints) => _wordAt(text, hints) >= 0;

/// عبارة من كلمات متتابعة كاملة («لمسة واحدة»، «فوق المتوسطة»)،
/// بسوابق ملتصقة مسموحة على كل كلمة («اللمسة الواحدة»).
bool _hasPhrase(String text, String phrase) {
  final words = _wordsOf(text);
  final parts = _wordsOf(phrase);
  if (parts.isEmpty || words.length < parts.length) return false;
  final partStems = [for (final p in parts) {p}];
  for (var i = 0; i + parts.length <= words.length; i++) {
    var ok = true;
    for (var j = 0; j < parts.length; j++) {
      if (!_stemsOf(words[i + j]).any(partStems[j].contains)) {
        ok = false;
        break;
      }
    }
    if (ok) return true;
  }
  return false;
}

/// هل الفكرة لعبة منصات بلمسة واحدة؟ كشف نية واضح ومحافظ: لعبة فقط،
/// وعبارة منصات/لمسة واحدة صريحة، أو قفز مع مراحل/بطل/جري. فكرة تطبيق
/// أو أداة أو لعبة سباق/ألغاز/ذاكرة لا تفعّل القالب أبداً.
bool flagshipIntent({
  required bool isGame,
  required String idea,
  String title = '',
  String blueprintText = '',
}) {
  if (!isGame) return false;
  final text = '$title $idea $blueprintText';
  // l10n:content — كلمات كشف في فكرة المستخدم والمخطط المعتمد
  const strongPhrases = [
    'لمسة واحدة', 'لمسة وحده', 'platform game', 'one touch', // l10n:content
    'one tap', 'tap to jump',
  ];
  if (strongPhrases.any((p) => _hasPhrase(text, p))) return true;
  // l10n:content — كلمات كشف في فكرة المستخدم والمخطط المعتمد
  const strong = ['منصات', 'منصة', 'بلمسة', 'platformer'];
  if (_hasWord(text, strong)) return true;
  // l10n:content — كلمات كشف في فكرة المستخدم والمخطط المعتمد
  const jump = ['قفز', 'يقفز', 'تقفز', 'نط', 'jump', 'hop']; // l10n:content
  // l10n:content — كلمات كشف في فكرة المستخدم والمخطط المعتمد
  const runner = [
    'مراحل', 'مرحلة', 'بطل', 'يجري', 'جري', 'level', 'hero', // l10n:content
    'run', 'runner', 'coin', 'عملات', 'عملة', // l10n:content
  ];
  return _hasWord(text, jump) && _hasWord(text, runner);
}

/// نتيجة قراءة محتوى القالب من مخرج قسم البرمجة.
class FlagshipParse {
  final Map<String, dynamic>? content;
  final List<String> issues;
  const FlagshipParse(this.content, this.issues);
  bool get ok => content != null && issues.isEmpty;
}

/// هل مخرج قسم البرمجة محتوى قالب (لا كود Dart)؟
bool looksLikeFlagshipContent(String codeOutput) =>
    codeOutput.contains('"flagshipContent"');

/// يقرأ JSON المحتوى من مخرج القسم (قد يحيط به كلام أو سياج كود) ويفحصه.
/// أي نقص أو قيمة خارج المدى يرجع ملاحظات واضحة لإصلاحها، لا بناء مكسور.
FlagshipParse parseFlagshipContent(String codeOutput,
    {bool arabic = true,
    String ideaHint = '',
    String seedHint = '',
    String projectTitle = '',
    Map<String, String> deptColors = const {},
    String? deptSoundPack}) {
  final start = codeOutput.indexOf('{');
  final end = codeOutput.lastIndexOf('}');
  if (start < 0 || end <= start) {
    return FlagshipParse(null, [
      // l10n:content — ملاحظة إصلاح تصل قسم البرمجة
      arabic
          ? 'لا يوجد كائن JSON لمحتوى القالب في المخرج. أعد إخراج المحتوى وحده بصيغة JSON المطلوبة.' // l10n:content
          : 'No template content JSON object was found. Output the content JSON only, in the required format.',
    ]);
  }
  Object? decoded;
  try {
    decoded = jsonDecode(codeOutput.substring(start, end + 1));
  } catch (e) {
    return FlagshipParse(null, [
      // l10n:content — ملاحظة إصلاح تصل قسم البرمجة
      arabic
          ? 'JSON المحتوى غير صالح نحوياً ($e). أصلح الصيغة وأعد إخراجه كاملاً.' // l10n:content
          : 'The content JSON is not valid ($e). Fix the syntax and output it in full.',
    ]);
  }
  if (decoded is! Map) {
    return FlagshipParse(null, [
      // l10n:content — ملاحظة إصلاح تصل قسم البرمجة
      arabic
          ? 'محتوى القالب يجب أن يكون كائن JSON واحداً.'
          : 'Template content must be one JSON object.', // l10n:content
    ]);
  }
  final content = Map<String, dynamic>.from(decoded);
  if (content['flagshipContent'] != true) {
    return FlagshipParse(null, [
      // l10n:content — ملاحظة إصلاح تصل قسم البرمجة
      arabic
          ? 'ينقص الحقل "flagshipContent": true في أول المحتوى.' // l10n:content
          : 'The field "flagshipContent": true is missing.',
    ]);
  }
  final materialized = materializeFlagshipContent(content,
      arabic: arabic,
      ideaHint: ideaHint,
      seedHint: seedHint,
      projectTitle: projectTitle,
      deptColors: deptColors,
      deptSoundPack: deptSoundPack);
  return FlagshipParse(
      materialized, validateFlagshipContent(materialized, arabic: arabic));
}

double? _num(Object? v) => v is num ? v.toDouble() : null;

List<double>? _nums(Object? v, int min, int max) {
  if (v is! List || v.length < min || v.length > max) return null;
  final out = <double>[];
  for (final e in v) {
    final n = _num(e);
    if (n == null || !n.isFinite) return null;
    out.add(n);
  }
  return out;
}

/// بذرة ثابتة من فكرة صاحب المشروع نفسها: الفكرة نفسها تعطي المراحل
/// نفسها في كل بناء، وفكرة مختلفة تعطي مراحل مختلفة — لا من هوية
/// النموذج المتقلبة، فلا تتطابق هندسة فكرتين نسخ النموذج هويتهما،
/// ولا تتغير مراحل لعبة لأن النموذج غيّر اسم مرحلة. بلا فكرة (محتوى
/// قديم) تعود البذرة من الهوية كما كانت.
int flagshipSeed(Map<String, dynamic> c, {String seedHint = ''}) {
  final hint = seedHint.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (hint.isNotEmpty) {
    var hash = 2166136261;
    for (final unit in hint.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
  final explicit = _num(c['seed']);
  if (explicit != null && explicit.isFinite)
    return explicit.round() & 0x7fffffff;
  final names = _levelNames(c).join('|');
  final text = '${c['title']}|${c['heroName']}|$names|${c['difficulty']}';
  var hash = 2166136261;
  for (final unit in text.codeUnits) {
    hash ^= unit;
    hash = (hash * 16777619) & 0x7fffffff;
  }
  return hash == 0 ? 1 : hash;
}

List<String> _levelNames(Map<String, dynamic> c) {
  final out = <String>[];
  final rawNames = c['levelNames'];
  if (rawNames is List) {
    for (final n in rawNames) {
      final name = '$n'.trim();
      if (name.isNotEmpty) out.add(name);
    }
  }
  if (out.isEmpty && c['levels'] is List) {
    for (final raw in c['levels'] as List) {
      if (raw is Map) {
        final name = (raw['name'] ?? '').toString().trim();
        if (name.isNotEmpty) out.add(name);
      }
    }
  }
  return out;
}

List<String> _levelHints(Map<String, dynamic> c) {
  final out = <String>[];
  final rawHints = c['levelHints'];
  if (rawHints is List) {
    for (final h in rawHints) {
      out.add('$h'.trim());
    }
  }
  if (out.isEmpty && c['levels'] is List) {
    for (final raw in c['levels'] as List) {
      if (raw is Map) out.add((raw['hint'] ?? '').toString().trim());
    }
  }
  return out;
}

class _Rng {
  int _s;
  _Rng(int seed) : _s = seed & 0x7fffffff {
    if (_s == 0) _s = 1;
  }
  int _next() {
    _s = (_s * 1103515245 + 12345) & 0x7fffffff;
    return _s;
  }

  int range(int lo, int hi) => lo + _next() % (hi - lo + 1);
  bool chance(double p) => _next() / 0x7fffffff < p;
}

String _clampText(Object? v, int max, String fallback) {
  var text = (v ?? '').toString().trim();
  if (text.length < 2) text = fallback;
  if (text.length > max) text = text.substring(0, max).trim();
  return text;
}


/// أنواع بطل يرسمها المحرك فعلاً — الشكل يتبع الهوية لا اسمها فقط.
const List<String> flagshipHeroKinds = [
  'star', 'cat', 'robot', 'bird', 'knight', 'fox', 'rabbit', 'frog',
];

/// يستنتج نوع البطل من حقل صريح أو من كلمات اسم البطل والعنوان، حتى
/// يخرج القط قطاً والروبوت روبوتاً ولو لم يكتب النموذج النوع.
const Map<String, List<String>> _heroKindHints = {
  'cat': ['قط', 'قطط', 'هر', 'cat', 'kitten'],
  'robot': ['روبوت', 'آلي', 'robot', 'android'],
  'bird': ['طائر', 'طيور', 'عصفور', 'نورس', 'صقر', 'بومة', 'bird', 'owl'],
  'knight': ['فارس', 'محارب', 'knight'],
  'fox': ['ثعلب', 'fox'],
  'rabbit': ['أرنب', 'rabbit', 'bunny'],
  'frog': ['ضفدع', 'frog'],
  // النجم آخراً: ذكر النجوم في المشهد لا يجعل البطل نجماً إن ذُكر بطل آخر.
  'star': ['نجم', 'star'],
};

/// نوع بطل مذكور صراحة في فكرة المستخدم أو توجيهه أو ورقة أسلوبه: أول
/// ذكر كامل الكلمة يفوز حتمياً على heroKind النموذج، فلا يخرج «روبوت»
/// في الفكرة نجماً لأن النموذج كتب star (بذرة «ساعي البريد الفضائي»
/// على هاتف إبراهيم)، ولا تصير «نقطة» قطاً.
String? _ideaHeroKind(String ideaHint) {
  String? best;
  var bestAt = 1 << 30;
  for (final e in _heroKindHints.entries) {
    if (e.key == 'star') continue;
    final at = _wordAt(ideaHint, e.value);
    if (at >= 0 && at < bestAt) {
      bestAt = at;
      best = e.key;
    }
  }
  if (best != null) return best;
  return _hasWord(ideaHint, _heroKindHints['star']!) ? 'star' : null;
}

String flagshipHeroKind(Map<String, dynamic> c, {String ideaHint = ''}) {
  final fromIdea = _ideaHeroKind(ideaHint);
  if (fromIdea != null) return fromIdea;
  final explicit = '${c['heroKind'] ?? ''}'.trim().toLowerCase();
  if (flagshipHeroKinds.contains(explicit)) return explicit;
  final text = '${c['heroName']} ${c['title']}';
  for (final e in _heroKindHints.entries) {
    if (_hasWord(text, e.value)) return e.key;
  }
  return 'star';
}

/// لوحة من ألوان مذكورة بالاسم في الفكرة (بنفسجية وسماوية مثلاً):
/// تفوز حتمياً على ألوان النموذج الافتراضية، فلا تخرج لعبة طلب صاحبها
/// البنفسجي والسماوي زرقاء وخضراء لأن النموذج كتب لوحته المعتادة.
Map<String, String>? _ideaPalette(String ideaHint) {
  // [داكن، أساسي، فاتح] لكل لون مسمّى في الفكرة.
  const lexicon = <String, List<String>>{
    'بنفسج': ['#2A0A4A', '#7C3AED', '#C4B5FD'],
    'بنفسجية': ['#2A0A4A', '#7C3AED', '#C4B5FD'],
    'أرجواني': ['#2A0A4A', '#7C3AED', '#C4B5FD'],
    'أرجوانية': ['#2A0A4A', '#7C3AED', '#C4B5FD'],
    'purple': ['#2A0A4A', '#7C3AED', '#C4B5FD'],
    'سماوي': ['#06324A', '#00B4D8', '#90E0EF'],
    'سماوية': ['#06324A', '#00B4D8', '#90E0EF'],
    'cyan': ['#06324A', '#00B4D8', '#90E0EF'],
    'فيروزي': ['#053B3B', '#12B5A5', '#99F6E4'],
    'فيروزية': ['#053B3B', '#12B5A5', '#99F6E4'],
    'turquoise': ['#053B3B', '#12B5A5', '#99F6E4'],
    'كحلي': ['#0A1F44', '#1D4ED8', '#93C5FD'],
    'navy': ['#0A1F44', '#1D4ED8', '#93C5FD'],
    'أزرق': ['#0B2A5B', '#2563EB', '#93C5FD'],
    'زرقاء': ['#0B2A5B', '#2563EB', '#93C5FD'],
    'blue': ['#0B2A5B', '#2563EB', '#93C5FD'],
    'أخضر': ['#0B3D2E', '#22C55E', '#86EFAC'],
    'خضراء': ['#0B3D2E', '#22C55E', '#86EFAC'],
    'green': ['#0B3D2E', '#22C55E', '#86EFAC'],
    'برتقالي': ['#4A1E02', '#F97316', '#FDBA74'],
    'برتقالية': ['#4A1E02', '#F97316', '#FDBA74'],
    'orange': ['#4A1E02', '#F97316', '#FDBA74'],
    'أحمر': ['#450A0A', '#DC2626', '#FCA5A5'],
    'حمراء': ['#450A0A', '#DC2626', '#FCA5A5'],
    'red': ['#450A0A', '#DC2626', '#FCA5A5'],
    'وردي': ['#4A1942', '#EC4899', '#F9A8D4'],
    'pink': ['#4A1942', '#EC4899', '#F9A8D4'],
    'ذهبي': ['#3D2E02', '#D4A017', '#FDE68A'],
    'ذهبية': ['#3D2E02', '#D4A017', '#FDE68A'],
    'gold': ['#3D2E02', '#D4A017', '#FDE68A'],
    'أصفر': ['#3D3202', '#EAB308', '#FEF08A'],
    'صفراء': ['#3D3202', '#EAB308', '#FEF08A'],
    'yellow': ['#3D3202', '#EAB308', '#FEF08A'],
    'بني': ['#2B1A12', '#8B5E3C', '#D6B48C'],
    'brown': ['#2B1A12', '#8B5E3C', '#D6B48C'],
    'رمادي': ['#1F2937', '#6B7280', '#D1D5DB'],
    'gray': ['#1F2937', '#6B7280', '#D1D5DB'],
    'grey': ['#1F2937', '#6B7280', '#D1D5DB'],
  };
  // كلمات كاملة فقط: «بنية اللعبة» لا تصبغها بنية، و«عصير برتقال»
  // لا يصبغها برتقالية. أول لون مذكور هو الأساسي والثاني هو الثانوي.
  final found = <(int, List<String>)>[];
  final seen = <String>{};
  for (final e in lexicon.entries) {
    final at = _wordAt(ideaHint, [e.key]);
    if (at >= 0 && seen.add(e.value[1])) found.add((at, e.value));
  }
  // «ألوان بنية» لون، و«بنية المراحل» تركيب: السياق وحده يفرّق.
  if (_hasPhrase(ideaHint, 'ألوان بنية') || _hasPhrase(ideaHint, 'لون بني')) {
    final brown = lexicon['بني']!;
    if (seen.add(brown[1])) {
      found.add((_wordAt(ideaHint, const ['ألوان', 'لون']), brown));
    }
  }
  if (found.isEmpty) return null;
  found.sort((a, b) => a.$1.compareTo(b.$1));
  final primary = found.first.$2;
  final secondary = found.length > 1 ? found[1].$2 : primary;
  return {
    'skyTop': primary[0],
    'skyBottom': secondary[1],
    'ground': primary[0],
    'grass': secondary[1],
    'hero': '#E8EEF7',
    'scarf': secondary[1],
    'coin': '#FFD93B',
    'enemy': '#FF3355',
    'gate': secondary[2],
  };
}

/// لوحات هوية منسّقة: إن غابت الألوان أو نسخ النموذج لوحة المثال
/// الافتراضية، تُختار لوحة من بذرة الفكرة فتختلف اللعبة باختلافها.
const List<Map<String, String>> _identityPalettes = [
  {'skyTop':'#FF8C42','skyBottom':'#2B3A67','ground':'#5C3D2E','grass':'#E8A33D','hero':'#F2E3C9','scarf':'#C0392B','coin':'#FFD93B','enemy':'#8E6CC8','gate':'#FFE9A8'},
  {'skyTop':'#2A0A4A','skyBottom':'#00B4D8','ground':'#3A3A5E','grass':'#00F5D4','hero':'#C0C8D8','scarf':'#00E5FF','coin':'#FF5DA2','enemy':'#FF3355','gate':'#7CFC00'},
  {'skyTop':'#0B3D2E','skyBottom':'#7FB069','ground':'#2D4A22','grass':'#A7C957','hero':'#F4E285','scarf':'#BC4749','coin':'#FFD93B','enemy':'#6A4C93','gate':'#FFF3B0'},
  {'skyTop':'#3D0C02','skyBottom':'#E07A5F','ground':'#4A2C2A','grass':'#F2CC8F','hero':'#F4F1DE','scarf':'#81B29A','coin':'#FFC94D','enemy':'#5E503F','gate':'#FFE9A8'},
  {'skyTop':'#0A2463','skyBottom':'#3E92CC','ground':'#1D3557','grass':'#A8DADC','hero':'#F1FAEE','scarf':'#E63946','coin':'#FFD93B','enemy':'#457B9D','gate':'#FFF3B0'},
  {'skyTop':'#4A1942','skyBottom':'#C65D8F','ground':'#3B1F4E','grass':'#F2A7C3','hero':'#FFF0F5','scarf':'#FF8FA3','coin':'#FFD93B','enemy':'#7C5CD6','gate':'#FFE9A8'},
];

const Map<String, String> _examplePalette = {
  'skyTop':'#1B2A5E','skyBottom':'#4A3A8C','ground':'#3D2C63',
  'grass':'#37C978','hero':'#FFC94D','scarf':'#E5484D',
  'coin':'#FFD93B','enemy':'#7C5CD6','gate':'#FFE9A8',
};

/// أسماء مراحل المثال القديم: إن نسخها النموذج حرفياً لفكرة أخرى،
/// تُسقط وتعود أسماء مرقمة بدل ادعاء هوية لعبة سابقة.
const Set<String> _exampleLevelNames = {
  'الخطوة الأولى', 'الساحل', 'سلم الفنار', 'الغرفة المظلمة', 'القمة',
};

/// يحوّل هوية الأقسام إلى محتوى كامل: ينقّي الهوية ضمن مدىاتها (تقييد
/// لا رفض)، ويولّد هندسة المراحل إجرائياً من البذرة والصعوبة. أي هندسة
/// كتبها النموذج (محتوى قديم قبل هذا التطوير) تُستبدل بهندسة مضمونة،
/// وتبقى أسماء مراحله وتلميحاته — فمشروع قائم يكمل دون إعادة أقسامه.

/// لون أساسي مسمّى صراحة في الفكرة/التوجيه/الأسلوب، لإنقاذ هوية
/// المشاريع غير القالب أيضاً. null إن لم يُسمَّ لون.
String? ideaPrimaryColorHex(String hint) =>
    _ideaPalette(hint)?['skyBottom'];

/// اسم صريح في الفكرة/التوجيه: «اسم اللعبة X» أو «اسمها X» أو
/// «اسم البطل Y». يُقطع عند أول فاصلة أو رابط، ولا يتجاوز أربع كلمات.
String? _explicitName(String hint, List<String> markers,
    {int maxWords = 4}) {
  for (final marker in markers) {
    // علامة كاملة: «اسمه» داخل «اسمها» ليست علامة اسم بطل.
    var at = -1;
    var from = 0;
    while (true) {
      final hit = hint.indexOf(marker, from);
      if (hit < 0) break;
      final after = hit + marker.length;
      final boundedAfter = after >= hint.length ||
          !RegExp(r'[ء-يA-Za-z]').hasMatch(hint[after]);
      if (boundedAfter) {
        at = hit;
        break;
      }
      from = hit + 1;
    }
    if (at < 0) continue;
    var rest = hint.substring(at + marker.length).trim();
    rest = rest.replaceFirst(RegExp(r'^[:：\-–—]\s*'), '');
    final quoted =
        RegExp(r'^[«"“]([^»"”]{2,40})[»"”]').firstMatch(rest);
    if (quoted != null) return quoted.group(1)!.trim();
    rest = rest.split(RegExp(r'[،,؛;.:：\n]')).first.trim();
    // اقطع عند روابط الجملة حتى لا يبتلع الاسمُ بقيةَ الفكرة.
    for (final stop in const [
      ' وهي ', ' وهو ', ' حيث ', ' يجري ', ' يقفز ', ' يجمع ', ' يحرس ',
      ' يوصل ', ' يطير ', ' يسبح ', ' يعيش ', ' يسكن ', ' في ',
      ' على ', ' مع ', ' من ', ' إلى ', ' and ', ' where ', ' who ',
    ]) {
      final cut = rest.indexOf(stop);
      if (cut > 0) rest = rest.substring(0, cut).trim();
    }
    final words = rest.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final name = words.take(maxWords).join(' ').trim();
    if (name.length >= 2) return name;
  }
  return null;
}

/// عنوان لعبة/تطبيق صرّح به صاحب الفكرة أو التوجيه.
String? explicitIdeaTitle(String hint) => _explicitName(hint, const [
      'اسم اللعبة', 'اسم التطبيق', 'عنوان اللعبة', 'عنوانها', 'اسمها',
      'تسمى', 'تُسمى', 'called', 'titled',
    ]);

/// اسم بطل صرّح به صاحب الفكرة أو التوجيه.
String? explicitIdeaHeroName(String hint) => _explicitName(
      hint,
      const [
        'اسم البطل', 'البطل اسمه', 'بطلها اسمه', 'بطلها يدعى', 'اسمه',
        'hero named', 'hero is named',
      ],
      maxWords: 2,
    );

/// عناوين عامة أو منسوخة من القالب لا هوية فيها.
bool isGenericTitle(String title) {
  final t = _wordsOf(title).join(' ');
  if (t.length < 2) return true;
  const generic = {
    'قفزه النجم', 'star leap', 'لعبه', 'لعبه منصات', 'منصات', 'مغامره',
    'لعبتي', 'لعبه جديده', 'مشروع جديد', 'تطبيق', 'my game', 'game',
    'platformer', 'new game', 'untitled', 'بدون عنوان', 'flutter demo',
    'my app', 'تطبيقي', 'demo',
  };
  return generic.contains(t);
}

bool _isGenericHeroName(String name) {
  final t = _wordsOf(name).join(' ');
  if (t.length < 2) return true;
  const generic = {
    'النجم الصغير', 'little star', 'البطل', 'بطل', 'hero', 'النجم',
    'star', 'صديقي', 'my hero',
  };
  return generic.contains(t);
}

/// عدد مراحل صريح في فكرة المستخدم أو توجيهه (سبع مراحل / 7 مراحل)
/// يفوز على تخمين النموذج، حتى لا تُحصر لعبة طلب صاحبها سبع مراحل في ست.
int? _ideaLevelCount(String idea) {
  final t = idea.replaceAllMapped(
      RegExp(r'[٠-٩]'), (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m.group(0)!)}');
  final digit =
      RegExp(r'(\d+)\s*(?:مراحل|مرحلة|levels?|stages?)').firstMatch(t);
  if (digit != null) return int.parse(digit.group(1)!);
  const words = {
    'ثلاث': 3, 'أربع': 4, 'خمس': 5, 'ست': 6,
    'سبع': 7, 'ثمان': 8, 'تسع': 9, 'عشر': 10,
    'three': 3, 'four': 4, 'five': 5, 'six': 6, 'seven': 7,
    'eight': 8, 'nine': 9, 'ten': 10,
  };
  for (final e in words.entries) {
    if (_hasPhrase(t, '${e.key} مراحل') ||
        _hasPhrase(t, '${e.key} levels') ||
        _hasPhrase(t, '${e.key} stages')) {
      return e.value;
    }
  }
  return null;
}

/// صعوبة صريحة في الفكرة أو التوجيه تفوز على تخمين النموذج، بكلمات
/// كاملة: hardly ليست hard، و«ليست صعبة» ليست صعبة.
int? _ideaDifficulty(String idea) {
  var t = idea;
  // احذف النفي مع صفته حتى لا تُقرأ «ليست صعبة» صعبةً.
  // نفي فصيح وعامي (العامي بمهربات يونيكود حتى لا يظهر في نصوص التطبيق).
  t = t.replaceAll(
      RegExp('(ليست|ليس|غير|\\u0645\\u0648|\\u0645\\u0634|لا)'
          r'\s+(صعبة|صعب|سهلة|سهل|متوسطة|متوسط)'),
      ' ');
  t = t.replaceAll(
      RegExp(r'\b(not|never)\s+(very\s+)?(hard|easy|medium)\b',
          caseSensitive: false),
      ' ');
  if (_hasPhrase(t, 'فوق المتوسطة') ||
      _hasPhrase(t, 'فوق المتوسط') ||
      _hasPhrase(t, 'above medium')) {
    return 4;
  }
  if (_hasPhrase(t, 'صعبة جداً') ||
      _hasPhrase(t, 'صعبة جدا') ||
      _hasPhrase(t, 'very hard')) {
    return 5;
  }
  if (_hasWord(t, const ['صعب', 'hard'])) return 4;
  if (_hasWord(t, const ['متوسط', 'medium'])) return 3;
  if (_hasWord(t, const ['سهل', 'easy'])) return 2;
  return null;
}

bool _genericLevelName(String n) => RegExp(
        r'^(المرحلة|مرحلة|level)\s*(\d+|الأولى|الثانية|الثالثة|الرابعة|الخامسة|السادسة|السابعة|الثامنة|التاسعة|العاشرة|one|two|three|four|five|six|seven|eight)?$',
        caseSensitive: false)
    .hasMatch(n.trim());

/// أسماء مراحل من عالم الفكرة إن كتب النموذج أسماء عامة مرقمة، حتى
/// تختلف اللعبة بأسمائها لا بألوانها فقط.
List<String> _themedLevelNames(String title, int count, bool arabic) {
  final words = title
      .split(RegExp(r'\s+'))
      .where((w) => w.length >= 3)
      .toList();
  final world = words.isEmpty ? title : words.last;
  final hero = words.isEmpty ? title : words.first;
  const ar = ['بداية', 'طريق', 'جسر', 'برج', 'ممر', 'قلب', 'بوابة', 'قمة'];
  const en = ['Start', 'Road', 'Bridge', 'Tower', 'Passage', 'Heart', 'Gate', 'Peak'];
  return [
    for (var i = 0; i < count; i++)
      arabic
          ? '${ar[i % ar.length]} ${i.isEven ? world : hero}'
          : '${en[i % en.length]} of ${i.isEven ? world : hero}'
  ];
}

/// [ideaHint] فكرة صاحب المشروع وتوجيهه وورقة أسلوبه معاً — الإنقاذ
/// يراها كلها لا الفكرة وحدها. [seedHint] العنوان والفكرة فقط، حتى لا
/// تتغير هندسة المراحل بتغيّر توجيه. [deptColors]/[deptSoundPack] هوية
/// قسمي الفن والصوت: البرمجة تكتب قبلها في الترتيب، فتُحدَّث هويتها
/// منهما عند التركيب بدل أن تسبق هوية ناقصة بقية الأقسام.
Map<String, dynamic> materializeFlagshipContent(Map<String, dynamic> c,
    {bool arabic = true,
    String ideaHint = '',
    String seedHint = '',
    String projectTitle = '',
    Map<String, String> deptColors = const {},
    String? deptSoundPack}) {
  final difficultyRaw =
      (_ideaDifficulty(ideaHint) ?? _num(c['difficulty']) ?? 2).toDouble();
  final difficulty = difficultyRaw.round().clamp(1, 5);
  const sounds = {'none', 'soft', 'arcade'};
  // العنوان: اسم صريح في الفكرة/التوجيه يفوز إن خالفه النموذج، وعنوان
  // عام أو منسوخ يُستبدل بعنوان المشروع الذي كتبه صاحبه.
  final modelTitle = '${c['title'] ?? ''}'.trim();
  final namedTitle = explicitIdeaTitle(ideaHint);
  final title = _clampText(
      (namedTitle != null && namedTitle != modelTitle)
          ? namedTitle
          : isGenericTitle(modelTitle) && !isGenericTitle(projectTitle)
              ? projectTitle
              : modelTitle,
      40,
      arabic ? 'قفزة النجم' : 'Star Leap'); // l10n:content
  final colors = <String, dynamic>{};
  if (c['colors'] is Map) {
    for (final e in (c['colors'] as Map).entries) {
      if (flagshipColorFields.contains(e.key) &&
          RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch('${e.value}')) {
        colors['${e.key}'] = '${e.value}';
      }
    }
  }
  // ألوان قسم الفن تحدّث ألوان البرمجة: خانته هو، وكتبها بعدها.
  for (final e in deptColors.entries) {
    if (flagshipColorFields.contains(e.key) &&
        RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(e.value)) {
      colors[e.key] = e.value;
    }
  }
  var names = _levelNames(c);
  if (names.isNotEmpty &&
      names.every(_exampleLevelNames.contains) &&
      !title.contains('فنار')) {
    names = const [];
  }
  final hints = _levelHints(c);
  final countRaw = (_ideaLevelCount(ideaHint) ??
          _num(c['levelCount']) ??
          (names.isNotEmpty ? names.length : 5))
      .toDouble();
  final count = countRaw.round().clamp(1, 12);
  if (names.isEmpty || names.every(_genericLevelName)) {
    names = _themedLevelNames(title, count, arabic);
  } else if (names.length < count) {
    // أسماء النموذج أقل من عدد مراحل الفكرة (٥ أسماء لسبع مراحل):
    // تُستكمل بأسماء من عالم العنوان، لا «المرحلة ٦» عامة.
    final extra = _themedLevelNames(title, count, arabic);
    names = [
      ...names,
      for (final n in extra)
        if (!names.contains(n)) n,
    ].take(count).toList();
  }
  final seed = flagshipSeed(c,
      seedHint: seedHint.isNotEmpty ? seedHint : ideaHint);
  final ideaPalette = _ideaPalette(ideaHint);
  if (ideaPalette != null) {
    colors
      ..clear()
      ..addAll(ideaPalette);
  }
  final copiedExample = colors.length == _examplePalette.length &&
      _examplePalette.entries
          .every((e) => '${colors[e.key]}'.toUpperCase() == e.value);
  if (colors.isEmpty || copiedExample) {
    colors
      ..clear()
      ..addAll(_identityPalettes[seed % _identityPalettes.length]);
  }
  final heroKind = flagshipHeroKind(c, ideaHint: ideaHint);
  final explicitKind = '${c['heroKind'] ?? ''}'.trim().toLowerCase();
  const kindNamesAr = {
    'cat': 'قط صغير', 'robot': 'روبوت صغير', 'bird': 'طائر صغير',
    'knight': 'فارس صغير', 'fox': 'ثعلب صغير', 'rabbit': 'أرنب صغير',
    'frog': 'ضفدع صغير', 'star': 'النجم الصغير',
  };
  const kindNamesEn = {
    'cat': 'Little Cat', 'robot': 'Little Robot', 'bird': 'Little Bird',
    'knight': 'Little Knight', 'fox': 'Little Fox',
    'rabbit': 'Little Rabbit', 'frog': 'Little Frog', 'star': 'Little Star',
  };
  final kindName = arabic ? kindNamesAr[heroKind]! : kindNamesEn[heroKind]!;
  // اسم البطل: الصريح في الفكرة/التوجيه يفوز إن خالفه النموذج؛ وإن فاز
  // نوع بطل الفكرة على نوع النموذج فاسم النموذج من عالم آخر («نجم
  // السريع» لبطل روبوت) ويُستبدل؛ والعام أو الفارغ يأخذ اسم نوعه.
  final modelHero = '${c['heroName'] ?? ''}'.trim();
  final namedHero = explicitIdeaHeroName(ideaHint);
  final heroName = _clampText(
      (namedHero != null && namedHero != modelHero)
          ? namedHero
          : (explicitKind.isNotEmpty && explicitKind != heroKind) ||
                  _isGenericHeroName(modelHero)
              ? kindName
              : modelHero,
      24,
      kindName);
  return <String, dynamic>{
    'flagshipContent': true,
    'title': title,
    'heroName': heroName,
    'difficulty': difficulty,
    'heroKind': heroKind,
    // حزمة صوت قسم الصوت تحدّث ما كتبته البرمجة قبله.
    'soundPack': sounds.contains(deptSoundPack)
        ? deptSoundPack
        : sounds.contains(c['soundPack'])
            ? c['soundPack']
            : 'soft',
    if (colors.isNotEmpty) 'colors': colors,
    'seed': seed,
    'levels': generateFlagshipLevels(
      seed: seed,
      difficulty: difficulty,
      count: count,
      names: names,
      hints: hints,
      arabic: arabic,
    ),
  };
}

/// توليد مراحل مضمونة: مسار أرضي رئيسي بفجوات لا تتجاوز ١٤٠ (قدرة
/// القفزة ١٧٠ بهامش أمان)، وأخطار داخل مقاطعها بمدىات المدقق نفسها،
/// ومنصات عائمة ونوابض اختيارية فوق المسار لا تحجبه. الصعوبة وترتيب
/// المرحلة يدرّجان الفجوات والأخطار وسرعات الحرّاس، والبذرة تنوّع
/// الشكل بين فكرة وأخرى. كل مرحلة مولّدة تمر المدقق، والبوت في فحص
/// القالب الحاجب يثبت إنهاءها قبل بناء APK.
List<Map<String, dynamic>> generateFlagshipLevels({
  required int seed,
  required int difficulty,
  required int count,
  List<String> names = const [],
  List<String> hints = const [],
  bool arabic = true,
}) {
  final rng = _Rng(seed);
  final levels = <Map<String, dynamic>>[];
  for (var i = 0; i < count; i++) {
    final diff = (difficulty + (i >= 3 ? 1 : 0)).clamp(1, 5);
    final targetWidth = 1500 + i * 120 + rng.range(0, 200);
    final platforms = <List<num>>[
      [0, 460, 460, 80]
    ];
    final coins = <List<num>>[
      [300, 410]
    ];
    final spikes = <List<num>>[];
    final saws = <List<num>>[];
    final enemies = <List<num>>[];
    final springs = <List<num>>[];
    var x = 460;
    var segment = 0;
    while (x < targetWidth - 460) {
      final gap = 75 + rng.range(0, 15 + diff * 7); // حتى ١٢٥ كحد أقصى
      final segX = x + gap;
      final segW = 320 + rng.range(0, 200);
      platforms.add([segX, 460, segW, 80]);
      coins.add([x + gap ~/ 2, 380]);
      coins.add([segX + segW ~/ 2, 410]);
      // خطر واحد على الأكثر في المقطع، وبعيد عن حافتيه حتى تبقى القفزة
      // فوقه ممكنة دائماً. المرحلة الأولى تعليمية بلا حرّاس ولا مناشير.
      final roll = rng.range(0, 99);
      if (segment >= 1 && roll < 18 + diff * 6) {
        final spikeW = 65 + rng.range(0, 20);
        spikes.add([segX + 110, 434, spikeW, 26]);
      } else if (i >= 1 && segment >= 1 && roll < 34 + diff * 6) {
        final minX = segX + 70;
        final maxX = segX + segW - 70;
        if (maxX - minX >= 120) {
          enemies.add([
            (minX + maxX) ~/ 2,
            460,
            minX,
            maxX,
            35 + diff * 8 + rng.range(0, 15),
          ]);
        }
      } else if (i >= 2 && segment >= 2 && roll < 42 + diff * 5) {
        saws.add([segX + segW ~/ 2, 404, 40 + rng.range(0, 20), 0.3, 0]);
      }
      // منصة عائمة اختيارية بعملات ونابض على الأرض قبلها: مكافأة فوق
      // المسار الرئيسي، والأرض مستمرة تحتها فلا تحجب الطريق أبداً.
      if (i >= 1 && segment == 1 && segW >= 440 && rng.chance(0.8)) {
        // نابض على مسار الجري وقوس عملات فوقه: القذفة تهبط على نفس
        // المقطع الطويل، فلا فجوة ولا خطر في منطقة الهبوط.
        springs.add([segX + 70, 460]);
        coins.add([segX + 150, 300]);
        coins.add([segX + 230, 240]);
        coins.add([segX + 310, 300]);
      }
      x = segX + segW;
      segment++;
    }
    // المقطع الأخير آمن دائماً: لا خطر عند بوابة الهدف.
    final lastSegX = platforms
        .where((p) => p[1] == 460)
        .map((p) => p[0])
        .reduce((a, b) => a > b ? a : b);
    spikes.removeWhere((r) => r[0] >= lastSegX);
    saws.removeWhere((r) => r[0] >= lastSegX);
    enemies.removeWhere((r) => r[2] >= lastSegX);
    springs.removeWhere((r) => r[0] >= lastSegX);
    final width = x + 40;
    final name = i < names.length
        ? _clampText(names[i], 40,
            arabic ? 'المرحلة ${i + 1}' : 'Level ${i + 1}') // l10n:content
        : (arabic ? 'المرحلة ${i + 1}' : 'Level ${i + 1}'); // l10n:content
    final hint = i < hints.length && hints[i].isNotEmpty
        ? _clampText(hints[i], 90, '')
        : (i == 0
            ? (arabic
                ? 'المس الشاشة للقفز — واضغط مطوّلاً لقفزة أعلى' // l10n:content
                : 'Tap to jump — hold for a higher jump')
            : '');
    levels.add(<String, dynamic>{
      'name': name,
      'hint': hint,
      'width': width,
      'start': [90, 430],
      'goal': [width - 140, 368, 64, 92],
      'platforms': platforms,
      'coins': coins,
      if (spikes.isNotEmpty) 'spikes': spikes,
      if (saws.isNotEmpty) 'saws': saws,
      if (enemies.isNotEmpty) 'enemies': enemies,
      if (springs.isNotEmpty) 'springs': springs,
    });
  }
  return levels;
}

/// مدقق عقد المحتوى — مرآة ContentValidator في القالب، على JSON القسم.
/// حدود القفز من فيزياء القالب: أقصى ارتفاع آمن ١٤٠، أقصى فجوة ١٧٠،
/// والنابض يرفع الارتفاع المسموح إلى ٣٣٠. بوابة لا يصلها رسم المنصات
/// تُرفض هنا، قبل أي كتابة على GitHub أو بناء.
List<String> validateFlagshipContent(Map<String, dynamic> c,
    {bool arabic = true}) {
  final issues = <String>[];
  String t(String ar, String en) => arabic ? ar : en;

  final title = (c['title'] ?? '').toString().trim();
  if (title.length < 2 || title.length > 40) {
    issues.add(t(
        'اسم اللعبة (title) يجب أن يكون بين محرفين و٤٠ محرفاً.', // l10n:content
        'The game title must be 2-40 characters.'));
  }
  final hero = (c['heroName'] ?? '').toString().trim();
  if (hero.length < 2 || hero.length > 24) {
    issues.add(t(
        'اسم البطل (heroName) يجب أن يكون بين محرفين و٢٤ محرفاً.', // l10n:content
        'The hero name must be 2-24 characters.'));
  }
  final difficulty = _num(c['difficulty']);
  if (difficulty == null ||
      difficulty != difficulty.roundToDouble() ||
      difficulty < 1 ||
      difficulty > 5) {
    issues.add(t(
        'الصعوبة (difficulty) عدد صحيح بين ١ و٥.', // l10n:content
        'Difficulty must be a whole number between 1 and 5.'));
  }
  const sounds = {'none', 'soft', 'arcade'};
  if (!sounds.contains(c['soundPack'])) {
    issues.add(t(
        'حزمة الصوت (soundPack) واحدة من القائمة المغلقة: none أو soft أو arcade.', // l10n:content
        'soundPack must be one of the closed list: none, soft, or arcade.'));
  }
  final colors = c['colors'];
  if (colors != null) {
    if (colors is! Map) {
      issues.add(t(
          'الألوان (colors) كائن بقيم #RRGGBB.', // l10n:content
          'colors must be an object of #RRGGBB values.'));
    } else {
      for (final e in colors.entries) {
        if (!flagshipColorFields.contains(e.key) ||
            !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch('${e.value}')) {
          issues.add(t(
              'لون غير صالح: ${e.key}=${e.value}. الحقول المسموحة ${flagshipColorFields.join('، ')} وبقيم #RRGGBB.', // l10n:content
              'Invalid color: ${e.key}=${e.value}. Allowed fields: ${flagshipColorFields.join(', ')}, values #RRGGBB.'));
        }
      }
    }
  }
  final levels = c['levels'];
  if (levels is! List || levels.isEmpty || levels.length > 12) {
    issues.add(t(
        'عدد المراحل (levels) بين ١ و١٢.', // l10n:content
        'Levels must be between 1 and 12.'));
    return issues;
  }
  for (var i = 0; i < levels.length; i++) {
    final raw = levels[i];
    if (raw is! Map) {
      issues.add(t('المرحلة ${i + 1} ليست كائناً.',
          'Level ${i + 1} is not an object.')); // l10n:content
      continue;
    }
    issues.addAll(
        _validateLevel(Map<String, dynamic>.from(raw), i, arabic: arabic));
  }
  return issues;
}

/// حقول الألوان التي يقبلها عقد المحتوى (تُكتب في لوحة القالب).
const List<String> flagshipColorFields = [
  'skyTop',
  'skyBottom',
  'ground',
  'grass',
  'hero',
  'scarf',
  'coin',
  'enemy',
  'gate',
];

List<String> _validateLevel(Map<String, dynamic> level, int index,
    {required bool arabic}) {
  final issues = <String>[];
  String t(String ar, String en) => arabic ? ar : en;
  final name = (level['name'] ?? '').toString().trim();
  final at = t('المرحلة ${index + 1} «$name»',
      'Level ${index + 1} "$name"'); // l10n:content
  void add(String ar, String en) => issues.add('$at: ${t(ar, en)}');

  if (name.isEmpty || name.length > 40) {
    add(
        'اسم المرحلة فارغ أو أطول من ٤٠ محرفاً', // l10n:content
        'level name is empty or over 40 characters');
  }
  final hint = (level['hint'] ?? '').toString();
  if (hint.length > 90) {
    add('التلميح أطول من ٩٠ محرفاً',
        'hint is over 90 characters'); // l10n:content
  }
  final width = _num(level['width']);
  if (width == null || width < 900 || width > 3200) {
    add(
        'عرض المرحلة (width) خارج المدى ٩٠٠–٣٢٠٠', // l10n:content
        'level width is outside 900-3200');
    return issues;
  }
  final start = _nums(level['start'], 2, 2);
  final goal = _nums(level['goal'], 4, 4);
  if (start == null)
    add('نقطة البداية (start) [x, y]', 'start must be [x, y]'); // l10n:content
  if (goal == null || goal[2] < 40 || goal[3] < 60) {
    add(
        'البوابة (goal) [x, y, w, h] بعرض لا يقل عن ٤٠ وارتفاع لا يقل عن ٦٠', // l10n:content
        'goal must be [x, y, w, h] with w at least 40 and h at least 60');
  }
  bool inside(double x, double y) => x >= 0 && x <= width && y >= 0 && y <= 540;
  if (start != null && !inside(start[0], start[1])) {
    add('نقطة البداية خارج المرحلة',
        'start point is outside the level'); // l10n:content
  }
  if (goal != null &&
      (!inside(goal[0] + goal[2] / 2, goal[1] + goal[3] / 2) ||
          goal[0] + goal[2] > width)) {
    add('بوابة النجم خارج المرحلة',
        'star gate is outside the level'); // l10n:content
  }

  final platforms = <List<double>>[];
  final rawPlatforms = level['platforms'];
  if (rawPlatforms is! List ||
      rawPlatforms.length < 2 ||
      rawPlatforms.length > 40) {
    add('عدد المنصات خارج المدى ٢–٤٠',
        'platform count is outside 2-40'); // l10n:content
    return issues;
  }
  for (final raw in rawPlatforms) {
    final p = _nums(raw, 4, 7);
    if (p == null) {
      add(
          'منصة بصيغة خاطئة: [x, y, w, h] أو [x, y, w, h, moveRange, moveSpeed, vertical]', // l10n:content
          'a platform has the wrong format: [x, y, w, h] or [x, y, w, h, moveRange, moveSpeed, vertical]');
      continue;
    }
    while (p.length < 7) {
      p.add(0);
    }
    platforms.add(p);
    if ((p[2] < 40 && p[3] < 100) || p[2] < 24 || p[3] < 12) {
      add(
          'منصة أصغر من الحد الآمن عند (${p[0]}, ${p[1]})', // l10n:content
          'a platform is smaller than the safe minimum at (${p[0]}, ${p[1]})');
    }
    if (p[4] < 0 || p[4] > 220) {
      add('مدى حركة منصة خارج ٠–٢٢٠',
          'platform move range is outside 0-220'); // l10n:content
    }
    if (p[5] < 0 || p[5] > 0.8) {
      add(
          'سرعة منصة خارج ٠–٠٫٨ دورة/ثانية', // l10n:content
          'platform speed is outside 0-0.8 cycles/second');
    }
    if (p[6] != 0 && p[6] != 1) {
      add(
          'عمودية المنصة (vertical) صفر أو واحد', // l10n:content
          'platform vertical flag must be 0 or 1');
    }
  }

  final coins = level['coins'];
  if (coins != null) {
    if (coins is! List || coins.length > 30) {
      add('عملات أكثر من ٣٠ أو بصيغة خاطئة',
          'coins must be a list of at most 30'); // l10n:content
    } else {
      for (final raw in coins) {
        final coin = _nums(raw, 2, 2);
        if (coin == null || !inside(coin[0], coin[1])) {
          add(
              'عملة خارج حدود المرحلة أو بصيغة خاطئة', // l10n:content
              'a coin is outside the level or malformed');
        }
      }
    }
  }
  void rects(String key, String ar, String en) {
    final raw = level[key];
    if (raw == null) return;
    if (raw is! List || raw.length > 20) {
      add(ar, en);
      return;
    }
    for (final e in raw) {
      final r = _nums(e, 4, 4);
      if (r == null || r[2] <= 0 || r[3] <= 0 || r[2] > 900 || r[3] > 80) {
        add(ar, en);
      }
    }
  }

  rects(
      'spikes',
      'أشواك بصيغة خاطئة: [x, y, w, h] وارتفاع لا يتجاوز ٨٠', // l10n:content
      'spikes must be [x, y, w, h] with height at most 80');

  final springs = <List<double>>[];
  final rawSprings = level['springs'];
  if (rawSprings != null) {
    if (rawSprings is! List || rawSprings.length > 10) {
      add('نوابض بصيغة خاطئة أو أكثر من ١٠',
          'springs must be a list of at most 10'); // l10n:content
    } else {
      for (final raw in rawSprings) {
        final spring = _nums(raw, 2, 2);
        if (spring == null || !inside(spring[0], spring[1])) {
          add(
              'نابض خارج حدود المرحلة أو بصيغة خاطئة', // l10n:content
              'a spring is outside the level or malformed');
        } else {
          springs.add(spring);
        }
      }
    }
  }
  final rawEnemies = level['enemies'];
  if (rawEnemies != null) {
    if (rawEnemies is! List || rawEnemies.length > 10) {
      add('حرّاس بصيغة خاطئة أو أكثر من ١٠',
          'enemies must be a list of at most 10'); // l10n:content
    } else {
      for (final raw in rawEnemies) {
        final e = _nums(raw, 4, 5);
        if (e == null) {
          add(
              'حارس بصيغة خاطئة: [x, y, minX, maxX, speed]', // l10n:content
              'an enemy has the wrong format: [x, y, minX, maxX, speed]');
          continue;
        }
        final speed = e.length > 4 ? e[4] : 55;
        if (speed < 20 || speed > 130) {
          add('سرعة حارس خارج ٢٠–١٣٠',
              'enemy speed is outside 20-130'); // l10n:content
        }
        if (e[3] - e[2] < 60) {
          add(
              'مسار دورية حارس أقصر من ٦٠', // l10n:content
              'an enemy patrol is shorter than 60');
        }
        if (e[0] < e[2] || e[0] > e[3]) {
          add(
              'حارس يبدأ خارج مسار دوريته', // l10n:content
              'an enemy starts outside its patrol');
        }
      }
    }
  }
  final rawSaws = level['saws'];
  if (rawSaws != null) {
    if (rawSaws is! List || rawSaws.length > 10) {
      add('مناشير بصيغة خاطئة أو أكثر من ١٠',
          'saws must be a list of at most 10'); // l10n:content
    } else {
      for (final raw in rawSaws) {
        final saw = _nums(raw, 2, 5);
        if (saw == null) {
          add(
              'منشار بصيغة خاطئة: [x, y, moveRange, moveSpeed, vertical]', // l10n:content
              'a saw has the wrong format: [x, y, moveRange, moveSpeed, vertical]');
          continue;
        }
        while (saw.length < 5) {
          saw.add(0);
        }
        if (saw[2] < 0 || saw[2] > 220) {
          add('مدى حركة منشار خارج ٠–٢٢٠',
              'saw move range is outside 0-220'); // l10n:content
        }
        if (saw[3] < 0 || saw[3] > 0.9) {
          add(
              'سرعة منشار خارج ٠–٠٫٩ دورة/ثانية', // l10n:content
              'saw speed is outside 0-0.9 cycles/second');
        }
        if (!inside(saw[0], saw[1])) {
          add('منشار خارج حدود المرحلة',
              'a saw is outside the level'); // l10n:content
        }
      }
    }
  }

  // قابلية الوصول: رسم منصات، حافة إن أمكن القفز/السقوط/النابض بينها —
  // نفس حساب مدقق القالب حرفياً (فجوة ≤ ١٧٠، ارتفاع ≤ ١٤٠، نابض ≤ ٣٣٠).
  if (start == null || goal == null || platforms.length < 2) return issues;
  List<double> reachRect(int i) {
    final p = platforms[i];
    if (p[4] == 0) return [p[0], p[1], p[0] + p[2], p[1] + p[3]];
    return p[6] == 1
        ? [p[0], p[1] - p[4], p[0] + p[2], p[1] + p[3] + p[4]]
        : [p[0] - p[4], p[1], p[0] + p[2] + p[4], p[1] + p[3]];
  }

  bool canReach(int from, int to) {
    final a = reachRect(from);
    final b = reachRect(to);
    final gap = b[0] > a[2] ? b[0] - a[2] : (a[0] > b[2] ? a[0] - b[2] : 0.0);
    final rise = a[1] - b[1];
    if (gap <= 170 && rise <= 140) return true;
    for (final spring in springs) {
      final nearFrom = spring[0] >= a[0] - 60 &&
          spring[0] <= a[2] + 60 &&
          (spring[1] - a[1]).abs() < 30;
      if (nearFrom && gap <= 230 && rise <= 330) return true;
    }
    return false;
  }

  int? platformUnder(double x, double y, double maxDrop) {
    int? best;
    var bestDrop = double.infinity;
    for (var i = 0; i < platforms.length; i++) {
      final r = reachRect(i);
      if (x < r[0] - 20 || x > r[2] + 20) continue;
      final drop = r[1] - y;
      if (drop >= -60 && drop <= maxDrop && drop < bestDrop) {
        bestDrop = drop;
        best = i;
      }
    }
    return best;
  }

  final startPlat = platformUnder(start[0], start[1], 160);
  final goalPlat = platformUnder(goal[0] + goal[2] / 2, goal[1] + goal[3], 30);
  if (startPlat == null) {
    add('لا منصة تحت نقطة البداية',
        'no platform under the start point'); // l10n:content
    return issues;
  }
  if (goalPlat == null) {
    add('لا منصة تحت بوابة النجم',
        'no platform under the star gate'); // l10n:content
    return issues;
  }
  final seen = <int>{startPlat};
  final queue = <int>[startPlat];
  while (queue.isNotEmpty) {
    final cur = queue.removeLast();
    for (var i = 0; i < platforms.length; i++) {
      if (!seen.contains(i) && canReach(cur, i)) {
        seen.add(i);
        queue.add(i);
      }
    }
  }
  if (!seen.contains(goalPlat)) {
    add(
        'بوابة النجم غير قابلة للوصول: فجوة أكبر من ١٧٠ أو ارتفاع أكبر من ١٤٠ بلا نابض قريب. قرّب المنصات أو أضف منصة وسيطة أو نابضاً على مسار الجري', // l10n:content
        'the star gate is unreachable: a gap over 170 or a rise over 140 without a nearby spring. Move platforms closer, add a stepping platform, or add a spring on the running path');
  }
  return issues;
}

String _n(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

/// نص Dart محرفي آمن: jsonEncode وحده لا يهرب $، فعنوان فيه $hero أو
/// ${...} يصير استيفاءً في الكود المولَّد. هنا يُهرب كل $.
String dartStringLiteral(String value) =>
    jsonEncode(value).replaceAll(r'$', r'\$');

String _levelDart(Map<String, dynamic> level) {
  List<List<double>> list(String key, int min, int max) {
    final raw = level[key];
    if (raw is! List) return const [];
    return [
      for (final e in raw)
        if (_nums(e, min, max) != null) _nums(e, min, max)!,
    ];
  }

  final b = StringBuffer();
  b.writeln('    LevelDef(');
  b.writeln('      name: ${dartStringLiteral((level['name'] ?? '').toString())},');
  b.writeln('      hint: ${dartStringLiteral((level['hint'] ?? '').toString())},');
  b.writeln('      width: ${_n(_num(level['width']) ?? 1500)},');
  final start = _nums(level['start'], 2, 2) ?? [90, 430];
  final goal = _nums(level['goal'], 4, 4) ?? [1300, 368, 64, 92];
  b.writeln('      start: Offset(${_n(start[0])}, ${_n(start[1])}),');
  b.writeln('      goal: Rect.fromLTWH(${goal.map(_n).join(', ')}),');
  b.writeln('      platforms: <Plat>[');
  for (final p in list('platforms', 4, 7)) {
    while (p.length < 7) {
      p.add(0);
    }
    final extra = p[4] == 0
        ? ''
        : ', moveRange: ${_n(p[4])}, moveSpeed: ${_n(p[5])}'
            '${p[6] == 1 ? ', vertical: true' : ''}';
    b.writeln(
        '        Plat(${_n(p[0])}, ${_n(p[1])}, ${_n(p[2])}, ${_n(p[3])}$extra),');
  }
  b.writeln('      ],');
  b.writeln('      coins: <Offset>[');
  for (final coin in list('coins', 2, 2)) {
    b.writeln('        Offset(${_n(coin[0])}, ${_n(coin[1])}),');
  }
  b.writeln('      ],');
  final spikes = list('spikes', 4, 4);
  if (spikes.isNotEmpty) {
    b.writeln('      spikes: <Rect>[');
    for (final r in spikes) {
      b.writeln('        Rect.fromLTWH(${r.map(_n).join(', ')}),');
    }
    b.writeln('      ],');
  }
  final saws = list('saws', 2, 5);
  if (saws.isNotEmpty) {
    b.writeln('      saws: <Saw>[');
    for (final saw in saws) {
      while (saw.length < 5) {
        saw.add(0);
      }
      final extra = saw[2] == 0
          ? ''
          : ', moveRange: ${_n(saw[2])}, moveSpeed: ${_n(saw[3])}'
              '${saw[4] == 1 ? ', vertical: true' : ''}';
      b.writeln('        Saw(${_n(saw[0])}, ${_n(saw[1])}$extra),');
    }
    b.writeln('      ],');
  }
  final enemies = list('enemies', 4, 5);
  if (enemies.isNotEmpty) {
    b.writeln('      enemies: <EnemyDef>[');
    for (final e in enemies) {
      final speed = e.length > 4 && e[4] != 55 ? ', speed: ${_n(e[4])}' : '';
      b.writeln(
          '        EnemyDef(${_n(e[0])}, ${_n(e[1])}, ${_n(e[2])}, ${_n(e[3])}$speed),');
    }
    b.writeln('      ],');
  }
  final springs = list('springs', 2, 2);
  if (springs.isNotEmpty) {
    b.writeln('      springs: <Offset>[');
    for (final spring in springs) {
      b.writeln('        Offset(${_n(spring[0])}, ${_n(spring[1])}),');
    }
    b.writeln('      ],');
  }
  b.writeln('    ),');
  return b.toString().trimRight();
}

/// يركّب ملفات مشروع اللعبة من محرك القالب المختبر + المحتوى المعبّأ.
/// المحتوى مرّ بالمدقق قبل هذه الخطوة؛ هنا تركيب فقط، لا اختراع منطق.
Map<String, String> renderFlagshipFiles(
  Map<String, dynamic> content, {
  required bool arabicUi,
  bool useBlueprintTheme = false,
}) {
  var main = flagshipEngineSource;
  String field(String marker, String value) {
    final re = RegExp('// flagship:$marker\\n(\\s*)[^\\n]*');
    if (!re.hasMatch(main)) {
      throw StateError('flagship marker missing: $marker');
    }
    return main.replaceFirstMapped(
        re, (m) => '// flagship:$marker\n${m.group(1)}$value');
  }

  main = field('title',
      'title: ${dartStringLiteral((content['title'] ?? '').toString().trim())},');
  main = field('heroName',
      'heroName: ${dartStringLiteral((content['heroName'] ?? '').toString().trim())},');
  main = field('heroKind',
      "heroKind: ${dartStringLiteral((content['heroKind'] ?? 'star').toString())},");
  main = field('difficulty',
      'difficulty: ${(_num(content['difficulty']) ?? 2).round()},');
  const soundPacks = {'none', 'soft', 'arcade'};
  final soundPack =
      soundPacks.contains(content['soundPack']) ? content['soundPack'] : 'soft';
  main = field('soundPack', 'soundPack: SoundPack.$soundPack,');
  final levels = [
    for (final raw in (content['levels'] as List? ?? const []))
      if (raw is Map) _levelDart(Map<String, dynamic>.from(raw)),
  ].join('\n');
  final levelsRe =
      RegExp(r'// flagship:levels-begin.*?// flagship:levels-end', dotAll: true);
  if (!levelsRe.hasMatch(main)) {
    throw StateError('flagship marker missing: levels');
  }
  main = main.replaceFirstMapped(levelsRe,
      (_) => '// flagship:levels-begin\n$levels\n    // flagship:levels-end');
  if (!main.contains('const bool kArabicUi = true;')) {
    throw StateError('flagship marker missing: kArabicUi');
  }
  main = main.replaceFirstMapped(
      'const bool kArabicUi = true;', (_) => 'const bool kArabicUi = $arabicUi;');
  final colors = content['colors'];
  if (colors is Map) {
    for (final e in colors.entries) {
      // حقل غير مسموح أو قيمة غير #RRGGBB لا يدخل الكود المولَّد أبدًا.
      if (!flagshipColorFields.contains(e.key)) continue;
      if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch('${e.value}')) continue;
      final hex = '${e.value}'.replaceAll('#', '').toUpperCase();
      main = main.replaceFirstMapped(
        RegExp('static const Color ${e.key} = Color\\(0xFF[0-9A-Fa-f]{6}\\);'),
        (_) => 'static const Color ${e.key} = Color(0xFF$hex);',
      );
    }
  }
  // ظلال مشتقة من ألوان الهوية نفسها، حتى لا تبقى خلفية كل لعبة
  // كحلية ثابتة مهما تغيرت ألوانها.
  String shade(String hex, double f) {
    final v = int.parse(hex.replaceAll('#', ''), radix: 16);
    int ch(int shift) =>
        (((v >> shift) & 0xFF) * f).round().clamp(0, 255);
    return [16, 8, 0]
        .map((sh) => ch(sh).toRadixString(16).padLeft(2, '0').toUpperCase())
        .join();
  }

  if (colors is Map) {
    String? col(String k) =>
        colors[k] is String ? colors[k] as String : null;
    final derived = <String, String?>{
      'hillFar': col('skyBottom') == null ? null : shade(col('skyBottom')!, 0.75),
      'hillNear': col('skyTop') == null ? null : shade(col('skyTop')!, 0.8),
      'groundEdge': col('ground') == null ? null : shade(col('ground')!, 0.65),
      'grassDark': col('grass') == null ? null : shade(col('grass')!, 0.75),
      'heroShade': col('hero') == null ? null : shade(col('hero')!, 0.8),
      'coinEdge': col('coin') == null ? null : shade(col('coin')!, 0.8),
      'enemyShade': col('enemy') == null ? null : shade(col('enemy')!, 0.7),
    };
    for (final e in derived.entries) {
      if (e.value == null) continue;
      main = main.replaceFirstMapped(
        RegExp('static const Color ${e.key} = Color\\(0xFF[0-9A-Fa-f]{6}\\);'),
        (_) => 'static const Color ${e.key} = Color(0xFF${e.value});',
      );
    }
  }
  if (useBlueprintTheme) {
    // السمة المعتمدة من المخطط تُستعمل فعلاً، لا تُستورد فقط (بوابة الجودة).
    main = main.replaceFirst(
      "import 'storage/app_store.dart';",
      "import 'storage/app_store.dart';\nimport 'theme/app_theme.dart';",
    );
    main = main.replaceFirst(
      RegExp(
          r'      theme: ThemeData\(.*?        scaffoldBackgroundColor: Palette\.skyTop,\n      \),\n',
          dotAll: true),
      '      theme: AppTheme.theme().copyWith(\n'
      '        scaffoldBackgroundColor: Palette.skyTop,\n'
      '      ),\n',
    );
  }
  return {
    'lib/main.dart': main,
    'lib/storage/app_store.dart': flagshipStoreEntry,
    'lib/storage/app_store_io.dart': flagshipStoreIo,
    'lib/storage/app_store_stub.dart': flagshipStoreStub,
    'test/flagship_test.dart': flagshipGeneratedTest,
  };
}

/// تعليمات قسم البرمجة حين يفعَّل القالب: محتوى فقط، لا محرك جديد.
/// بقية الأقسام تقرأ نفس القاعدة المختصرة في [flagshipDeptNote].
String flagshipCodeInstruction({required bool arabicUi}) {
  final lang = arabicUi
      // l10n:content — مطالبة مزوّد
      ? 'كل نص يراه اللاعب (اسم اللعبة والبطل وأسماء المراحل والتلميحات) بالعربية الفصحى.' // l10n:content
      // l10n:content — مطالبة مزوّد
      : 'كل نص يراه اللاعب (اسم اللعبة والبطل وأسماء المراحل والتلميحات) بالإنجليزية الأمريكية.'; // l10n:content
  // l10n:content — مطالبة مزوّد، ليست نص واجهة
  return '''
قالب «قفزة النجم» مفعَّل لهذا المشروع — قاعدة صارمة:
هذه لعبة منصات بلمسة واحدة، والاستوديو يبنيها من محرك قالب مختبر جاهز: البطل يجري وحده ويرتدّ عن الجدران، واللمسة للقفز (الإمساك المطوّل قفزة أعلى)، والهدف بوابة في نهاية المرحلة، مع عملات وأشواك ومناشير وحرّاس ونوابض وحفظ تقدم وشاشات رئيسية ولعب وإيقاف وفوز. لا تكتب أي كود Dart ولا محركاً ولا شاشات ولا إحداثيات مراحل — هندسة المراحل يولّدها المحرك إجرائياً من بذرة وصعوبة مضمونة قابلة للإنهاء. مهمتك كتابة هوية اللعبة فقط، والاستوديو يركّب اللعبة ويفحصها قبل البناء.
أخرج كائن JSON واحداً فقط، بلا مقدمة وبلا تعليق وبلا بلوكات كود، بهذا الشكل بالضبط:
{"flagshipContent":true,"title":"<اسم من الفكرة>","heroName":"<بطل الفكرة>","heroKind":"cat|robot|bird|knight|fox|rabbit|frog|star","difficulty":<1-5>,"levelCount":<4-8>,"soundPack":"soft","colors":{"skyTop":"#RRGGBB","skyBottom":"#RRGGBB","ground":"#RRGGBB","grass":"#RRGGBB","hero":"#RRGGBB","scarf":"#RRGGBB","coin":"#RRGGBB","enemy":"#RRGGBB","gate":"#RRGGBB"},"levelNames":["<اسم مرحلة من عالم الفكرة>"],"levelHints":["<تلميح قصير>"]}
ممنوع نسخ أي اسم أو لون من أمثلة سابقة: كل قيمة من عالم هذه الفكرة وحدها، فاللعبة يجب أن تختلف مظهراً ومراحل عن أي لعبة أخرى. heroKind نوع البطل الذي سيُرسم فعلاً. المدىات: title من محرفين إلى ٤٠، heroName من محرفين إلى ٢٤، difficulty عدد صحيح ١–٥، levelCount من ٤ إلى ٨، soundPack واحدة من none/soft/arcade فقط، الألوان #RRGGBB من الحقول المعروضة فقط، levelNames اسم لكل مرحلة بعدد levelCount نفسه وكل اسم حتى ٤٠ محرفاً، وlevelHints تلميح قصير اختياري لكل مرحلة حتى ٩٠ محرفاً. $lang التزم بسمات الفكرة والتوجيه وورقة الأسلوب حرفياً (نوع البطل وعدده وصعوبته وألوانه واسمه)، وخذ الاسم والصعوبة من مخرجات الأقسام التي قبلك إن وجدت؛ ألوان قسم الفن وحزمة صوت قسم الصوت تُدمج عند التركيب بعدك، فاكتب قيماً من عالم الفكرة لا افتراضية. اجعل أسماء المراحل من عالم الفكرة وقصتها متدرجة حتى النهاية.''';
}

/// سطر القالب لبقية الأقسام: كل قسم يعبّئ خانته من المحتوى، لا يخترع
/// شاشات أو ميكانيكا خارج المحرك المختبر.
String flagshipDeptNote(String deptId) {
  // l10n:content — مطالبة مزوّد، ليست نص واجهة
  const base =
      'قالب «قفزة النجم» مفعَّل: لعبة منصات بلمسة واحدة بمحرك مختبر جاهز (جري تلقائي، قفز باللمس، بوابة هدف، عملات، أشواك، مناشير، حرّاس، نوابض، حفظ تقدم، شاشات رئيسية ولعب وإيقاف وفوز). لا تقترح شاشات أو ميكانيكا خارج هذا المحرك؛ عبّئ خانة قسمك من المحتوى فقط.'; // l10n:content
  // l10n:content — مطالبة مزوّد، ليست نص واجهة
  final own = switch (deptId) {
    'design' =>
      'خانتك: اسم اللعبة واسم البطل والصعوبة (١–٥) وعدد المراحل (٤–٨) وفكرة كل مرحلة وعنصرها الجديد.', // l10n:content
    'art' =>
      'خانتك: ألوان اللوحة التسعة بصيغة #RRGGBB (skyTop, skyBottom, ground, grass, hero, scarf, coin, enemy, gate) ووصف البطل والعالم بكلمات.', // l10n:content
    'audio' =>
      'خانتك: حزمة صوت واحدة من القائمة المغلقة none/soft/arcade ومزاجها بجملة واحدة. لا تقترح ملفات صوت أو موسيقى خارجية؛ المحرك بلا حزم صوت.', // l10n:content
    'quality' =>
      'خانتك: فحص هوية اللعبة وأسماء مراحلها وصعوبتها ضمن المدىات، ونص المتجر. هندسة المراحل يولّدها المحرك إجرائياً مضمونة قابلة للإنهاء، فلا تفحص إحداثيات.', // l10n:content
    _ => '',
  };
  return own.isEmpty ? base : '$base $own';
}

/// ملاحظة إصلاح المحتوى: نقطة واحدة صغيرة في كل مرة، كملاحظات البوابة،
/// حتى لا يُرفض الطلب كله لضخامته. المخرج المطلوب دائماً JSON كامل.
String flagshipRepairNote(List<String> issues, {bool arabic = true}) {
  if (issues.isEmpty) return '';
  // l10n:content — ملاحظة إصلاح تصل قسم البرمجة
  final head = arabic
      ? 'محتوى قالب «قفزة النجم» رُفض قبل البناء لهذا السبب:' // l10n:content
      : 'The template content was rejected before building for this reason:';
  // l10n:content — ملاحظة إصلاح تصل قسم البرمجة
  final tail = arabic
      ? 'أصلح هذه النقطة وحدها في المحتوى، وأعد إخراج كائن JSON كاملاً وحده بصيغة المحتوى المطلوبة (flagshipContent). لا تكتب كود Dart ولا تعليقاً.' // l10n:content
      : 'Fix only this point in the content and output the complete JSON object alone in the required format (flagshipContent). No Dart code and no commentary.';
  return '$head\n- ${issues.first}\n$tail';
}

/// محتوى تجريبي صالح بلا مفتاح، من فكرة المشروع نفسه لا هوية ثابتة:
/// عنوانه وبطله وألوانه ومراحله من الفكرة والتوجيه، حتى يرى صاحب
/// المشروع لعبته هو لا «قفزة النجم» لكل فكرة. يمر بالمدقق والبوت،
/// ولا يُستعمل إلا حيث لا مخرج حقيقي أصلاً.
String flagshipDemoContent({
  required bool arabicUi,
  String title = '',
  String idea = '',
  String ideaHint = '',
}) {
  final hint = '$title $idea $ideaHint'.trim();
  final kind = _ideaHeroKind(hint) ?? 'star';
  const kindTitlesAr = {
    'cat': 'مغامرة القط', 'robot': 'مغامرة الروبوت', 'bird': 'مغامرة الطائر',
    'knight': 'مغامرة الفارس', 'fox': 'مغامرة الثعلب',
    'rabbit': 'مغامرة الأرنب', 'frog': 'مغامرة الضفدع',
    'star': 'قفزة النجم', // l10n:content
  };
  const kindTitlesEn = {
    'cat': 'Cat Adventure', 'robot': 'Robot Adventure',
    'bird': 'Bird Adventure', 'knight': 'Knight Adventure',
    'fox': 'Fox Adventure', 'rabbit': 'Rabbit Adventure',
    'frog': 'Frog Adventure', 'star': 'Star Leap',
  };
  final content = materializeFlagshipContent(
    {
      'flagshipContent': true,
      'title': isGenericTitle(title)
          ? (arabicUi ? kindTitlesAr[kind] : kindTitlesEn[kind])
          : title,
      'heroName': '',
      'difficulty': 2,
      'levelCount': 3,
      'soundPack': 'soft',
    },
    arabic: arabicUi,
    ideaHint: hint,
    seedHint: '$title $idea',
    projectTitle: title,
  );
  return const JsonEncoder.withIndent('  ').convert(content);
}
