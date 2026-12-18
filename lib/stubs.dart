// بوابة الاكتمال: لا يُسمّى البناء ناجحًا وفي وسطه شاشة فارغة.
//
// نفس الفحص الذي جُرّب على مشاريع حقيقية (Airport Way: ٦ مشاكل، الآلة الحاسبة
// وrooftop-shadow: صفر) — منقول إلى التطبيق ليعمل قبل كل بناء.
// لا يعتمد على dart analyze: التحليل يمرّ على صندوق رمادي مكتوب فيه
// «Placeholder» لأن الكود سليم نحويًّا.

import 'l10n.dart';
import 'net.dart';

/// نوع النقص.
enum CompletenessKind {
  placeholder,
  emptyBody,
  missingScreen,
  networkMissing,
  liveClaim,
  unusedSettings,
  neverFilled,
  deadCode,
  unknownImport,
  nonAsciiIdentifier,
  themeIgnored,
  duplicateTheme,
  missingRtl,
  missingPersistence,
  placeholderContent,
}

/// نص السطر بلا تعليقات ولا نصوص محرفية — لفحص الأسماء وحدها.
String _codeOnly(String line) {
  var out = line;
  out = out.replaceAll(RegExp(r'//.*$'), '');
  out = out.replaceAll(RegExp(r'/\*.*?\*/'), '');
  // نصوص بين علامتي تنصيص: العربية داخلها نص واجهة لا اسم.
  out = out.replaceAll(RegExp(r'"(?:[^"\\]|\\.)*"'), '""');
  out = out.replaceAll(RegExp(r"'(?:[^'\\]|\\.)*'"), "''");
  return out;
}

/// اسم يحمل حروفًا عربية: class تطبيق، var صفحة، إلخ.
final RegExp _arabicIdentifier = RegExp(r'[\u0600-\u06FF][\u0600-\u06FF0-9_]*');

/// نقص واحد، بمكانه في الملفات، وبكلام عربي صريح.
class CompletenessIssue {
  final CompletenessKind kind;
  final String file;
  final int line;
  final String detail;
  const CompletenessIssue(this.kind, this.file, this.line, this.detail);

  String get where => '$file:$line';
}

/// عبارات تدل على مكان فارغ — عربية وإنجليزية.
const List<String> stubMarks = [
  'placeholder',
  'coming soon',
  'not implemented',
  'not yet implemented',
  'todo',
  'fixme',
  'lorem ipsum',
  // l10n:content — أنماط كشف في كود مولّد
  'قريبًا', // l10n:content
  'قريبا', // l10n:content
  'غير منفّذ', // l10n:content
  'غير منفذ', // l10n:content
  'مكان فارغ', // l10n:content
  'مكان فاضي', // l10n:content — صيغة لهجية تظهر في كود مولَّد قديم
  'لا إعدادات متاحة', // l10n:content
  'غير متاح حاليًا', // l10n:content
  'سيتم إضافة', // l10n:content
  'قيد التطوير', // l10n:content
];

/// استعمال شبكة يحتاج حزمة بعينها: HttpClient وWebSocket من dart:io
/// نفسهما ولا يحتاجان أي حزمة، فلا يُحسبان نقصًا.
const Map<String, List<String>> _networkNeeds = {
  'http': [r'\bhttp\.(get|post|put|delete|Client|read)\b', r'package:http/'],
  'dio': [r'\bDio\s*\(', r'\bdio\.', r'package:dio/'],
  'web_socket_channel': [r'package:web_socket_channel/'],
  'graphql': [r'package:graphql/'],
  'chopper': [r'package:chopper/'],
};

const List<String> _networkDeps = [
  'http',
  'dio',
  'web_socket_channel',
  'graphql',
  'chopper',
];

const List<String> _liveClaims = [
  r'real[\s-]?time',
  r'live (data|traffic|flights?)',
  r'flight[\s-]?tracking',
  r'public flight',
  // l10n:content — أنماط كشف في كود مولّد
  r'بيانات (حية|مباشرة)',
  // l10n:content
  r'الزمن الحقيقي',
];

const Set<String> _frameworkNames = {
  'main',
  'build',
  'createState',
  'initState',
  'dispose',
  'shouldRepaint',
  'paint',
  'didUpdateWidget',
  'didChangeDependencies',
  'didChangeAppLifecycleState',
  'deactivate',
  'reassemble',
  'debugFillProperties',
  'createElement',
  'createRenderObject',
  'updateRenderObject',
  'hashCode',
  'toString',
  'call',
  // أعضاء نموذج معتادة قد لا تُستدعى بعد — ليست كودًا ميتًا يستحق إصلاحًا.
  'toJson',
  'fromJson',
  'copyWith',
};

bool _isComment(String line) {
  final t = line.trimLeft();
  return t.startsWith('//') || t.startsWith('*');
}

