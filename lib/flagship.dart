// دمج قالب «قفزة النجم»: لعبة منصات بلمسة واحدة لا تُولَّد من الصفر،
// بل تبدأ من محرك القالب المختبر، والأقسام تعبّئ محتوى GameContent فقط
// (اسم، بطل، صعوبة، ألوان، مراحل، صوت من قائمة مغلقة) ضمن مدىات آمنة.
// المدقق هنا مرآة مدقق القالب نفسه: يرفض المحتوى المستحيل قبل البناء،
// فلا يصل إلى GitHub إلا محتوى قابل للعب. الأفكار غير المنصات لا تمسّها
// هذه الوحدة إطلاقاً وتستمر بالتوليد الحالي كما هي.
//
// وحدة نقية بلا Flutter: تُختبر بسكربت Dart مستقل، وتستعملها المطالبات
// (engine.dart) وخطة البناء (github.dart) معاً.

import 'dart:convert';

import 'flagship_engine.dart';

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
  final text = '$title $idea $blueprintText'.toLowerCase();
  // l10n:content — كلمات كشف في فكرة المستخدم والمخطط المعتمد
  const strong = [
    'منصات', 'منصة', 'منصه', 'لمسة واحدة', 'لمسه واحده', 'لمسة وحده', // l10n:content
    'بلمسة', 'platformer', 'platform game', 'one-touch', 'one touch', // l10n:content
    'one tap', 'tap to jump',
  ];
  if (strong.any(text.contains)) return true;
  // l10n:content — كلمات كشف في فكرة المستخدم والمخطط المعتمد
  const jump = ['قفز', 'يقفز', 'نطّ', 'jump', 'jumping', 'hop']; // l10n:content
  // l10n:content — كلمات كشف في فكرة المستخدم والمخطط المعتمد
  const runner = [
    'مراحل', 'مرحلة', 'بطل', 'يجري', 'جري', 'levels', 'level', 'hero', // l10n:content
    'run', 'runner', 'coins', 'عملات', // l10n:content
  ];
  return jump.any(text.contains) && runner.any(text.contains);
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
    {bool arabic = true}) {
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
      arabic ? 'محتوى القالب يجب أن يكون كائن JSON واحداً.' : 'Template content must be one JSON object.', // l10n:content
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
  return FlagshipParse(content, validateFlagshipContent(content, arabic: arabic));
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
    issues.add(t('اسم اللعبة (title) يجب أن يكون بين محرفين و٤٠ محرفاً.', // l10n:content
        'The game title must be 2-40 characters.'));
  }
  final hero = (c['heroName'] ?? '').toString().trim();
  if (hero.length < 2 || hero.length > 24) {
    issues.add(t('اسم البطل (heroName) يجب أن يكون بين محرفين و٢٤ محرفاً.', // l10n:content
        'The hero name must be 2-24 characters.'));
  }
  final difficulty = _num(c['difficulty']);
  if (difficulty == null ||
      difficulty != difficulty.roundToDouble() ||
      difficulty < 1 ||
      difficulty > 5) {
    issues.add(t('الصعوبة (difficulty) عدد صحيح بين ١ و٥.', // l10n:content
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
      issues.add(t('الألوان (colors) كائن بقيم #RRGGBB.', // l10n:content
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
    issues.add(t('عدد المراحل (levels) بين ١ و١٢.', // l10n:content
        'Levels must be between 1 and 12.'));
    return issues;
  }
  for (var i = 0; i < levels.length; i++) {
    final raw = levels[i];
    if (raw is! Map) {
      issues.add(t('المرحلة ${i + 1} ليست كائناً.', 'Level ${i + 1} is not an object.')); // l10n:content
      continue;
    }
    issues.addAll(_validateLevel(
        Map<String, dynamic>.from(raw), i, arabic: arabic));
  }
  return issues;
}

/// حقول الألوان التي يقبلها عقد المحتوى (تُكتب في لوحة القالب).
const List<String> flagshipColorFields = [
  'skyTop', 'skyBottom', 'ground', 'grass', 'hero', 'scarf', 'coin',
  'enemy', 'gate',
];

List<String> _validateLevel(Map<String, dynamic> level, int index,
    {required bool arabic}) {
  final issues = <String>[];
  String t(String ar, String en) => arabic ? ar : en;
  final name = (level['name'] ?? '').toString().trim();
  final at = t('المرحلة ${index + 1} «$name»', 'Level ${index + 1} "$name"'); // l10n:content
  void add(String ar, String en) => issues.add('$at: ${t(ar, en)}');

  if (name.isEmpty || name.length > 40) {
    add('اسم المرحلة فارغ أو أطول من ٤٠ محرفاً', // l10n:content
        'level name is empty or over 40 characters');
  }
  final hint = (level['hint'] ?? '').toString();
  if (hint.length > 90) {
    add('التلميح أطول من ٩٠ محرفاً', 'hint is over 90 characters'); // l10n:content
  }
  final width = _num(level['width']);
  if (width == null || width < 900 || width > 3200) {
    add('عرض المرحلة (width) خارج المدى ٩٠٠–٣٢٠٠', // l10n:content
        'level width is outside 900-3200');
    return issues;
  }
  final start = _nums(level['start'], 2, 2);
  final goal = _nums(level['goal'], 4, 4);
  if (start == null) add('نقطة البداية (start) [x, y]', 'start must be [x, y]'); // l10n:content
  if (goal == null || goal[2] < 40 || goal[3] < 60) {
    add('البوابة (goal) [x, y, w, h] بعرض لا يقل عن ٤٠ وارتفاع لا يقل عن ٦٠', // l10n:content
        'goal must be [x, y, w, h] with w at least 40 and h at least 60');
  }
  bool inside(double x, double y) =>
      x >= 0 && x <= width && y >= 0 && y <= 540;
  if (start != null && !inside(start[0], start[1])) {
    add('نقطة البداية خارج المرحلة', 'start point is outside the level'); // l10n:content
  }
  if (goal != null &&
      (!inside(goal[0] + goal[2] / 2, goal[1] + goal[3] / 2) ||
          goal[0] + goal[2] > width)) {
    add('بوابة النجم خارج المرحلة', 'star gate is outside the level'); // l10n:content
  }

  final platforms = <List<double>>[];
  final rawPlatforms = level['platforms'];
  if (rawPlatforms is! List ||
      rawPlatforms.length < 2 ||
      rawPlatforms.length > 40) {
    add('عدد المنصات خارج المدى ٢–٤٠', 'platform count is outside 2-40'); // l10n:content
    return issues;
  }
  for (final raw in rawPlatforms) {
    final p = _nums(raw, 4, 7);
    if (p == null) {
      add('منصة بصيغة خاطئة: [x, y, w, h] أو [x, y, w, h, moveRange, moveSpeed, vertical]', // l10n:content
          'a platform has the wrong format: [x, y, w, h] or [x, y, w, h, moveRange, moveSpeed, vertical]');
      continue;
    }
    while (p.length < 7) {
      p.add(0);
    }
    platforms.add(p);
    if ((p[2] < 40 && p[3] < 100) || p[2] < 24 || p[3] < 12) {
      add('منصة أصغر من الحد الآمن عند (${p[0]}, ${p[1]})', // l10n:content
          'a platform is smaller than the safe minimum at (${p[0]}, ${p[1]})');
    }
    if (p[4] < 0 || p[4] > 220) {
      add('مدى حركة منصة خارج ٠–٢٢٠', 'platform move range is outside 0-220'); // l10n:content
    }
    if (p[5] < 0 || p[5] > 0.8) {
      add('سرعة منصة خارج ٠–٠٫٨ دورة/ثانية', // l10n:content
          'platform speed is outside 0-0.8 cycles/second');
    }
    if (p[6] != 0 && p[6] != 1) {
      add('عمودية المنصة (vertical) صفر أو واحد', // l10n:content
          'platform vertical flag must be 0 or 1');
    }
  }

  final coins = level['coins'];
  if (coins != null) {
    if (coins is! List || coins.length > 30) {
      add('عملات أكثر من ٣٠ أو بصيغة خاطئة', 'coins must be a list of at most 30'); // l10n:content
    } else {
      for (final raw in coins) {
        final coin = _nums(raw, 2, 2);
        if (coin == null || !inside(coin[0], coin[1])) {
          add('عملة خارج حدود المرحلة أو بصيغة خاطئة', // l10n:content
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

  rects('spikes', 'أشواك بصيغة خاطئة: [x, y, w, h] وارتفاع لا يتجاوز ٨٠', // l10n:content
      'spikes must be [x, y, w, h] with height at most 80');

  final springs = <List<double>>[];
  final rawSprings = level['springs'];
  if (rawSprings != null) {
    if (rawSprings is! List || rawSprings.length > 10) {
      add('نوابض بصيغة خاطئة أو أكثر من ١٠', 'springs must be a list of at most 10'); // l10n:content
    } else {
      for (final raw in rawSprings) {
        final spring = _nums(raw, 2, 2);
        if (spring == null || !inside(spring[0], spring[1])) {
          add('نابض خارج حدود المرحلة أو بصيغة خاطئة', // l10n:content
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
      add('حرّاس بصيغة خاطئة أو أكثر من ١٠', 'enemies must be a list of at most 10'); // l10n:content
    } else {
      for (final raw in rawEnemies) {
        final e = _nums(raw, 4, 5);
        if (e == null) {
          add('حارس بصيغة خاطئة: [x, y, minX, maxX, speed]', // l10n:content
              'an enemy has the wrong format: [x, y, minX, maxX, speed]');
          continue;
        }
        final speed = e.length > 4 ? e[4] : 55;
        if (speed < 20 || speed > 130) {
          add('سرعة حارس خارج ٢٠–١٣٠', 'enemy speed is outside 20-130'); // l10n:content
        }
        if (e[3] - e[2] < 60) {
          add('مسار دورية حارس أقصر من ٦٠', // l10n:content
              'an enemy patrol is shorter than 60');
        }
        if (e[0] < e[2] || e[0] > e[3]) {
          add('حارس يبدأ خارج مسار دوريته', // l10n:content
              'an enemy starts outside its patrol');
        }
      }
    }
  }
  final rawSaws = level['saws'];
  if (rawSaws != null) {
    if (rawSaws is! List || rawSaws.length > 10) {
      add('مناشير بصيغة خاطئة أو أكثر من ١٠', 'saws must be a list of at most 10'); // l10n:content
    } else {
      for (final raw in rawSaws) {
        final saw = _nums(raw, 2, 5);
        if (saw == null) {
          add('منشار بصيغة خاطئة: [x, y, moveRange, moveSpeed, vertical]', // l10n:content
              'a saw has the wrong format: [x, y, moveRange, moveSpeed, vertical]');
          continue;
        }
        while (saw.length < 5) {
          saw.add(0);
        }
        if (saw[2] < 0 || saw[2] > 220) {
          add('مدى حركة منشار خارج ٠–٢٢٠', 'saw move range is outside 0-220'); // l10n:content
        }
        if (saw[3] < 0 || saw[3] > 0.9) {
          add('سرعة منشار خارج ٠–٠٫٩ دورة/ثانية', // l10n:content
              'saw speed is outside 0-0.9 cycles/second');
        }
        if (!inside(saw[0], saw[1])) {
          add('منشار خارج حدود المرحلة', 'a saw is outside the level'); // l10n:content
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
    add('لا منصة تحت نقطة البداية', 'no platform under the start point'); // l10n:content
    return issues;
  }
  if (goalPlat == null) {
    add('لا منصة تحت بوابة النجم', 'no platform under the star gate'); // l10n:content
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
    add('بوابة النجم غير قابلة للوصول: فجوة أكبر من ١٧٠ أو ارتفاع أكبر من ١٤٠ بلا نابض قريب. قرّب المنصات أو أضف منصة وسيطة أو نابضاً على مسار الجري', // l10n:content
        'the star gate is unreachable: a gap over 170 or a rise over 140 without a nearby spring. Move platforms closer, add a stepping platform, or add a spring on the running path');
  }
  return issues;
}

String _n(double v) =>
    v == v.roundToDouble() ? '${v.toInt()}' : '$v';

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
  b.writeln('      name: ${jsonEncode((level['name'] ?? '').toString())},');
  b.writeln('      hint: ${jsonEncode((level['hint'] ?? '').toString())},');
  b.writeln('      width: ${_n(_num(level['width']) ?? 1500)},');
  final start = _nums(level['start'], 2, 2) ?? [90, 430];
  final goal = _nums(level['goal'], 4, 4) ?? [1300, 368, 64, 92];
  b.writeln('      start: Offset(${_n(start[0])}, ${_n(start[1])}),');
  b.writeln(
      '      goal: Rect.fromLTWH(${goal.map(_n).join(', ')}),');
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
    return main.replaceFirstMapped(
        re, (m) => '// flagship:$marker\n${m.group(1)}$value');
  }

  main = field('title',
      'title: ${jsonEncode((content['title'] ?? '').toString().trim())},');
  main = field('heroName',
      'heroName: ${jsonEncode((content['heroName'] ?? '').toString().trim())},');
  main = field('difficulty',
      'difficulty: ${(_num(content['difficulty']) ?? 2).round()},');
  main = field(
      'soundPack', 'soundPack: SoundPack.${content['soundPack']},');
  final levels = [
    for (final raw in (content['levels'] as List? ?? const []))
      if (raw is Map) _levelDart(Map<String, dynamic>.from(raw)),
  ].join('\n');
  main = main.replaceFirst(
    RegExp(r'// flagship:levels-begin.*?// flagship:levels-end', dotAll: true),
    '// flagship:levels-begin\n$levels\n    // flagship:levels-end',
  );
  main = main.replaceFirst(
      'const bool kArabicUi = true;', 'const bool kArabicUi = $arabicUi;');
  final colors = content['colors'];
  if (colors is Map) {
    for (final e in colors.entries) {
      final hex = '${e.value}'.replaceAll('#', '').toUpperCase();
      main = main.replaceFirst(
        RegExp('static const Color ${e.key} = Color\\(0xFF[0-9A-Fa-f]{6}\\);'),
        'static const Color ${e.key} = Color(0xFF$hex);',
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
      RegExp(r'      theme: ThemeData\(.*?        scaffoldBackgroundColor: Palette\.skyTop,\n      \),\n', dotAll: true),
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
      ? 'كل نص يراه اللاعب (اسم اللعبة والبطل والمراحل والتلميحات) بالعربية الفصحى.' // l10n:content
      // l10n:content — مطالبة مزوّد
      : 'كل نص يراه اللاعب (اسم اللعبة والبطل والمراحل والتلميحات) بالإنجليزية الأمريكية.'; // l10n:content
  // l10n:content — مطالبة مزوّد، ليست نص واجهة
  return '''
قالب «قفزة النجم» مفعَّل لهذا المشروع — قاعدة صارمة:
هذه لعبة منصات بلمسة واحدة، والاستوديو يبنيها من محرك قالب مختبر جاهز: البطل يجري وحده ويرتدّ عن الجدران، واللمسة للقفز (الإمساك المطوّل قفزة أعلى)، والهدف بوابة في نهاية المرحلة، مع عملات وأشواك ومناشير وحرّاس ونوابض وحفظ تقدم وشاشات رئيسية ولعب وإيقاف وفوز. لا تكتب أي كود Dart ولا محركاً ولا شاشات — مهمتك تعبئة المحتوى فقط، والاستوديو يركّب اللعبة ويفحصها قبل البناء.
أخرج كائن JSON واحداً فقط، بلا مقدمة وبلا تعليق وبلا بلوكات كود، بهذا الشكل بالضبط:
{"flagshipContent":true,"title":"اسم اللعبة","heroName":"اسم البطل","difficulty":2,"soundPack":"soft","colors":{"skyTop":"#1B2A5E","skyBottom":"#4A3A8C","ground":"#3D2C63","grass":"#37C978","hero":"#FFC94D","scarf":"#E5484D","coin":"#FFD93B","enemy":"#7C5CD6","gate":"#FFE9A8"},"levels":[{"name":"الخطوة الأولى","hint":"المس الشاشة للقفز","width":1500,"start":[90,430],"goal":[1360,368,64,92],"platforms":[[0,460,520,80],[620,460,380,80],[1120,460,380,80]],"coins":[[300,410],[570,380],[1240,410]],"spikes":[[880,434,90,26]],"saws":[],"enemies":[],"springs":[]}]}
معاني المصفوفات: المنصة [x,y,w,h] أو [x,y,w,h,moveRange,moveSpeed,vertical] حيث vertical صفر أفقي وواحد عمودي؛ العملة والنابض [x,y]؛ الأشواك [x,y,w,h]؛ المنشار [x,y,moveRange,moveSpeed,vertical]؛ الحارس [x,y,minX,maxX,speed] حيث y سطح الأرض الذي يمشي عليه. الإحداثيات: x من اليسار، y من الأعلى، ارتفاع العالم ٥٤٠ والأرض المعتادة سطحها y=460 وارتفاعها ٨٠.
المدىات الآمنة — المدقق يرفض ما خرج عنها قبل البناء: title من محرفين إلى ٤٠، heroName من محرفين إلى ٢٤، difficulty عدد صحيح ١–٥، soundPack واحدة من none/soft/arcade فقط، الألوان #RRGGBB من الحقول المعروضة فقط، المراحل ٤–٦ (الحد الأقصى ١٢)، عرض المرحلة ٩٠٠–٣٢٠٠، المنصات ٢–٤٠، العملات حتى ٣٠، سرعة الحارس ٢٠–١٣٠ ومسار دوريته لا يقل عن ٦٠، سرعة المنصة المتحركة حتى ٠٫٨ ومداها حتى ٢٢٠، سرعة المنشار حتى ٠٫٩.
قواعد تصميم المراحل من فيزياء القالب: الفجوة بين منصتين لا تتجاوز ١٤٠ أبداً، والصعود لدرجة أعلى لا يتجاوز ١١٠، ولا صعود أكبر إلا بنابض على مسار الجري قبل المنصة العالية مباشرة (النابض يقذف حتى ٣٣٠). البوابة فوق منصة أخيرة وملاصقة لنهاية المرحلة تقريباً. المرحلة الأولى تعليمية سهلة بلا حرّاس ولا مناشير، ثم عنصر جديد واحد في كل مرحلة. الطريق الرئيسي يجب أن يُنهى بالجري والقفز دون انتظار: المنصات المتحركة فوق فجوات قصيرة فقط، والنابض على الأرض في طريق البطل لا في مكان جانبي. $lang خذ الاسم والألوان والصعوبة وحزمة الصوت من مخرجات الأقسام التي قبلك إن وجدت، واجعل كل مرحلة مختلفة الشكل لا نسخة مكررة.''';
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
      'خانتك: اسم اللعبة واسم البطل والصعوبة (١–٥) وعدد المراحل (٤–٦) وفكرة كل مرحلة وعنصرها الجديد.', // l10n:content
    'art' =>
      'خانتك: ألوان اللوحة التسعة بصيغة #RRGGBB (skyTop, skyBottom, ground, grass, hero, scarf, coin, enemy, gate) ووصف البطل والعالم بكلمات.', // l10n:content
    'audio' =>
      'خانتك: حزمة صوت واحدة من القائمة المغلقة none/soft/arcade ومزاجها بجملة واحدة. لا تقترح ملفات صوت أو موسيقى خارجية؛ المحرك بلا حزم صوت.', // l10n:content
    'quality' =>
      'خانتك: فحص أن المراحل قابلة للإنهاء (فجوات لا تتجاوز ١٤٠، صعود لا يتجاوز ١١٠ إلا بنابض) وأن المحتوى ضمن المدىات، ونص المتجر.', // l10n:content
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

/// محتوى تجريبي صالح بلا مفتاح: ثلاث مراحل آمنة من نفس القالب، حتى يرى
/// صاحب المشروع اللعبة الحقيقية لا مخرجاً عاماً. يمر بالمدقق والبوت.
String flagshipDemoContent({required bool arabicUi}) {
  final content = arabicUi
      ? <String, dynamic>{
          'flagshipContent': true,
          'title': 'قفزة النجم', // l10n:content
          'heroName': 'النجم الصغير', // l10n:content
          'difficulty': 2,
          'soundPack': 'soft',
          'levels': [
            {
              'name': 'الخطوة الأولى', // l10n:content
              'hint': 'المس الشاشة للقفز — واضغط مطوّلاً لقفزة أعلى', // l10n:content
              'width': 1500,
              'start': [90, 430],
              'goal': [1360, 368, 64, 92],
              'platforms': [
                [0, 460, 520, 80],
                [620, 460, 380, 80],
                [1120, 460, 380, 80],
              ],
              'coins': [
                [300, 410], [570, 380], [1240, 410],
              ],
              'spikes': [
                [880, 434, 90, 26],
              ],
            },
            {
              'name': 'درج النجوم', // l10n:content
              'hint': 'النابض الأزرق يقذفك عالياً', // l10n:content
              'width': 1700,
              'start': [90, 430],
              'goal': [1540, 148, 64, 92],
              'platforms': [
                [0, 460, 420, 80],
                [480, 396, 170, 24],
                [720, 332, 170, 24],
                [960, 396, 170, 24],
                [1200, 460, 220, 80],
                [1470, 240, 230, 24],
              ],
              'coins': [
                [560, 346], [800, 282], [1280, 410], [1560, 190],
              ],
              'springs': [
                [1380, 460],
              ],
            },
            {
              'name': 'دورية الحرّاس', // l10n:content
              'hint': 'ادعس الحارس من فوق لترتدّ', // l10n:content
              'width': 1900,
              'start': [90, 430],
              'goal': [1740, 368, 64, 92],
              'platforms': [
                [0, 460, 560, 80],
                [660, 460, 520, 80],
                [1280, 460, 620, 80],
              ],
              'coins': [
                [610, 380], [900, 410], [1500, 410],
              ],
              'enemies': [
                [900, 460, 720, 1120, 55],
              ],
            },
          ],
        }
      : <String, dynamic>{
          'flagshipContent': true,
          'title': 'Star Leap',
          'heroName': 'Little Star',
          'difficulty': 2,
          'soundPack': 'soft',
          'levels': [
            {
              'name': 'First Step',
              'hint': 'Tap to jump — hold for a higher jump',
              'width': 1500,
              'start': [90, 430],
              'goal': [1360, 368, 64, 92],
              'platforms': [
                [0, 460, 520, 80],
                [620, 460, 380, 80],
                [1120, 460, 380, 80],
              ],
              'coins': [
                [300, 410], [570, 380], [1240, 410],
              ],
              'spikes': [
                [880, 434, 90, 26],
              ],
            },
            {
              'name': 'Star Stairs',
              'hint': 'The blue spring launches you high',
              'width': 1700,
              'start': [90, 430],
              'goal': [1540, 148, 64, 92],
              'platforms': [
                [0, 460, 420, 80],
                [480, 396, 170, 24],
                [720, 332, 170, 24],
                [960, 396, 170, 24],
                [1200, 460, 220, 80],
                [1470, 240, 230, 24],
              ],
              'coins': [
                [560, 346], [800, 282], [1280, 410], [1560, 190],
              ],
              'springs': [
                [1380, 460],
              ],
            },
            {
              'name': 'Guard Patrol',
              'hint': 'Stomp the guard from above to bounce',
              'width': 1900,
              'start': [90, 430],
              'goal': [1740, 368, 64, 92],
              'platforms': [
                [0, 460, 560, 80],
                [660, 460, 520, 80],
                [1280, 460, 620, 80],
              ],
              'coins': [
                [610, 380], [900, 410], [1500, 410],
              ],
              'enemies': [
                [900, 460, 720, 1120, 55],
              ],
            },
          ],
        };
  return const JsonEncoder.withIndent('  ').convert(content);
}
