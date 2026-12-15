import 'dart:convert';

/// البيان المشترك للمشروع: خانات ثابتة، يقرأ منها كل قسم ويكتب فيها.
/// بدل ما كل قسم يقرأ رزمة نصوص كبيرة، بيقرأ نفس الخانات المحددة.
class ProjectManifest {
  /// الخانات الثابتة — أسماء مفاتيحها ثابتة، وقيمها نص قصير.
  static const List<String> slots = [
    'idea', // الفكرة بجملة
    'loop', // الحلقة الأساسية
    'controls', // التحكم
    'tech', // قرارات تقنية
    'style', // الاتجاه البصري
    'palette', // الألوان
    'assets', // الأصول المختارة
    'audio', // الصوت
    'screens', // الشاشات
    'risks', // المخاطر
  ];

  static const Map<String, String> slotLabels = {
    // l10n:data
    'idea': 'الفكرة',
    // l10n:data
    'loop': 'الحلقة الأساسية',
    // l10n:data
    'controls': 'التحكم',
    // l10n:data
    'tech': 'قرارات تقنية',
    // l10n:data
    'style': 'الاتجاه البصري',
    // l10n:data
    'palette': 'الألوان',
    // l10n:data
    'assets': 'الأصول',
    // l10n:data
    'audio': 'الصوت',
    // l10n:data
    'screens': 'الشاشات',
    // l10n:data
    'risks': 'المخاطر',
  };

  /// كل قسم: ما يقرأ، وما يكتب.
  static const Map<String, List<String>> writes = {
    'design': ['idea', 'loop', 'controls'],
    'code': ['tech'],
    'art': ['style', 'palette', 'assets'],
    'audio': ['audio'],
    'quality': ['screens', 'risks'],
  };

  /// قسم بيقرأ كل الخانات اللي قبله + خاناته.
  static List<String> readsFor(String deptId) {
    final order = ['design', 'code', 'art', 'audio', 'quality'];
    final idx = order.indexOf(deptId);
    final out = <String>[];
    for (var i = 0; i <= idx; i++) {
      out.addAll(writes[order[i]] ?? const []);
    }
    return out.toSet().toList();
  }

  final Map<String, String> values;

  const ProjectManifest([this.values = const {}]);

  String operator [](String slot) => (values[slot] ?? '').trim();

  bool get isEmpty => values.values.every((v) => v.trim().isEmpty);

  int get filledCount =>
      values.values.where((v) => v.trim().isNotEmpty).length;

  /// دمج ما كتبه قسم: بيستبدل خاناته هو بس، وما بيلمس خانات غيره.
  ProjectManifest mergeWrites(String deptId, Map<String, dynamic> incoming) {
    final allowed = writes[deptId] ?? const <String>[];
    final next = Map<String, String>.from(values);
    for (final e in incoming.entries) {
      if (!allowed.contains(e.key)) continue; // القسم لا يكتب خارج خاناته
      final v = e.value is List
          ? (e.value as List).map((x) => x.toString()).join(' · ')
          : e.value.toString();
      if (v.trim().isEmpty) continue;
      next[e.key] = v.trim();
    }
    return ProjectManifest(next);
  }

  Map<String, dynamic> toJson() => {'slots': values};

  factory ProjectManifest.fromJson(Map<String, dynamic> j) => ProjectManifest({
        for (final e in ((j['slots'] ?? const {}) as Map).entries)
          if (slots.contains(e.key.toString()))
            e.key.toString(): e.value.toString(),
      });

  /// النص اللي بينحط بمطالبة القسم: الخانات اللي بيقرأها بس.
  String promptBlock(String deptId, {bool arabic = true}) {
    final read = readsFor(deptId);
    final b = StringBuffer();
    final filled = [
      for (final s in read)
        if (this[s].isNotEmpty) '- ${slotLabels[s] ?? s}: ${this[s]}'
    ];
    if (filled.isNotEmpty) {
      // l10n:content
      b.writeln('البيان المشترك للمشروع (خانات ثابتة، هذا ما وصل إليه المشروع):');
      for (final line in filled) {
        b.writeln(line);
      }
    }
    final mine = writes[deptId] ?? const <String>[];
    if (mine.isNotEmpty) {
      b.writeln();
      // l10n:content
      b.writeln('في آخر ردّك اكتب بلوك واحد بهذا الشكل بالضبط، وبعده خلاص:');
      b.writeln('<<<MANIFEST');
      b.writeln('{');
      for (var i = 0; i < mine.length; i++) {
        // l10n:content
        b.writeln('  "${mine[i]}": "قيمة قصيرة"${i == mine.length - 1 ? '' : ','}');
      }
      b.writeln('}');
      b.writeln('MANIFEST>>>');
      // l10n:content
      b.writeln(arabic
          // l10n:content — مطالبة مزوّد
          ? 'القيم قصيرة (سطر أو سطرين لكل خانة)، وبلغغة المشروع نفسها (عربية). البلوك ما بينكتب للمستخدم.'
          // l10n:content — مطالبة مزوّد
          : 'Values are short (a line or two per slot), in the project language (English). The block is never shown to the user.');
    }
    return b.toString();
  }
}

/// نتيجة قراءة بلوك البيان من رد القسم.
class ManifestParse {
  final String text; // الرد بعد إزالة البلوك
  final Map<String, dynamic> values;
  final bool found;
  const ManifestParse(this.text, this.values, this.found);
}

const String _open = '<<<MANIFEST';
const String _close = 'MANIFEST>>>';

/// بيفصل بلوك البيان عن نص القسم، وبياسترجاع النص نظيف.
ManifestParse parseManifestBlock(String raw) {
  final i = raw.indexOf(_open);
  if (i < 0) return ManifestParse(raw, const {}, false);
  final j = raw.indexOf(_close, i);
  final bodyEnd = j < 0 ? raw.length : j;
  final body = raw.substring(i + _open.length, bodyEnd).trim();
  final rest =
      (raw.substring(0, i) + (j < 0 ? '' : raw.substring(j + _close.length)))
          .trim();
  final values = <String, dynamic>{};
  try {
    final start = body.indexOf('{');
    final end = body.lastIndexOf('}');
    if (start >= 0 && end > start) {
      final decoded = _decodeLoose(body.substring(start, end + 1));
      values.addAll(decoded);
    }
  } catch (_) {
    // بلوك مكسور: ما بنكسر الجولة عشانه
  }
  return ManifestParse(rest.isEmpty ? raw : rest, values, true);
}

/// قراءة JSON متسامحة: بيقبل اقتباسات ذكية وأسطر زايدة.
Map<String, dynamic> _decodeLoose(String s) {
  var t = s
      .replaceAll('“', '"')
      .replaceAll('”', '"')
      .replaceAll('\\n', ' ')
      .replaceAll('\n', ' ');
  try {
    final m = jsonDecode(t);
    if (m is Map) return Map<String, dynamic>.from(m);
  } catch (_) {}
  // آخر محاولة: كل سطر "key": "value"
  final out = <String, dynamic>{};
  final re = RegExp(r'"([a-z]+)"\s*:\s*"([^"]*)"');
  for (final m in re.allMatches(t)) {
    out[m.group(1)!] = m.group(2)!;
  }
  return out;
}