/// يعيد كل نقاط النقص في ملفات المشروع (مسار ← محتوى).
/// [design] هو مخرج قسم التصميم، لمقارنة الشاشات الموعودة بالمبنيّة.
List<CompletenessIssue> checkCompleteness(Map<String, String> files,
    {String design = '', bool requireTheme = false, bool arabicUi = false, bool persistenceRequired = false, List<String> blueprintScreens = const []}) {
  final issues = <CompletenessIssue>[];
  final dart = <String, String>{};
  String pubspec = '';
  // مفاتيح خطة البناء تحمل بادئة games/<slug>/ — الفحص والملاحظات يتعاملان
  // مع مسارات lib/ كما كتبها قسم البرمجة، فنزيل البادئة مرة واحدة هنا.
  final prefix = RegExp(r'^games/[^/]+/');
  for (final e in files.entries) {
    final key = e.key.replaceFirst(prefix, '');
    // ملفات الاختبار ليست كود تطبيق: فحص القالب الآلي ينزل مع اللعبة
    // ويعمل في CI، ولا يُحاسب ببوابة اكتمال الشاشات.
    if (key.endsWith('.dart') && !key.startsWith('test/')) dart[key] = e.value;
    if (key.endsWith('pubspec.yaml')) pubspec = e.value;
  }

  // ١) علامات مكان فارغ
  // «مؤقتاً/مؤقت» وحدها ليست مكانًا فارغًا: «توقف مؤقتاً» و«اللعبة متوقفة
  // مؤقتاً» نصّا إيقاف مشروعان. تُمسك فقط بسياق اعتراف بالنقص
  // («حل مؤقت»، «مؤقتاً حتى…») أو كنص وحيد في شاشة بلا أي تفاعل.
  final temporaryWord = RegExp(r'مؤقت(اً|ا|ة|ين)?'); // l10n:content
  final temporaryStubContext =
      RegExp(r'(حل|بديل|نسخة|شاشة|صفحة) مؤقت|مؤقت(اً|ا)? حتى'); // l10n:content
  final interactionMark = RegExp(
      r'\b(ElevatedButton|TextButton|OutlinedButton|IconButton|FloatingActionButton|InkWell|GestureDetector|ListTile|Checkbox|Switch|Slider|TextField|TextFormField)\b|\bon(Pressed|Tap|Changed)\s*:');
  for (final e in dart.entries) {
    final lines = e.value.split('\n');
    final hasInteraction = interactionMark.hasMatch(e.value);
    final textCount = RegExp(r'\bText\s*\(').allMatches(e.value).length;
    for (var i = 0; i < lines.length; i++) {
      final low = lines[i].toLowerCase();
      var hit = false;
      for (final mark in stubMarks) {
        if (!low.contains(mark)) continue;
        // حدود كلمة للعلامات اللاتينية: placeholderText اسم متغير
        // مشروع، و«todolist» ليست TODO.
        if (RegExp(r'^[a-z ]+$').hasMatch(mark) &&
            !RegExp('\\b${RegExp.escape(mark)}\\b').hasMatch(low)) {
          continue;
        }
        // «قريبًا» وحدها كلام مشروع («الموعد قريبًا»): تُمسك فقط نصًا
        // قصيرًا وحده أو بسياق وعد بميزة غائبة.
        if ((mark == 'قريبًا' || mark == 'قريبا') && // l10n:content
            !RegExp(r'سيتم|ستتوفر|يأتي|قريبًا\s*[\)\],]').hasMatch(lines[i]) && // l10n:content
            lines[i].trim().length > 40) {
          continue;
        }
        issues.add(CompletenessIssue(
            CompletenessKind.placeholder,
            e.key,
            i + 1,
            _isComment(lines[i])
                // l10n:content — وصف داخلي في تقرير الفحص
                ? 'تعليق يعترف بالنقص: ${lines[i].trim()}'
                // l10n:content — وصف داخلي في تقرير الفحص
                : 'نص مكان فارغ: ${lines[i].trim()}'));
        hit = true;
        break;
      }
      if (hit) continue;
      if (temporaryWord.hasMatch(lines[i]) &&
          (temporaryStubContext.hasMatch(lines[i]) ||
              (!hasInteraction && textCount <= 2))) {
        issues.add(CompletenessIssue(
            CompletenessKind.placeholder,
            e.key,
            i + 1,
            // l10n:content — وصف داخلي في تقرير الفحص
            'نص مكان فارغ: ${lines[i].trim()}'));
        continue;
      }
      if (RegExp(r'\bPlaceholder\(').hasMatch(lines[i])) {
        issues.add(CompletenessIssue(CompletenessKind.placeholder, e.key, i + 1,
            // l10n:content
            'ويدجت Placeholder: ${lines[i].trim()}'));
      }
    }
  }

  // ٢) حاويات بلا محتوى — بوسائطها كاملة حتى القوس المقابل، لا
  // أول ٤٠٠ محرف: طفل بعد زخرفة طويلة محتوى حقيقي لا مكان فارغ.
  for (final e in dart.entries) {
    for (final m
        in RegExp(r'(Container|Center|ColoredBox)\s*\(').allMatches(e.value)) {
      final open = e.value.indexOf('(', m.start);
      final close = _matchingParen(e.value, open);
      if (close < 0) continue;
      final args = e.value.substring(open + 1, close);
      final hasChild = RegExp(r'\bchild\s*:').hasMatch(args);
      final hasContent =
          RegExp(r'\b(decoration|image|gradient|color|width|height|constraints|padding|margin|alignment)\s*:')
              .hasMatch(args);
      if (hasChild || hasContent) continue;
      final line = '\n'.allMatches(e.value.substring(0, m.start)).length + 1;
      issues.add(CompletenessIssue(CompletenessKind.emptyBody, e.key, line,
          // l10n:content
          'حاوية بلا محتوى: ${e.value.substring(m.start, close + 1).split('\n').first.trim()}'));
    }
  }

  // ٣) شاشات موعودة في التصميم بلا مقابل في الكود
  final planned = _plannedScreens(design);
  if (planned.isNotEmpty) {
    final built = <String>[];
    for (final e in dart.entries) {
      for (final m in RegExp(r'class\s+([A-Za-z0-9_]+)\b').allMatches(e.value)) {
        built.add(m.group(1)!);
      }
      for (final m
          in RegExp(r"static const String routeName = '([^']+)'").allMatches(e.value)) {
        built.add(m.group(1)!);
      }
    }
    final norm = built.map((b) => b.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')).join(' ');
    for (final name in planned) {
      final words = name
          .split(RegExp(r'[^A-Za-z]+'))
          .where((w) => w.length > 2)
          .map((w) => w.toLowerCase())
          .toList();
      if (words.isEmpty) continue;
      final found = words.any((w) => norm.contains(w));
      if (!found) {
        issues.add(CompletenessIssue(CompletenessKind.missingScreen, '', 0,
            // l10n:content
            'شاشة «$name» موعودة في التصميم ولا يوجد كود لها'));
      }
    }
  }

  // ٤) شبكة بلا حزمتها: كل استعمال يُقارن بحزمته هو، ووجود حزمة
  // أخرى لا يغطيه. التعليقات لا تُحسب استعمالًا.
  final deps = _pubspecDeps(pubspec);
  final netHits = <CompletenessIssue>[];
  var usesNetwork = false;
  for (final e in dart.entries) {
    final lines = e.value.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (_isComment(lines[i])) continue;
      if (RegExp(r'\b(HttpClient|WebSocket)\b').hasMatch(lines[i])) {
        usesNetwork = true;
      }
      for (final need in _networkNeeds.entries) {
        if (!need.value.any((p) => RegExp(p).hasMatch(lines[i]))) continue;
        usesNetwork = true;
        if (deps.contains(need.key)) continue;
        netHits.add(CompletenessIssue(CompletenessKind.networkMissing, e.key,
            i + 1,
            // l10n:content
            'يستعمل حزمة ${need.key} وهي ليست في pubspec: ${lines[i].trim()}'));
        break;
      }
    }
  }
  issues.addAll(netHits);
  final hasNetDep = deps.any(_networkDeps.contains);

  // ٥) ادعاء بيانات حية بلا شبكة
  if (!usesNetwork && !hasNetDep) {
    for (final e in dart.entries) {
      final lines = e.value.split('\n');
      for (var i = 0; i < lines.length; i++) {
        if (_isComment(lines[i])) continue;
        for (final p in _liveClaims) {
          if (RegExp(p, caseSensitive: false).hasMatch(lines[i])) {
            issues.add(CompletenessIssue(CompletenessKind.liveClaim, e.key, i + 1,
                // l10n:content
                'يوعد ببيانات حية/واجهة برمجية بلا أي شبكة: ${lines[i].trim()}'));
            break;
          }
        }
      }
    }
  }

  // ٦) إعدادات تُحفظ ولا يقرأها أحد
  for (final e in dart.entries) {
    if (!RegExp(r'Future<void>\s+_?save\w*').hasMatch(e.value)) continue;
    final keys = RegExp(r"'(\w+)'\s*:")
        .allMatches(e.value)
        .map((m) => m.group(1)!)
        .toSet();
    if (keys.isEmpty) continue;
    final readElsewhere = dart.entries.any((o) =>
        o.key != e.key && keys.any((k) => o.value.contains(k)));
    if (readElsewhere) continue;
    final line = '\n'.allMatches(e.value.substring(
                0, e.value.indexOf(RegExp(r'Future<void>\s+_?save'))))
            .length +
        1;
    issues.add(CompletenessIssue(CompletenessKind.unusedSettings, e.key, line,
        // l10n:content
        'يحفظ ${keys.join(', ')} ولا أحد يقرأها'));
  }

  // ٧) قوائم لا تُملأ أبدًا
  for (final e in dart.entries) {
    final m = RegExp(r'Future<List<\w+>>\s+(load\w+)').firstMatch(e.value);
    if (m == null) continue;
    if (!RegExp(r'catch\s*\([^)]*\)\s*\{\s*return\s*\[\]').hasMatch(e.value)) {
      continue;
    }
    final load = m.group(1)!;
    final writer = 'save${load.substring(4)}';
    if (!RegExp('Future<void>\\s+$writer\\b').hasMatch(e.value)) continue;
    var called = false;
    for (final o in dart.entries) {
      if (o.key == e.key) continue;
      final isScreen = o.key.contains('/screens/') ||
          o.key.endsWith('/main.dart') ||
          o.key == 'lib/main.dart';
      if (!isScreen) continue;
      if (RegExp('\\b$writer\\b').hasMatch(o.value)) {
        called = true;
        break;
      }
    }
    if (called) continue;
    final line = '\n'.allMatches(e.value.substring(0, m.start)).length + 1;
    issues.add(CompletenessIssue(CompletenessKind.neverFilled, e.key, line,
        // l10n:content
        '$load ترجع فارغًا عند أي خطأ، و$writer لا يناديه أحد — القائمة تبقى فارغة'));
  }

  // ٨) كود لا يناديه أحد
  final defs = <(String, int, String)>[];
  for (final e in dart.entries) {
    // ملف السمة يكتبه الاستوديو من المخطط؛ إصلاحه ليس بيد الموديل.
    if (e.key.endsWith('lib/theme/app_theme.dart')) continue;
    final lines = e.value.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final t = lines[i].trim();
      if (t.startsWith('//')) continue;
      // عضو يعلوه @override يناديه الإطار، لا كود ميت.
      if (i > 0 && lines[i - 1].trim().startsWith('@override')) continue;
      final m = RegExp(
              r'^(class|Future<[^>]*>|void|String|int|double|bool)\s+([A-Za-z_][A-Za-z0-9_]*)')
          .firstMatch(t);
      if (m == null) continue;
      final name = m.group(2)!;
      if (_frameworkNames.contains(name)) continue;
      defs.add((e.key, i + 1, name));
    }
  }
  // العدّ على الكود وحده: ذكر الاسم في تعليق أو نص لا يجعله مستعملًا.
  final codeOnlyAll = [
    for (final e in dart.entries) e.value.split('\n').map(_codeOnly).join('\n'),
  ].join('\n');
  for (final d in defs) {
    final uses =
        RegExp('\\b${RegExp.escape(d.$3)}\\b').allMatches(codeOnlyAll).length;
    if (uses <= 1) {
      issues.add(CompletenessIssue(CompletenessKind.deadCode, d.$1, d.$2,
          // l10n:content
          'كود لا يناديه أحد: ${d.$3}'));
    }
  }

  // ٩) استيراد حزمة ليست في pubspec: الموديل يخترع حزمًا، والبناء يسقط عند analyze.
  final pkgRe = RegExp(r"^\s*import\s+['\x22]package:([A-Za-z0-9_]+)/");
  for (final e in dart.entries) {
    final lines = e.value.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final m = pkgRe.firstMatch(lines[i]);
      if (m == null) continue;
      final pkg = m.group(1)!;
      if (pkg == 'flutter') continue;
      if (deps.contains(pkg)) continue;
      // حزمة المشروع نفسه (name في pubspec) استيرادها مشروع دائمًا.
      if (pkg == _pubspecName(pubspec)) continue;
      issues.add(CompletenessIssue(CompletenessKind.unknownImport, e.key, i + 1,
          // l10n:content
          'استيراد حزمة «$pkg» غير موجودة في pubspec.yaml'));
    }
  }

  // ١٠) معرّفات عربية: Dart يرفض الحروف العربية في أسماء الأنواع والمتغيّرات.
  for (final e in dart.entries) {
    final lines = e.value.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final code = _codeOnly(lines[i]);
      if (code.trim().isEmpty) continue;
      final id = _arabicIdentifier.firstMatch(code);
      if (id == null) continue;
      issues.add(CompletenessIssue(CompletenessKind.nonAsciiIdentifier, e.key,
          i + 1,
          // l10n:content
          'اسم بـ«${id.group(0)}» حروف عربية — Dart يرفضها في الأسماء'));
    }
  }

  // ١١) السمة المطلوبة: شاشات المخطط لازم تستورد ملف السمة المولَّد.
  if (requireTheme) {
    final users = dart.entries.where((e) =>
        !e.key.endsWith('theme/app_theme.dart') &&
        (e.value.contains('Widget') || e.value.contains('MaterialApp')));
    var importers = 0;
    for (final e in dart.entries) {
      if (e.key.endsWith('theme/app_theme.dart')) continue;
      if (!RegExp(r'''import\s+['"][^'"]*theme/app_theme\.dart['"]''').hasMatch(e.value)) {
        continue;
      }
      // الاستيراد وحده لا يكفي («قصة القمر»: ملف معتمد لا تستعمله شاشة):
      // لازم استعمال فعلي لعضو من AppTheme في الملف المستورد نفسه.
      if (!RegExp(r'\bAppTheme\s*\.').hasMatch(e.value)) continue;
      importers++;
    }
    if (users.isNotEmpty && importers == 0) {
      issues.add(CompletenessIssue(
          CompletenessKind.themeIgnored,
          'lib/theme/app_theme.dart',
          0,
          // l10n:content
          'لا شاشة تستورد ملف السمة المولَّد — الشكل المعتمد غير مستعمل'));
    }
  }

  // ١٢) ملف سمة ثانٍ: الموديل يخترع AppTheme خاصًّا به بدل المولَّد.
  for (final e in dart.entries) {
    if (e.key.endsWith('theme/app_theme.dart')) continue;
    if (!RegExp(r'class\s+AppTheme\b').hasMatch(e.value)) continue;
    issues.add(CompletenessIssue(
        CompletenessKind.duplicateTheme,
        e.key,
        0,
        // l10n:content
        'ملف سمة ثانٍ باسم AppTheme — الشاشات تستورد theme/app_theme.dart المولَّد وحده'));
  }

  // ١٣) واجهة عربية بلا اتجاه RTL على مستوى التطبيق كله.
  if (arabicUi) {
    final main = (dart['lib/main.dart'] ?? '')
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('//'))
        .join('\n');
    final hasDirectionality = RegExp(r'\bDirectionality\s*\(').hasMatch(main);
    if (!hasDirectionality || !main.contains('TextDirection.rtl')) {
      issues.add(const CompletenessIssue(
          CompletenessKind.missingRtl,
          'lib/main.dart',
          1,
          // l10n:content
          'الواجهة عربية ولا يوجد Directionality مع TextDirection.rtl في lib/main.dart'));
    }
  }

  // ١٤) الحفظ المحلي: مخزن مشروط واحد، وdart:io في ملفه وحده.
  const storeEntry = 'lib/storage/app_store.dart';
  const storeIo = 'lib/storage/app_store_io.dart';
  const storeStub = 'lib/storage/app_store_stub.dart';
  for (final e in dart.entries) {
    final lines = e.value.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (e.key != storeIo &&
          RegExp(r"""^\s*import\s+['"]dart:io['"]""").hasMatch(line)) {
        issues.add(CompletenessIssue(
            CompletenessKind.missingPersistence, e.key, i + 1,
            // l10n:content
            'استيراد dart:io خارج lib/storage/app_store_io.dart يكسر بناء الويب'));
      }
      if (line.contains('Directory.systemTemp.path')) {
        issues.add(CompletenessIssue(
            CompletenessKind.missingPersistence, e.key, i + 1,
            // l10n:content
            'حفظ نهائي في Directory.systemTemp مرفوض: مؤقت وقد يمسحه النظام'));
      }
      if (e.key != storeEntry && line.contains('app_store_io.dart')) {
        issues.add(CompletenessIssue(
            CompletenessKind.missingPersistence, e.key, i + 1,
            // l10n:content
            'لا تستورد app_store_io.dart مباشرة؛ استورد app_store.dart المشروط'));
      }
    }
  }
  if (persistenceRequired) {
    void missing(String detail) {
      issues.add(CompletenessIssue(
          CompletenessKind.missingPersistence, 'lib/main.dart', 1, detail));
    }
    final entry = dart[storeEntry] ?? '';
    if (!entry.contains('dart.library.io') ||
        !entry.contains('app_store_io.dart') ||
        !entry.contains('app_store_stub.dart')) {
      // l10n:content
      missing('ينقص تصدير مشروط في lib/storage/app_store.dart على dart.library.io');
    }
    final io = dart[storeIo] ?? '';
    if (!io.contains("import 'dart:io'") ||
        !io.contains('class AppStore') ||
        !io.contains('Future<Map<String, dynamic>> load') ||
        !io.contains('Future<void> save') ||
        !io.contains('jsonEncode') ||
        !io.contains('jsonDecode') ||
        !io.contains('studio_store')) {
      // l10n:content
      missing('ينقص مخزن JSON أصلي كامل في lib/storage/app_store_io.dart بواجهة AppStore.load/save');
    }
    final stub = dart[storeStub] ?? '';
    if (!stub.contains('class AppStore') ||
        !stub.contains('Future<Map<String, dynamic>> load') ||
        !stub.contains('Future<void> save') ||
        stub.contains("import 'dart:io'")) {
      // l10n:content
      missing('ينقص بديل ويب في lib/storage/app_store_stub.dart بنفس واجهة AppStore وبلا dart:io');
    }
    final appCode = dart.entries
        .where((e) => !e.key.startsWith('lib/storage/'))
        .map((e) => e.value)
        .join('\n');
    if (!appCode.contains('app_store.dart') || !appCode.contains('AppStore.load(')) {
      // l10n:content
      missing('لا يوجد تحميل AppStore.load عند بدء التطبيق من كود التطبيق');
    }
    if (!appCode.contains('AppStore.save(')) {
      // l10n:content
      missing('لا يوجد حفظ AppStore.save بعد تغييرات المستخدم');
    }
  }

  // ١٥) محتوى قالب مكرر: أسئلة مرقّمة وخيارات أ/ب/ج/د ليست محتوى حقيقيًا.
  final allCode = dart.values.join('\n');
  final indexed = RegExp(r'(السؤال|عنصر|خيار|Question|Item|Option)\s*\$\{')
      .allMatches(allCode).length;
  final letterLists =
      RegExp(r"\[\s*'أ'\s*,\s*'ب'\s*,\s*'ج'\s*,\s*'د'\s*\]")
          .allMatches(allCode).length;
  if (indexed >= 1 && letterLists >= 1 || letterLists >= 3) {
    issues.add(const CompletenessIssue(
        CompletenessKind.placeholderContent, 'lib/main.dart', 1,
        // l10n:content
        'محتوى قالب مكرر (أسئلة مرقّمة/خيارات أ ب ج د) — اكتب محتوى حقيقيًا كاملًا داخل الكود'));
  }

  // ١٦) تغطية شاشات المخطط المعتمد: شرطان معًا حتى لا نعاقب التبويبات،
  // وبمرادفات عربية/إنجليزية حتى لا تُرفض شاشة مبنية باسم مرادف
  // («قصة القمر»: المخطط «القائمة الرئيسية» والواجهة «قائمة اللعبة»
  // في lib/screens/main_menu.dart — نفس الشاشة).
  if (blueprintScreens.isNotEmpty) {
    final screenClasses =
        RegExp(r'class\s+\w+(Screen|Page)\b').allMatches(allCode).length;
    final scaffolds = RegExp(r'Scaffold\s*\(').allMatches(allCode).length;
    // حوار نهاية/نتيجة سطح مبني فعليًا وإن لم يكن شاشة مستقلة:
    // AlertDialog أو صنف *Dialog يضيف سطحًا واحدًا على الأقل.
    final dialogClasses =
        RegExp(r'class\s+\w+Dialog\b').allMatches(allCode).length;
    final alertDialogs = RegExp(r'AlertDialog\s*\(').allMatches(allCode).length;
    final dialogs = dialogClasses > alertDialogs ? dialogClasses : alertDialogs;
    final baseBuilt = screenClasses > scaffolds ? screenClasses : scaffolds;
    final built = baseBuilt + dialogs;
    // دليل البناء: نص الكود + مسارات الملفات + أسماء الأصناف مفككة.
    final evidence = StringBuffer(_normalizeScreenText(allCode));
    for (final e in dart.entries) {
      evidence.write(' ${_normalizeScreenText(e.key.replaceAll(RegExp(r'[/_\-.]'), ' '))}');
      for (final m in RegExp(r'class\s+([A-Za-z0-9_]+)').allMatches(e.value)) {
        evidence.write(
            ' ${_normalizeScreenText(m.group(1)!.replaceAllMapped(RegExp(r'(?<=[a-z0-9])(?=[A-Z])'), (_) => ' '))}');
      }
    }
    final evidenceText = evidence.toString();
    final evidenceConcepts = _screenConceptsOf(evidenceText);
    for (final name in blueprintScreens) {
      if (_blueprintScreenCovered(name, evidenceText, evidenceConcepts)) {
        continue;
      }
      if (built < blueprintScreens.length - 1) {
        issues.add(CompletenessIssue(
            CompletenessKind.missingScreen, 'lib/main.dart', 1,
            // l10n:content
            'شاشة المخطط المعتمد «$name» غير مبنية ولا يظهر اسمها في الواجهة'));
      }
    }
  }

  return issues;
}




/// تطبيع نص شاشة للمقارنة: تشكيل وهمزات وتاء مربوطة وألف مقصورة و«ال» التعريف.
String _normalizeScreenText(String s) {
  var out = s.toLowerCase();
  out = out.replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '');
  out = out
      .replaceAll('إ', 'ا')
      .replaceAll('أ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
  return out;
}

String _screenToken(String w) {
  var t = _normalizeScreenText(w).trim();
  if (t.startsWith('ال') && t.length > 4) t = t.substring(2);
  return t;
}

/// مرادفات شاشات شائعة: كلمة واحدة تكفي لاعتبار الشاشة نفسها مبنية.
const Map<String, Set<String>> _screenSynonyms = {
  'home': {'رئيسيه', 'قائمه', 'بدايه', 'افتتاحيه', 'home', 'main', 'menu', 'start', 'landing'},
  'settings': {'اعدادات', 'اعداد', 'ضبط', 'خيارات', 'تفضيلات', 'settings', 'options', 'preferences', 'config', 'configuration'},
  'game': {'لعب', 'لعبه', 'مباراه', 'game', 'play', 'gameplay'},
  'levels': {'مراحل', 'مرحله', 'مستويات', 'مستوي', 'خرائط', 'خريطه', 'levels', 'level', 'stages', 'stage', 'worlds', 'map'},
  'shop': {'متجر', 'دكان', 'شراء', 'shop', 'store', 'market'},
  'profile': {'ملف', 'حساب', 'شخصي', 'profile', 'account'},
  'stats': {'احصائيات', 'نتيجه', 'نتائج', 'نقاط', 'تقدم', 'انجازات', 'stats', 'result', 'results', 'score', 'points', 'progress', 'achievements'},
  'help': {'مساعده', 'تعليمات', 'شرح', 'دليل', 'كيف', 'help', 'tutorial', 'instructions', 'guide', 'how'},
  'pause': {'ايقاف', 'توقف', 'موقت', 'استراحه', 'pause', 'paused', 'resume'},
  'win': {'فوز', 'فزت', 'ربحت', 'انتصار', 'win', 'won', 'winner', 'victory', 'champion'},
  'lose': {'خساره', 'خسرت', 'هزيمه', 'lose', 'lost', 'loser', 'defeat', 'failed'},
  // نهاية اللعبة عائلة واحدة: المخطط «نهاية اللعبة» قد تُبنى واجهةً
  // «انتهت اللعبة» أو «النتيجة» أو حوار GameOverDialog بلا شاشة مستقلة
  // (لقطة إبراهيم 2026-12-17 22:53، studio-73).
  'endgame': {'نهايه', 'انتهت', 'انتهاء', 'ختام', 'اخيره', 'نتيجه', 'فوز', 'فزت', 'خساره', 'خسرت', 'end', 'final', 'result', 'gameover'},
  'list': {'عناصر', 'list', 'items'},
  'add': {'اضافه', 'add', 'new', 'create'},
  'detail': {'تفاصيل', 'detail', 'details', 'view'},
  'search': {'بحث', 'search', 'find'},
  'summary': {'ملخص', 'اجمالي', 'summary', 'total'},
  'history': {'سجل', 'history', 'log'},
  'cart': {'سله', 'عربه', 'cart', 'basket'},
  'favorites': {'مفضله', 'favorites', 'favourites'},
  'about': {'حول', 'about', 'info'},
};

const Set<String> _screenStopWords = {
  'شاشه', 'صفحه', 'screen', 'page', 'ال', 'في', 'من', 'الي',
};

Set<String> _screenConceptsOf(String normalizedText) {
  final concepts = <String>{};
  final tokens = normalizedText
      .split(RegExp(r'[^\u0600-\u06FFa-z0-9]+'))
      .map(_screenToken)
      .where((w) => w.isNotEmpty)
      .toSet();
  for (final e in _screenSynonyms.entries) {
    if (e.value.map(_screenToken).any(tokens.contains)) concepts.add(e.key);
  }
  // «GameOver» مفككة من اسم صنف تصير game + over، وحوار النتيجة
  // AlertDialog مع كلمة نهاية/فوز/خسارة دليل بناء فعلي لا شاشة وهمية.
  if (tokens.contains('game') && tokens.contains('over')) {
    concepts.add('endgame');
    concepts.add('lose');
  }
  final hasDialog = tokens.contains('dialog') ||
      tokens.contains('alertdialog') ||
      normalizedText.contains('alertdialog');
  if (hasDialog &&
      (concepts.contains('endgame') ||
          concepts.contains('win') ||
          concepts.contains('lose') ||
          concepts.contains('stats'))) {
    concepts.add('endgame');
  }
  return concepts;
}

bool _blueprintScreenCovered(
    String name, String evidenceText, Set<String> evidenceConcepts) {
  final normalizedName = _normalizeScreenText(name);
  if (normalizedName.isNotEmpty && evidenceText.contains(normalizedName)) {
    return true;
  }
  final tokens = name
      .split(RegExp(r'[^\u0600-\u06FFA-Za-z0-9]+'))
      .map(_screenToken)
      .where((w) => w.length >= 3 && !_screenStopWords.contains(w))
      .toList();
  if (tokens.isEmpty) return true;
  // مرادف واحد معروف يكفي: «القائمة الرئيسية» و«قائمة اللعبة» وmain_menu
  // كلها مفهوم home. أما شاشة بمفهوم غائب فعلًا (متجر بلا أي دليل) فتُمسك.
  final nameConcepts = _screenConceptsOf(normalizedName);
  if (nameConcepts.any(evidenceConcepts.contains)) return true;
  // أو كل كلمات الاسم الدالة ظاهرة في الكود/المسارات/الأصناف.
  final evidenceTokens = evidenceText
      .split(RegExp(r'[^\u0600-\u06FFa-z0-9]+'))
      .map(_screenToken)
      .toSet();
  return tokens.every(evidenceTokens.contains);
}

List<String> _plannedScreens(String design) {
  final out = <String>[];
  for (final line in design.split('\n')) {
    if ('|'.allMatches(line).length < 3) continue;
    final cells = line
        .trim()
        .replaceAll(RegExp(r'^\||\|$'), '')
        .split('|')
        .map((c) => c.replaceAll('*', '').trim())
        .toList();
    if (cells.isEmpty) continue;
    if (!RegExp(r'^\d+$').hasMatch(cells.first)) continue;
    if (cells.length < 2) continue;
    out.add(cells[1]);
  }
  return out;
}

String _pubspecName(String pubspec) {
  final m = RegExp(r'^name:\s*([A-Za-z0-9_]+)', multiLine: true)
      .firstMatch(pubspec);
  return m?.group(1) ?? '';
}

Set<String> _pubspecDeps(String pubspec) {
  final deps = <String>{};
  var inside = false;
  for (final line in pubspec.split('\n')) {
    if (RegExp(r'^dependencies\s*:').hasMatch(line)) {
      inside = true;
      continue;
    }
    if (inside) {
      if (line.trim().isNotEmpty && !line.startsWith(' ')) {
        inside = false;
        continue;
      }
      final m = RegExp(r'^\s{2}([a-zA-Z0-9_]+)\s*:').firstMatch(line);
      if (m != null) deps.add(m.group(1)!);
    }
  }
  return deps;
}

/// سقف ملاحظة إصلاح البوابة: نقطة واحدة مركّزة، لا قائمة طويلة ترفضها
/// حدود المزوّد («الطلب أكبر من المسموح» في «قصة القمر»).
const int stubRepairNoteMaxChars = 1200;

/// ملاحظة إصلاح تُرسل إلى قسم البرمجة كما هي: **نقطة واحدة فقط** في كل
/// مرة (الأعلى أولوية)، وتوجيهها الخاص وحده، وبسقف حجم آمن. البوابة
/// تعيد الفحص بعد الإصلاح فتأتي النقطة التالية في طلب صغير آخر، بدل
/// طلب واحد كبير يُرفض كله.
String stubRepairNote(List<CompletenessIssue> issues) {
  if (issues.isEmpty) return '';
  int priority(CompletenessKind k) => switch (k) {
        CompletenessKind.unknownImport ||
        CompletenessKind.nonAsciiIdentifier =>
          0,
        CompletenessKind.missingRtl ||
        CompletenessKind.missingPersistence ||
        CompletenessKind.themeIgnored ||
        CompletenessKind.duplicateTheme =>
          1,
        CompletenessKind.placeholder ||
        CompletenessKind.placeholderContent ||
        CompletenessKind.emptyBody ||
        CompletenessKind.missingScreen =>
          2,
        _ => 3,
      };
  final ordered = [...issues]
    ..sort((a, b) => priority(a.kind).compareTo(priority(b.kind)));
  final issue = ordered.first;
  final b = StringBuffer();
  // l10n:content — مطالبة مزوّد
  b.writeln('أصلح هذه النقطة الواحدة فقط، ولا تغيّر شيئًا آخر:');
  final detail = issue.detail.length > 300
      ? '${issue.detail.substring(0, 300)}…'
      : issue.detail;
  b.writeln('- ${issue.where} $detail');
  switch (issue.kind) {
    case CompletenessKind.missingRtl:
      // l10n:content — مطالبة مزوّد
      b.writeln('أضف اتجاه RTL إلى MaterialApp في lib/main.dart بهذا الشكل بالضبط: '
          'builder: (context, child) => Directionality(textDirection: TextDirection.rtl, '
          'child: child ?? const SizedBox.shrink()),');
    case CompletenessKind.missingPersistence:
      // l10n:content — مطالبة مزوّد
      b.writeln('أصلح الحفظ المحلي بالمخزن المشروط بالضبط: أنشئ '
          'lib/storage/app_store.dart بسطر export مشروط على dart.library.io، '
          'وlib/storage/app_store_io.dart بواجهة AppStore.load/save وحفظ JSON '
          'في studio_store الدائم، وlib/storage/app_store_stub.dart بنفس الواجهة '
          'وبلا dart:io. لا تستورد dart:io ولا app_store_io.dart من أي شاشة، '
          'ولا تحفظ نهائيًّا في Directory.systemTemp. حمّل بـAppStore.load عند '
          'البدء، واحفظ بـAppStore.save فورًا بعد كل إضافة أو تعديل أو حذف أو '
          'نتيجة أو إعداد.');
    case CompletenessKind.themeIgnored:
      // l10n:content — مطالبة مزوّد
      b.writeln('استعمل السمة المعتمدة فعلًا: في lib/main.dart استورد '
          "'theme/app_theme.dart' (ومن الشاشات '../theme/app_theme.dart') "
          'وضع theme: AppTheme.theme() في MaterialApp، واستعمل أعضاء '
          'AppTheme المعلنة (primary/color0..3/radius/gap) بدل ألوان من عندك. '
          'لا تنشئ ملف سمة ثانيًا ولا تعدّل lib/theme/app_theme.dart نفسه.');
    case CompletenessKind.duplicateTheme:
      // l10n:content — مطالبة مزوّد
      b.writeln('احذف ملف السمة الثاني الذي عرّفت فيه AppTheme، واستورد '
          'theme/app_theme.dart المولَّد من المخطط واستعمل AppTheme.theme() '
          'في MaterialApp. لا تعدّل lib/theme/app_theme.dart نفسه.');
    case CompletenessKind.missingScreen:
      // l10n:content — مطالبة مزوّد
      b.writeln('ابنِ هذه الشاشة وحدها تنفيذًا حقيقيًا يعمل بلا خدمة خارجية، '
          'واربطها بالتنقل من الشاشة الرئيسية، واجعل عنوانها الظاهر مطابقًا '
          'لاسمها في المخطط المعتمد.');
    case CompletenessKind.placeholder ||
          CompletenessKind.placeholderContent ||
          CompletenessKind.emptyBody:
      // l10n:content — مطالبة مزوّد
      b.writeln('استبدل هذا المكان الفارغ وحده بتنفيذ حقيقي يعمل بلا خدمة '
          'خارجية: بيانات محلية حقيقية، أو رسم فعلي، أو شاشة تقول للمستخدم '
          'بصراحة ما تحتاجه الفكرة. لا تكتب placeholder ولا TODO ولا «قريبًا».');
    default:
      // l10n:content — مطالبة مزوّد
      b.writeln('نفّذ الإصلاح في الملف المذكور بالضبط، وأعد إخراج الملفات كاملة.');
  }
  final note = b.toString();
  return note.length <= stubRepairNoteMaxChars
      ? note
      : note.substring(0, stubRepairNoteMaxChars);
}

/// الرسالة الصريحة للمستخدم: تقول ما الناقص بالضبط، لا «نجح».
String stubPlainMessage(List<CompletenessIssue> issues) {
  if (issues.isEmpty) return '';
  final b = StringBuffer();
  // l10n:content
  b.write(tr('لم أعدّ هذا البناء ناجحًا: فيه نقص مثبت بالفحص. '));
  b.write(tr('الناقص ${issues.length} نقطة، وأولها: '));
  final shown = issues.take(4).map((i) => '${i.detail} (${i.where})').join(' • ');
  b.write(shown);
  b.write(tr('لن أنشر بناءً ناقصًا على أنه كامل.'));
  return b.toString();
}

/// توافق مع النداءات القديمة: الأماكن الفارغة وحدها.
List<CompletenessIssue> findStubs(Map<String, String> files) =>
    checkCompleteness(files)
        .where((i) =>
            i.kind == CompletenessKind.placeholder ||
            i.kind == CompletenessKind.emptyBody)
        .toList();

/// لماذا لم يُصلح الناقص: حصة خلصت، أم عطل آخر. الرسالة تقول السبب وطريق الخروج.
bool repairBlockedByQuota(Object e) {
  if (e is ProviderBusy) return true;
  final m = e is ApiException ? '${e.message} ${e.raw}' : e.toString();
  // حصة/رصيد: 429 أو كلمة الحصة. أمّا 410/5028/5035 فموديل مسحوب لا حصة.
  return m.contains('429') || // l10n:content — مطابقة رسالة مزوّد
      m.contains('quota') || // l10n:content — مطابقة رسالة مزوّد
      m.contains('الحصة');
}

/// رسالة صريحة حين يجد الفحص نقصًا ولا يستطيع الإصلاح: تقول إن الشاشة ناقصة،
/// وإن الحصة هي المانع، وما يفتح الطريق — لا رقم 429 خامًّا يبدو كعطل.
String repairBlockedMessage(Object e, List<CompletenessIssue> issues) {
  final detail = stubPlainMessage(issues);
  if (repairBlockedByQuota(e)) {
    return [
      tr('الشاشة ناقصة، ولا توجد حصة عند المزوّد لإصلاحها الآن — البناء متوقف، ولم يُسلَّم تطبيقًا ناقصًا.'),
      detail,
      tr('يفتحها: مفتاح مزوّد آخر من شاشة «المفاتيح»، أو الانتظار إلى الغد حين تتجدّد الحصة المجانية.'),
    ].where((x) => x.trim().isNotEmpty).join(' ');
  }
  return [tr('تعذّر إصلاح المكان الفارغ: $e'), detail].join(' ');
}

/// إصلاح حتمي لواجهات مهجورة يكرّرها الموديل من تدريبه، عند التجميع
/// قبل البناء — لا ننتظر رفض المحلّل ولا نحرق محاولات إصلاح:
/// - styleFrom(primary:) ← backgroundColor: وonPrimary: ← foregroundColor:
///   (أُزيلا من Flutter الحديث). النمط محصور داخل أقواس styleFrom وحدها،
///   فلا يمسّ primaryColor ولا AppTheme.primary ولا أي primary آخر.
/// - withOpacity(x) ← withValues(alpha: x) حين يكون الوسيط بلا أقواس.
/// إن وُجد الهدف أصلًا في نفس styleFrom حُذف الوسيط المهجور بدل تكراره.
String fixDeprecatedApis(String code) {
  var out = code.replaceAllMapped(
    RegExp(r'\.withOpacity\(\s*([^()]+?)\s*\)'),
    (m) => '.withValues(alpha: ${m.group(1)})',
  );
  final styleFrom = RegExp(r'\.styleFrom\s*\(');
  var result = StringBuffer();
  var cursor = 0;
  for (final m in styleFrom.allMatches(out)) {
    if (m.start < cursor) continue;
    final open = m.end - 1; // موضع '('
    final close = _matchingParen(out, open);
    if (close < 0) break;
    result.write(out.substring(cursor, open + 1));
    result.write(_fixStyleFromArgs(out.substring(open + 1, close)));
    result.write(')');
    cursor = close + 1;
  }
  result.write(out.substring(cursor));
  return result.toString();
}

/// موضع القوس المقابل لـ[open] مع احترام النصوص والتعليقات، أو -1.
int _matchingParen(String s, int open) {
  var depth = 0;
  var i = open;
  while (i < s.length) {
    final c = s[i];
    if (c == '/' && i + 1 < s.length && s[i + 1] == '/') {
      final j = s.indexOf('\n', i);
      i = j < 0 ? s.length : j;
      continue;
    }
    if (c == '/' && i + 1 < s.length && s[i + 1] == '*') {
      final j = s.indexOf('*/', i + 2);
      i = j < 0 ? s.length : j + 2;
      continue;
    }
    if (c == "'" || c == '"') {
      i = _skipString(s, i);
      continue;
    }
    if (c == '(' || c == '[' || c == '{') depth++;
    if (c == ')' || c == ']' || c == '}') {
      depth--;
      if (depth == 0) return i;
    }
    i++;
  }
  return -1;
}

/// يتجاوز نصًّا محرفيًّا يبدأ عند [start] ويرجع ما بعد علامة إغلاقه.
int _skipString(String s, int start) {
  final q = s[start];
  final triple = s.startsWith(q * 3, start);
  var i = start + (triple ? 3 : 1);
  while (i < s.length) {
    if (!triple && s[i] == r'\') {
      i += 2;
      continue;
    }
    if (triple ? s.startsWith(q * 3, i) : s[i] == q) {
      return i + (triple ? 3 : 1);
    }
    i++;
  }
  return s.length;
}

/// وسائط styleFrom: يبدّل أسماء المهجور منها على المستوى الأعلى فقط.
String _fixStyleFromArgs(String args) {
  final parts = <String>[];
  var depth = 0;
  var start = 0;
  var i = 0;
  while (i < args.length) {
    final c = args[i];
    if (c == "'" || c == '"') {
      i = _skipString(args, i);
      continue;
    }
    if (c == '(' || c == '[' || c == '{') depth++;
    if (c == ')' || c == ']' || c == '}') depth--;
    if (c == ',' && depth == 0) {
      parts.add(args.substring(start, i));
      start = i + 1;
    }
    i++;
  }
  parts.add(args.substring(start));
  bool has(String label) =>
      parts.any((p) => RegExp('^\\s*$label\\s*:').hasMatch(p));
  final hasBackground = has('backgroundColor');
  final hasForeground = has('foregroundColor');
  final kept = <String>[];
  for (final part in parts) {
    final primary = RegExp(r'^(\s*)primary(\s*:)').firstMatch(part);
    final onPrimary = RegExp(r'^(\s*)onPrimary(\s*:)').firstMatch(part);
    if (primary != null) {
      if (!hasBackground) {
        kept.add(part.replaceFirstMapped(RegExp(r'^(\s*)primary(\s*:)'),
            (m) => '${m.group(1)}backgroundColor${m.group(2)}'));
      }
      continue;
    }
    if (onPrimary != null) {
      if (!hasForeground) {
        kept.add(part.replaceFirstMapped(RegExp(r'^(\s*)onPrimary(\s*:)'),
            (m) => '${m.group(1)}foregroundColor${m.group(2)}'));
      }
      continue;
    }
    kept.add(part);
  }
  return kept.join(',');
}

