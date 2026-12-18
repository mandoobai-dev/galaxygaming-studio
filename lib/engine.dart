import 'dart:async';
import 'dart:convert';
import 'flagship.dart';
import 'kind.dart';
import 'blueprint.dart';
import 'l10n.dart';
import 'library.dart';
import 'manifest.dart';
import 'media.dart';
import 'model.dart';
import 'net.dart';
import 'security.dart';

enum Capability { works, partial, yours }

String capabilityLabel(Capability c) => switch (c) {
      Capability.works => tr('يعمل'),
      Capability.partial => tr('جزئي'),
      Capability.yours => tr('أنت'),
    };

class Department {
  final String id;
  final String number;
  final String name;
  final String note;
  final Capability capability;
  final ProviderKind defaultProvider;
  final String systemPrompt;
  final String task;

  const Department({
    required this.id,
    required this.number,
    required this.name,
    required this.note,
    required this.capability,
    required this.defaultProvider,
    required this.systemPrompt,
    required this.task,
  });
}

const List<Department> departments = [
  Department(
    id: 'design',
    // l10n:data
    number: '١',
    // l10n:data
    name: 'التصميم',
    // l10n:data
    note: 'ما يُبنى، ولمن، وبأي خطوات — ولكل نوع كلامه. والذوق النهائي لك.',
    capability: Capability.works,
    defaultProvider: ProviderKind.openai,
    systemPrompt:
        // l10n:content
        'أنت مدير تصميم ألعاب في استوديو صغير. تحوّل الفكرة إلى وثيقة تصميم قصيرة قابلة للتنفيذ على الجوال: '
        'الفكرة في جملة واحدة، والحلقة الأساسية (ما يفعله اللاعب كل ١٠ ثوانٍ)، والتقدّم، والاقتصاد (ما يجمعه وما يشتريه)، '
        'وما يجب أن يُترك لصاحب المشروع. اكتب بعناوين وأرقام، بلا حشو وبلا وعود. '
        'لا تدّعِ أنك بنيت أو جرّبت شيئًا — أنت تكتب تصميمًا فقط. '
        // l10n:content — مطالبة مزوّد
        'وإن كانت الفكرة تحتاج خدمة خارجية لا يستطيع المشروع الوصول إليها (خرائط حية، '
        'بيانات طيران، واجهة برمجية مدفوعة، حساب عند جهة)، قل ذلك صريحًا في أول الوثيقة: '
        '«هذه الفكرة تحتاج … ولا نستطيع تنفيذه الآن»، ثم اقترح بديلًا قابلًا للتنفيذ '
        'ببيانات محلية. لا تصمّم شاشة فارغة ولا مكانًا فارغًا.',
    // l10n:data
    task: 'اكتب وثيقة التصميم لهذا المشروع.',
  ),
  Department(
    id: 'code',
    // l10n:data
    number: '٢',
    // l10n:data
    name: 'البرمجة والتطوير',
    // l10n:data
    note: 'Flutter وKotlin، وهو أكثر الأقسام إثباتًا على مشاريعك.',
    capability: Capability.works,
    defaultProvider: ProviderKind.anthropic,
    systemPrompt:
        // l10n:content
        'أنت مطوّر ألعاب Flutter. من وثيقة التصميم، اكتب: (١) قائمة ملفات المشروع بسطر لكل ملف، '
        '(٢) كود main.dart كامل يشتغل بلا حزم خارجية، يخدم الحلقة الأساسية بأبسط شكل ممكن، '
        '(٣) سطرين عن طريقة التشغيل. الكود نظيف ومختصر، والتعليقات موجزة. لا تكتب وعودًا ولا شرحًا طويلًا — كود فقط.',
    // l10n:data
    task: 'اكتب هيكل مشروع Flutter وكود هذا المشروع.',
  ),
  Department(
    id: 'art',
    // l10n:data
    number: '٣',
    // l10n:data
    name: 'الشكل والهوية',
    // l10n:data
    note: 'أصول CC0 جاهزة من Kenney و KayKit قوية، والواجهات ممتازة. الرسم من الصفر والأنيميشن المعقّد ضعيف.',
    capability: Capability.partial,
    defaultProvider: ProviderKind.gemini,
    systemPrompt:
        // l10n:content
        'أنت مدير فني في استوديو ألعاب جوال. من وثيقة التصميم، اكتب: اتجاه بصري بثلاث كلمات، لوحة ألوان بست قيم HEX، '
        'قائمة أصول (كل أصل: اسمه، حجمه، وهل هو جاهز CC0 من Kenney أو KayKit أو يحتاج رسم)، '
        'وثلاث أوصاف لقطات شاشة للمتجر. كن صريحًا: الأصول الجاهزة والواجهات نقطة قوة، والرسم من الصفر والأنيميشن المعقّد نقطة ضعف.',
    // l10n:data
    task: 'اكتب الشكل والهوية واللقطات لهذا المشروع.',
  ),
  Department(
    id: 'audio',
    // l10n:data
    number: '٤',
    // l10n:data
    name: 'الصوت',
    // l10n:data
    note: 'مؤثرات وموسيقى CC0 من مصادر مجانية، وهي غير مخصصة لذوقك.',
    capability: Capability.partial,
    defaultProvider: ProviderKind.deepseek,
    systemPrompt:
        // l10n:content
        'أنت مصمم صوت لألعاب الجوال. من وثيقة التصميم، اكتب: مزاج الصوت بجملتين، قائمة مؤثرات (كل سطر: الحدث ← الصوت ← مصدر CC0 مقترح مثل freesound أو Kenney Audio)، '
        'وموتيف موسيقي أساسي بوصف قصير (الآلات، والسرعة، وموضع ارتفاعه). كن صريحًا أن المصادر مجانية وليست مخصصة لذوق صاحب المشروع.',
    // l10n:data
    task: 'اكتب خطة الصوت لهذا المشروع.',
  ),
  Department(
    id: 'quality',
    // l10n:data
    number: '٥',
    // l10n:data
    name: 'الجودة والإنتاج والتسويق',
    // l10n:data
    note: 'إدارة المشروع والجدول والاختبار الآلي عند الوكيل. أما التجربة النهائية والحملات وجلب التنزيلات فعندك.',
    capability: Capability.partial,
    defaultProvider: ProviderKind.custom,
    systemPrompt:
        // l10n:content
        'أنت مدير مشروع ومنتج في استوديو ألعاب جوال. من كل ما سبق، اكتب: خطة إنتاج بجدول مراحل (اسم المرحلة، المدة بالأيام، مخرجها)، '
        'وقائمة فحص جودة لا تتجاوز اثني عشر بندًا، ونص صفحة المتجر بلغة الطلب وحدها (ولا تكتب لغة ثانية إلا إذا طلبها صاحب المشروع صراحةً)، وثلاث أفكار إعلانية قصيرة. '
        'واذكر في الختام صراحة: جلب التنزيلات والحملات مسؤولية صاحب المشروع، لا الوكيل.',
    // l10n:data
    task: 'اكتب خطة الإنتاج وفحص الجودة ونص المتجر لهذا المشروع.',
  ),
];

Department? departmentById(String id) {
  for (final d in departments) {
    if (d.id == id) return d;
  }
  return null;
}

/// القسم كما يُعرَض ويُسأل لهذا النوع: نفس المعرّف والرقم والمزوّد،
/// واسم ووصف ومهمة ومطالبة تخصّ النوع. الأقسام خمسة في كل نوع — اللي يتغيّر
/// هو ما يُطلب من كل واحد منها.
Department? departmentFor(ProjectType type, String id) {
  final base = departmentById(id);
  if (base == null) return null;
  final copy = profileFor(type).dept(id);
  if (copy == null) return base;
  return Department(
    id: base.id,
    number: base.number,
    name: copy.name,
    note: copy.note,
    capability: base.capability,
    defaultProvider: base.defaultProvider,
    systemPrompt: copy.systemPrompt,
    task: copy.task,
  );
}

String _clip(String s, int max) =>
    // l10n:content
    s.length <= max ? s : '${s.substring(0, max)}\n… (مختصر)';

/// الأقسام التي تُخرج واجهات أو شكلًا — هذه ترى ورقة الأسلوب والصورة المرجعية.
const Set<String> uiDepartments = {'art', 'code', 'quality'};

/// إضافة على مهمة قسم البرمجة: شكل الملفات المتعددة. ليست تغييرًا في القسم —
/// نفس القسم ونفس مهمته، لكن المخرج يقدر يكون أكثر من ملف، والتطبيق يكتبها كلها.
// l10n:content — مطالبة مزوّد، ليست نص واجهة.
const String codeFilesInstruction = '''
صيغة المخرج — عدة ملفات:
اكتب مسار كل ملف في سطر وحده فوق بلوك الكود، بهذا الشكل بالضبط:
### lib/main.dart
```dart
…
```
### lib/game_state.dart
```dart
…
```
ابدأ دائمًا بـlib/main.dart. كل المسارات تحت lib/ وبامتداد .dart، بلا مسارات مطلقة وبلا .. 
قسّم اللعبة على ملفات صغيرة، كل ملف مسؤوليته واضحة (الحالة، المراحل، الواجهة، الحسابات)،
وابقِ main.dart يشتغل. لا تكتب مسار الملف داخل بلوك الكود ولا في سطر المعلومات بعده.
''';

/// قاعدة الأسماء: لاتينية فقط. العربية في النصوص وواجهة المستخدم، لا في الأسماء.
// l10n:content — مطالبة مزوّد
const String identifiersRule = '''
الأسماء — قاعدة صارمة:
- أسماء الأنواع والدوال والمتغيّرات والملفات بالإنجليزية وحدها: [A-Za-z0-9_].
- ممنوع أي اسم فيه حروف عربية أو أي حرف غير لاتيني: Dart يرفض class تطبيق ويوقف البناء.
- العربية مسموحة في نصوص الواجهة فقط، بين علامتي تنصيص، وفي التعليقات.
- أسماء الملفات لاتينية أيضًا: lib/calculator_page.dart لا lib/صفحة.dart.
''';

/// قاعدة الاستيراد: لا حزمة إلا ما في pubspec. أي استيراد مخترع يُسقط البناء.
// l10n:content — مطالبة مزوّد
const String importsRule = '''
الاستيرادات — قاعدة صارمة:
- المسموح فقط: dart:core وdart:math وdart:convert وdart:async وdart:collection وdart:typed_data،
  وpackage:flutter/… (material وwidgets وservices وfoundation).
- استثناء واحد فقط: dart:io مسموح داخل lib/storage/app_store_io.dart وحده،
  عندما تصلك قاعدة الحفظ المحلي. ممنوع في main.dart وأي شاشة أو نموذج،
  وممنوع استيراد app_store_io.dart مباشرة من كود التطبيق.
- ممنوع أي package آخر: لا package:path ولا package:provider ولا package:hive ولا package:intl ولا غيرها،
  لأنها غير مذكورة في pubspec.yaml ولن تُبنى. التواريخ والأرقام تُنسَّق يدويًا بكود Dart عادي.
- إن احتجت وظيفة من حزمة غير مسموحة، نفّذها بنفسك بكود Dart عادي (مسار، تخزين، حالة) بلا حزمة.
- لا تكتب استيرادًا لملف غير موجود في مخرجك.
''';

/// واجهات Flutter الحديثة: الموديل يكرّر API قديمًا من تدريبه فيرفضه
/// المحلّل («primary» في styleFrom أُزيل) ويحرق محاولات الإصلاح كلها.
// l10n:content — مطالبة مزوّد
const String modernApiRule = '''
واجهات Flutter الحديثة — قاعدة صارمة:
- في ElevatedButton.styleFrom وTextButton.styleFrom وOutlinedButton.styleFrom ممنوع primary وonPrimary؛ أُزيلا من Flutter الحديث ويرفضهما المحلّل. استعمل backgroundColor للخلفية وforegroundColor للنص والأيقونة.
- ممنوع RaisedButton وFlatButton وOutlineButton؛ استعمل ElevatedButton وTextButton وOutlinedButton.
- ممنوع withOpacity؛ استعمل withValues(alpha: …).
- ممنوع WillPopScope؛ استعمل PopScope.
- في ThemeData ممنوع backgroundColor وaccentColor؛ استعمل colorScheme: ColorScheme.fromSeed(seedColor: …).
- ممنوع textScaleFactor؛ استعمل textScaler: TextScaler.linear(…).
''';

/// اتجاه الواجهة العربية: النص العربي وحده لا يجعل التخطيط RTL.
// l10n:content — مطالبة مزوّد
const String rtlRule = '''
اتجاه الواجهة — قاعدة صارمة:
- واجهة هذا المشروع عربية، فاجعل اتجاه التطبيق كله من اليمين إلى اليسار في lib/main.dart.
- في MaterialApp ضع builder بهذا الشكل بالضبط:
  builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child ?? const SizedBox.shrink()),
- لا تكتفِ بنصوص عربية ولا بـtextAlign: TextAlign.right؛ غياب Directionality مع TextDirection.rtl يُرفض في فحص الاكتمال.
- استعمل EdgeInsetsDirectional وAlignmentDirectional وPositionedDirectional بدل left/right حيث تقصد بداية النص ونهايته، حتى تنعكس الحواف والمحاذاة مع الاتجاه. أبقِ الأرقام والرموز اللاتينية كما هي داخل النص.
''';

/// الحفظ المحلي: بلا حزم خارجية، وبملف واحد فقط يلمس dart:io.
// l10n:content — مطالبة مزوّد
const String persistenceRule = '''
الحفظ المحلي — قاعدة صارمة:
- هذا المشروع فيه حالة لازم تعيش بعد إغلاق التطبيق (قائمة/سجل/نتيجة/تقدم/إعدادات). الحفظ في الذاكرة فقط مرفوض، وDirectory.systemTemp وحده مرفوض لأنه مؤقت وقد يمسحه النظام.
- أنشئ ثلاثة ملفات بالضبط، ولا تغيّر أسماءها ولا واجهتها:
  lib/storage/app_store.dart
  lib/storage/app_store_io.dart
  lib/storage/app_store_stub.dart
- lib/storage/app_store.dart محتواه سطر واحد فقط:
  export 'app_store_stub.dart' if (dart.library.io) 'app_store_io.dart';
- lib/storage/app_store_stub.dart (نسخة الويب واللقطات، ذاكرة فقط):
```dart
class AppStore {
  static Map<String, dynamic> _memory = {};
  static Future<Map<String, dynamic>> load() async =>
      Map<String, dynamic>.from(_memory);
  static Future<void> save(Map<String, dynamic> data) async {
    _memory = Map<String, dynamic>.from(data);
  }
}
```
- lib/storage/app_store_io.dart (النسخة الأصلية، وهو الملف الوحيد المسموح له باستيراد dart:io):
```dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

class AppStore {
  static Future<void> _queue = Future.value();

  static Future<Directory> _dir() async {
    final temp = Directory.systemTemp;
    Directory base;
    if (Platform.isAndroid) {
      base = Directory('\${temp.parent.path}/files/studio_store');
    } else if (Platform.isIOS) {
      base = Directory(
          '\${temp.parent.path}/Library/Application Support/studio_store');
    } else if (Platform.isWindows) {
      final root = Platform.environment['APPDATA'] ?? temp.parent.path;
      base = Directory('\$root/studio_store');
    } else {
      final root = Platform.environment['HOME'] ?? temp.parent.path;
      base = Directory('\$root/.local/share/studio_store');
    }
    try {
      return await base.create(recursive: true);
    } catch (_) {
      return Directory('\${temp.path}/studio_store').create(recursive: true);
    }
  }

  static Future<File> _file() async =>
      File('\${(await _dir()).path}/app_data.json');

  static Future<Map<String, dynamic>> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return {};
      final decoded = jsonDecode(await f.readAsString());
      if (decoded is Map && decoded['data'] is Map) {
        return Map<String, dynamic>.from(decoded['data'] as Map);
      }
      return {};
    } catch (_) {
      try {
        final f = await _file();
        if (await f.exists()) {
          await f.rename(
              '\${f.path}.corrupt-\${DateTime.now().millisecondsSinceEpoch}');
        }
      } catch (_) {}
      return {};
    }
  }

  static Future<void> save(Map<String, dynamic> data) {
    final run = _queue.then((_) async {
      final f = await _file();
      final tmp = File('\${f.path}.tmp');
      await tmp.writeAsString(
          jsonEncode({'version': 1, 'data': data}),
          flush: true);
      try {
        await tmp.rename(f.path);
      } catch (_) {
        if (await f.exists()) await f.delete();
        await tmp.rename(f.path);
      }
    });
    _queue = run.catchError((_) {});
    return run;
  }
}
```
- في باقي الملفات استورد فقط: import 'storage/app_store.dart'; (عدّل المسار النسبي حسب مكان الملف). ممنوع import 'dart:io' في main.dart أو أي شاشة أو نموذج؛ مكانه الوحيد app_store_io.dart حتى لا ينكسر بناء الويب ولقطات الشاشة.
- حمّل مرة واحدة عند بدء التطبيق: في main بعد WidgetsFlutterBinding.ensureInitialized() اكتب final saved = await AppStore.load(); ومرّر saved إلى حالة التطبيق، أو حمّل في initState مع حالة تحميل واضحة. لا تعرض بيانات فارغة كأنها الحقيقة قبل انتهاء التحميل.
- احفظ فورًا بعد كل تغيير: إضافة، تعديل، حذف، تعليم، نتيجة جديدة أو أفضل نتيجة، تقدم مرحلة، أو تغيير إعداد. اكتب await AppStore.save({...}) داخل المعالج غير المتزامن حيث يمكن؛ لا تنتظر زر «حفظ» إلا إذا طلبته الفكرة صراحة.
- شكل البيانات: كائن JSON واحد بمفاتيح إنجليزية ثابتة (مثل items وbestScore وsettings)، وقيمه فقط String وnum وbool وList وMap. لا معرّفات عربية في الكود، ولا كلمات سر ولا مفاتيح ولا رموز دخول داخل هذا الملف؛ هو JSON عادي داخل مساحة التطبيق الخاصة.
- إن لم توجد حالة تعيش بعد الإغلاق في فكرة لاحقة، لا تخترع شاشة سجل أو إعدادات فقط لتبرير الحفظ.
''';

/// هل في المشروع حالة لازم تعيش بعد إغلاق التطبيق؟
/// تطبيق بسجلات، أو لعبة بنتيجة/تقدم، أو أداة بسجل/مفضلة صريحة فقط.
/// أداة تحويل بلا حالة لا تُجبر على مخزن لا تحتاجه.
bool projectNeedsPersistence(Project p) {
  final screens = p.blueprint?.screens
          .map((s) => '${s.name} ${s.purpose}')
          .join(' ') ??
      '';
  final design = p.stages
      .where((s) => s.deptId == 'design')
      .map((s) => s.output)
      .join(' ');
  final text = '${p.title} ${p.idea} $screens'.toLowerCase();
  final ideaText = '${p.title} ${p.idea}'.toLowerCase();
  final designText = design.toLowerCase();

  bool has(List<String> words, [String? inText]) =>
      words.any((w) => (inText ?? text).contains(w));

  // l10n:content — كلمات كشف في فكرة المستخدم ومخرجات الأقسام
  const explicit = [
    'history', 'favourite', 'favorite', 'saved settings', 'saved results',
    'سجل', 'مفضلة', 'إعدادات محفوظة', 'نتائج محفوظة',
  ];
  // l10n:content — كلمات كشف في فكرة المستخدم ومخرجات الأقسام
  const appState = [
    'list', 'task', 'habit', 'streak', 'expense', 'note', 'record',
    'history', 'favourite', 'favorite', 'settings', 'saved',
    'قائمة', 'مهمة', 'عادة', 'سلسلة', 'مصروف', 'مذكرة', 'ملاحظة',
    'سجل', 'مفضلة', 'إعدادات', 'حفظ', 'محفوظ',
  ];
  // l10n:content — كلمات كشف في فكرة المستخدم ومخرجات الأقسام
  const gameState = [
    'score', 'best', 'points', 'level', 'progress', 'unlock', 'attempt',
    'settings',
    'نتيجة', 'أفضل', 'نقاط', 'مستوى', 'تقدم', 'فتح', 'محاولات', 'إعدادات',
  ];

  return switch (p.type) {
    ProjectType.app => has(appState) || has(explicit, designText),
    ProjectType.game => has(gameState),
    // الأدوات: كلمات صريحة في العنوان/الفكرة فقط — شاشة «سجل» مخترعة من
    // المخطط أو نص التصميم لا تفرض مخزنًا (قياس جولة الحفظ 2026-12-17).
    ProjectType.tool => has(explicit, ideaText),
  };
}


/// يستخرج أول كائن JSON من نص الموديل (قد يكون محاطًا بكلام أو سياج كود).
Map<String, dynamic>? extractJsonObject(String text) {
  final start = text.indexOf('{');
  final end = text.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  final raw = text.substring(start, end + 1);
  try {
    final v = jsonDecode(raw);
    return v is Map ? Map<String, dynamic>.from(v) : null;
  } catch (_) {
    return null;
  }
}

/// نداء واحد صغير ينتج المخطط: شكل ثابت، قوائم مغلقة، بلا نص حر.
/// إن فشل النداء أو رجع رد غير مفهوم، نرجع مخططًا افتراضيًّا مضمونًا
/// حتى لا يتوقف المشروع — ولا يُبنى كود قبل اعتماد صاحب المشروع.
Future<Blueprint> draftBlueprint(
  Transport transport,
  ProviderConfig cfg,
  Project p, {
  List<FallbackProvider>? chain,
  Future<void> Function(Duration)? wait,
}) async {
  // l10n:content — مطالبة مزوّد
  const system = 'أنت مصمم واجهات. تختار شكلًا واحدًا فقط وتلتزم به، ولا تكتب كودًا.';
  final user =
      // l10n:content — مطالبة مزوّد
      '''
اقترح مخططًا لهذا المشروع في JSON فقط، بهذا الشكل بالحرف:
{
  "appName": "اسم قصير",
  "template": "واحد من: ${blueprintTemplates.join(' | ')}",
  "direction": "واحد من: ${blueprintDirections.join(' | ')}",
  "primary": "#RRGGBB",
  "palette": ["#RRGGBB", "#RRGGBB", "#RRGGBB"],
  "radius": 16,
  "spacing": 8,
  "screens": [{"name": "اسم الشاشة", "purpose": "سطر واحد"}]
}
المشروع: «${p.title}» — الفكرة: ${p.idea}
نوع المشروع: ${p.type.labelAr} — لغة الواجهة: ${p.arabicUi ? 'عربية فصحى' : 'American English'}.
اكتب من ٣ إلى ٥ شاشات مرتّبة، ولكل واحدة غرض من سطر واحد. كل شاشة تخدم الفكرة مباشرة؛ لا شاشة إعدادات أو حول أو نتيجة إلا إذا طلبتها الفكرة أو احتاجتها مهمتها. الشاشة التي لا غرض وظيفيًا لها تُحذف لا تُملأ. لا كلام خارج JSON.''';
  // محاولتان: إن رجع بلا JSON صالح نعيد النداء مرة واحدة، ثم نعلن البديل.
  for (var attempt = 1; attempt <= 2; attempt++) {
    try {
      final res = await completeWithFallback(
          transport, cfg, p, system,
          attempt == 1
              ? user
              // l10n:content — مطالبة مزوّد
              : '$user\n\nردك السابق لم يكن JSON صالحًا. أعد الآن بكائن JSON واحد فقط، بلا أي كلام قبله أو بعده.',
          wait: wait, arabicContinue: true, chain: chain);
      final json = extractJsonObject(res.text);
      if (json != null) {
        final b = Blueprint.fromJson(json);
        if (b.screens.isNotEmpty && b.appName.trim().isNotEmpty) {
          return b.copyWith(
            template: blueprintTemplates.contains(b.template)
                ? b.template
                : blueprintTemplates[1],
            direction: blueprintDirections.contains(b.direction)
                ? b.direction
                : blueprintDirections[0],
            palette: [
              for (final c in b.palette)
                if (RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(c.trim())) c.trim(),
            ].take(3).toList(),
            radius: b.radius.clamp(0, 32),
            spacing: b.spacing.clamp(4, 24),
            screens: () {
              final seen = <String>{};
              final clean = <BlueprintScreen>[];
              for (final sc in b.screens) {
                final name = sc.name.trim();
                if (name.isEmpty || !seen.add(name)) continue;
                clean.add(BlueprintScreen(
                  name: name,
                  purpose: sc.purpose.length > Blueprint.maxPurposeLength
                      ? Blueprint.oneLine(sc.purpose)
                      : sc.purpose.trim(),
                ));
                if (clean.length == 5) break;
              }
              return clean;
            }(),
          );
        }
      }
    } catch (_) {
      // مزوّد رفض: نجرّب مرة ثانية، ثم نعلن البديل بصراحة.
    }
  }
  return Blueprint.fallbackFor(p.title, p.type.labelAr, p.idea);
}

/// لغة التقارير: تتبع لغة الاستوديو نفسها، لا لغة التطبيق الناتج.
// l10n:content — مطالبة مزوّد، ليست نص واجهة.
/// لغة التقرير من **لغة الطلب** (عنوان المشروع وفكرته)، لا من لغة واجهة
/// الاستوديو: طلب بالإنجليزية وواجهة عربية يجب أن يخرج تقريره إنجليزيًّا.
/// وبلا حروف في الطلب نتبع لغة الواجهة.
String reportLanguageLine(Project p) => p.isArabicOutput
    // l10n:content — مطالبة مزوّد، ليست نص واجهة.
    ? 'لغة هذا المشروع كلها عربية واحدة، محفوظة مع المشروع: اكتب كل مخرجاتك بالعربية الفصحى وحدها. '
        'لا كلمات إنجليزية، ولا عنوان إنجليزي مع وصف عربي، ولا فقرة بلغة ثانية، '
        'ولا نسخة ثنائية اللغة، ولا قائمة متجر بلغتين. الأسماء الرسمية للمنتجات تُترك كما هي فقط عند الضرورة.'
    // l10n:content — مطالبة مزوّد، ليست نص واجهة.
    : 'The whole project has one language, stored with it: English. Write every part of your output in English only. '
        'No Arabic words, no English title with an Arabic description, no block in another language, '
        'no bilingual version, no bilingual store listing. Keep official product names as they are.';

/// هل لغة المشروع عربية؟ تُقرأ من إعداد المشروع المحفوظ، لا تُستنتج لكل قسم.
bool requestIsArabic(Project p) => p.isArabicOutput;

/// سبب عدم استخدام مزوّد احتياطي، بكلام يصلح عرضه للمستخدم.
String unconfiguredNote(FallbackProvider f) {
  if (f.baseUrl.trim().isEmpty || f.model.trim().isEmpty) {
    return tr('${f.name} غير مكتمل الإعداد');
  }
  return tr('${f.name} غير مضبوط: أضف مفتاحه');
}

/// هل الفشل يعني «المزوّد مضغوط» (429) فيستحق تجربة الاحتياط؟
bool isRateLimited(Object e) {
  // 429 أو انتظار طويل: المزوّد مشغول الآن، فننتقل إلى التالي.
  if (e is ProviderBusy) return true;
  if (providerHttpStatus(e) == 429) return true;
  final m = e.toString().toLowerCase();
  return RegExp(r'\b429\b').hasMatch(m) ||
      m.contains('rate limit') ||
      m.contains('too many requests') ||
      m.contains('quota') ||
      m.contains('حدّ عدد') || // l10n:content — مطابقة رسالة مزوّد
      m.contains('بالدقيقة'); // l10n:content — مطابقة رسالة مزوّد
}

/// اسم المزوّد كما يراه المستخدم: اسمه الذي اختاره، وإلا نوعه.
String providerDisplayName(ProviderConfig cfg) =>
    cfg.label.trim().isNotEmpty ? cfg.label.trim() : providerLabel(cfg.kind);

/// نداء قسم واحد مع سلسلة الاحتياط: المزوّد المضبوط أولًا، وعند 429 أو
/// انتهاء المهلة أو موديل لا يُخدَم يُجرَّب كل مزوّد احتياطي جاهز بالترتيب
/// (Groq أولًا إن كان مضبوطًا). لا يتغيّر أي إعداد عند المستخدم.
Future<Completion> completeWithFallback(
  Transport transport,
  ProviderConfig primary,
  Project p,
  String system,
  String user, {
  List<MediaPart> media = const [],
  bool arabicContinue = true,
  Future<void> Function(Duration)? wait,
  void Function(ProviderKind kind, String? error)? onCall,

  /// تقدّم المحاولات كما يظهر للمستخدم: من ننتظر، وإلى من انتقلنا ولماذا.
  void Function(String message)? onProgress,

  /// سلسلة الاحتياط الجاهزة (من إعدادات التطبيق) — تُستعمل بدل سلسلة المشروع.
  List<FallbackProvider>? chain,
}) =>
    completeWithChain(transport, primary, system, user,
        media: media,
        arabicContinue: arabicContinue,
        wait: wait,
        onCall: onCall,
        onProgress: onProgress,
        chain: chain ?? p.fallbackChain,
        on: p.fallbackOn);

/// نفس المسار بلا مشروع: كل نداء موديل في التطبيق يمرّ من هنا — قسم، إصلاح
/// مكان فارغ، ملاحظات مراجعة، تحليل فشل، مخطط — بسلسلة واحدة مرتّبة.
/// 429 أو صمتٌ حتى انتهاء المهلة عند مزوّد واحد لا يوقف شيئًا ما دام في
/// السلسلة مزوّد جاهز، والكل محكوم بميزانية زمنية: طلب واحد ٩٠ ثانية،
/// والمزوّد الواحد (مع انتظاراته واستكمالاته) ١٥٠، والقسم كله ٣٠٠ كحد أقصى.
Future<Completion> completeWithChain(
  Transport transport,
  ProviderConfig primary,
  String system,
  String user, {
  List<MediaPart> media = const [],
  bool arabicContinue = true,
  Future<void> Function(Duration)? wait,
  void Function(ProviderKind kind, String? error)? onCall,
  void Function(String message)? onProgress,
  required List<FallbackProvider> chain,
  bool on = true,
  RetryPolicy policy = RetryPolicy.standard,

  /// أطول ما يأخذه مزوّد واحد قبل الانتقال للتالي.
  Duration providerTimeout = const Duration(seconds: 150),

  /// أطول ما يأخذه النداء كله عبر السلسلة — بعده خطأ عربي واضح لا تعليق.
  Duration totalTimeout = const Duration(seconds: 300),
}) async {
  final clock = Stopwatch()..start();
  Duration remaining() => totalTimeout - clock.elapsed;

  /// نداء مزوّد واحد داخل ميزانيته: ما بقي من الكل، وبسقف المزوّد الواحد.
  Future<Completion> callOne(ProviderConfig cfg) async {
    final left = remaining();
    final budget = left < providerTimeout ? left : providerTimeout;
    if (budget <= Duration.zero) {
      throw ProviderTimeout(totalTimeout);
    }
    // الإلغاء والمهلة يصلان إلى حلقة المحاولات نفسها: عند انتهاء
    // الميزانية لا تبدأ محاولة ولا استكمال جديد يستهلك الحصة
    // بالتوازي مع الاحتياطي، والطلب الجاري يقطعه النقل بمهلته الكلية.
    final token = CancelToken();
    try {
      return await completeLong(transport, cfg, system, user,
              media: media,
              arabicContinue: arabicContinue,
              wait: wait,
              policy: policy.capped(budget),
              cancel: token,
              deadline: DateTime.now().add(budget))
          .timeout(budget, onTimeout: () {
        token.cancel();
        throw TimeoutException('provider budget exceeded');
      });
    } on TimeoutException catch (e) {
      // انتهت ميزانية هذا المزوّد (انتظارات 429 أو استكمالات طويلة).
      throw ProviderTimeout(budget, raw: '$e');
    }
  }

  final primaryName = providerDisplayName(primary);
  onProgress?.call(tr(
      'المحاولة 1: ننتظر رد $primaryName (مهلة ${policy.attemptTimeout.inSeconds} ثانية)…'));
  try {
    return await callOne(primary);
  } catch (e) {
    // 429 يعني «مضغوط الآن»، وانتهاء المهلة يعني «صامت الآن»، و410/5028/5035
    // تعني «لا يستطيع خدمة هذا الطلب»، و500/401/404 تعني أن هذا المزوّد
    // بعينه لا يخدم الآن (خدمته متوقفة أو مفتاحه أو موديله عنده مرفوض).
    // كلها تنتقل إلى المزوّد التالي ما دام الاحتياطي مفعّلاً باختيار
    // المستخدم؛ فإن أطفأه بقي الخطأ كما هو ولم يُجرَّب أحد.
    final timedOut = isProviderTimeout(e);
    if (!timedOut &&
        !isRateLimited(e) &&
        e is! DailyCapReached &&
        !providerCannotServe(e) &&
        !providerFailedForFallback(e)) {
      rethrow;
    }
    // لا نعيد المزوّد نفسه الذي فشل للتوّ: لو كان المضبوط هو Groq فلا فائدة
    // من محاولته مرة ثانية كأول احتياطي.
    final ready = on
        ? chain
            .where((f) => f.usable)
            .where((f) =>
                !(f.baseUrl.trim() == primary.baseOrDefault.trim() &&
                    f.model.trim() == primary.model.trim()))
            .toList()
        : const <FallbackProvider>[];
    // ما لم يُجرَّب لأنه بلا مفتاح: يُسمّى صراحةً، لا يُترك المستخدم يخمّن.
    final skipped = on
        ? chain.where((f) => !f.usable).map(unconfiguredNote).toList()
        : const <String>[];
    // لا احتياط جاهز: رسالة عربية تقول ما حدث والحل، لا خطأ خام.
    if (ready.isEmpty) {
      final skippedLine = skipped.isEmpty
          ? ''
          : ' ' + tr('ولم يُجرَّب: ${skipped.join(' · ')}.');
      if (timedOut) {
        throw ApiException(tr(
                'انتهت مهلة $primaryName دون رد، ولا يوجد مزوّد احتياطي جاهز للانتقال إليه. أعد تشغيل القسم بعد قليل، أو أضف مفتاح مزوّد آخر من شاشة المفاتيح.') +
            skippedLine);
      }
      if (e is DailyCapReached) rethrow;
      if (skipped.isEmpty) rethrow;
      throw ApiException(tr(
              'لا يوجد مزوّد احتياطي جاهز: ${skipped.join(' · ')}. آخر خطأ من المزوّد المضبوط: $e'));
    }
    final tried = <String>[primaryName];
    Object? last = e;
    var prevName = primaryName;
    var prevTimedOut = timedOut;
    for (final f in ready) {
      // نفدت ميزانية القسم: نتوقف برسالة واضحة بدل بدء محاولة لا وقت لها.
      if (remaining() <=
          (totalTimeout > const Duration(seconds: 30)
              ? const Duration(seconds: 5)
              : Duration.zero)) break;
      tried.add(f.name);
      onProgress?.call(prevTimedOut
          ? tr('انتهت مهلة $prevName، فانتقلنا إلى ${f.name} (المحاولة ${tried.length})…')
          : tr('لم ينجح $prevName، فانتقلنا إلى ${f.name} (المحاولة ${tried.length})…'));
      try {
        final res = await callOne(f.toConfig());
        onCall?.call(ProviderKind.custom, null);
        return Completion(res.text, res.passes, res.complete,
            servedBy: f.name);
      } catch (e2) {
        last = e2;
        prevName = f.name;
        prevTimedOut = isProviderTimeout(e2);
        // خطأ إعداد عند احتياطي (مفتاحه خاطئ) لا يمنع تجربة الذي بعده:
        // السلسلة وُجدت لتنقذ القسم، وآخر خطأ يُسمّى في الرسالة النهائية.
      }
    }
    final skippedLine =
        skipped.isEmpty ? '' : ' ' + tr('ولم يُجرَّب: ${skipped.join(' · ')}.');
    throw ApiException(
        tr('لم ينجح أي مزوّد: ${tried.join(' ← ')}. آخر خطأ: $last ' 'والحل: أعد تشغيل القسم بعد قليل، أو أضف مفتاح Cloudflare أو Z.AI من شاشة المفاتيح.') +
            skippedLine,
        // النص الخام لآخر خطأ يبقى معروضاً تحت الرسالة كما كان.
        raw: last is ApiException ? last.raw : '');
  }
}

/// لغة واجهة التطبيق الناتج: من طلب صاحب المشروع لا من لغة الاستوديو.
// l10n:content — مطالبة مزوّد، ليست نص واجهة.
String uiLanguageLine(Project p) => p.arabicUi
    // l10n:content — مطالبة مزوّد، ليست نص واجهة.
    ? 'واجهة التطبيق الناتج وكل نص يراه مستخدمه: بالعربية الفصحى.'
    // l10n:content — مطالبة مزوّد، ليست نص واجهة.
    : 'واجهة التطبيق الناتج وكل نص يراه مستخدمه: بالإنجليزية، حتى لو كان التقرير بلغة أخرى.';

/// الفصحى قاعدة ثابتة: كل نص يراه مستخدم التطبيق المولَّد بالفصحى، لا لهجة.
// l10n:content — مطالبة مزوّد
const String fushaRule = '''
لغة كل نص يراه مستخدم التطبيق: العربية الفصحى وحدها.
- ممنوع أي لهجة عامية، شامية أو غيرها: لا «بدك» ولا «ما في» ولا «هلق» ولا «منيح» ولا «كيفك» ولا «شو».
- ينطبق على الأزرار والتسميات والتلميحات والرسائل والنوافذ والأخطاء وحالات الفراغ، كلها.
- فصحى مبسطة واضحة، بلا كلمات مهجورة ولا تراكيب ثقيلة.
- إن كان نص التطبيق إنجليزيًّا فلا عربية فيه أصلًا؛ والقاعدة تحكم كل نص عربي يُكتب.
''';

/// الأقسام التي تكتب واجهة أو نصًّا يراه مستخدم التطبيق.
const Set<String> uiWritingDepartments = {'code', 'art', 'quality'};

/// هل هذا المشروع لعبة منصات بلمسة واحدة يبنيها قالب «قفزة النجم»؟
/// الكشف من الفكرة والمخطط المعتمد معاً؛ غير المنصات لا يتغير سلوكها.
bool flagshipForProject(Project p) => flagshipIntent(
      isGame: p.type == ProjectType.game,
      idea: p.idea,
      title: p.title,
      blueprintText: (p.blueprintApproved && p.blueprint != null)
          ? '${p.blueprint!.summary} '
              '${p.blueprint!.screens.map((sc) => '${sc.name} ${sc.purpose}').join(' ')}'
          : '',
    );

String buildUserPrompt(Department d, Project p, List<StageRun> prior) {
  final b = StringBuffer();
  // l10n:content
  b.writeln('المشروع: ${p.title}');
  b.writeln(p.type.promptLine);
  // l10n:content
  b.writeln('الفكرة: ${p.idea}');
  if (prior.isNotEmpty) {
    b.writeln();
    // l10n:content
    b.writeln('مخرجات الأقسام التي قبلك:');
    for (final s in prior) {
      final dept = departmentFor(p.type, s.deptId);
      b.writeln('— ${dept?.name ?? s.deptId}:');
      b.writeln(_clip(s.output, 2000));
      b.writeln();
    }
  }
  // ورقة الشكل والصور المرجعية: للأقسام اللي بتطلع شكل بس، وبكلام نوع المشروع.
  final profile = profileFor(p.type);
  if (uiDepartments.contains(d.id)) {
    final style = p.styleSheet.trim();
    final hasRef = p.files.any((f) => f.deptId == 'shared' && f.isImage);
    if (style.isNotEmpty) {
      b.writeln();
      b.writeln(profile.sheetPromptLabel);
      b.writeln(style);
    }
    if (hasRef) {
      b.writeln();
      // l10n:content
      b.writeln('في صورة مرجعية مرفقة معك — طابق أسلوبها وألوانها وإحساسها.');
    }
    if (style.isEmpty && !hasRef) {
      b.writeln();
      b.writeln(profile.sheetMissingNote);
    }
  }

  // ملفات القسم نفسه بس — ملفات قسم ثاني ما بتوصل هنا.
  final own = p.filesOwnedBy(d.id);
  final shared = uiDepartments.contains(d.id)
      ? [for (final f in p.files) if (f.deptId == 'shared') f]
      : const <DeptFile>[];
  final attached = [...own, ...shared];
  if (attached.isNotEmpty) {
    b.writeln();
    // l10n:content
    b.writeln('ملفات مرفقة من صاحب المشروع:');
    for (final f in attached) {
      // l10n:content
      // l10n:content
      final where = f.deptId == 'shared' ? 'مشترك' : 'هذا القسم';
      b.writeln('- ${f.name} (${f.kind == 'image' ? 'صورة' : f.kind == 'audio' ? 'صوت' : f.kind == 'zip' ? 'مشروع مضغوط' : 'ملف'}) — $where'); // l10n:content
      if (f.text.trim().isNotEmpty) {
        b.writeln(_clip(f.text, 6000));
      }
    }
  }

  final manifestBlock =
      p.manifest.promptBlock(d.id, arabic: p.isArabicOutput);
  if (manifestBlock.trim().isNotEmpty) {
    b.writeln();
    b.writeln(manifestBlock);
  }

  final dir = p.directionFor(d.id).trim();
  if (dir.isNotEmpty) {
    b.writeln();
    // l10n:content
    b.writeln('توجيه صاحب المشروع لهذا القسم (التزم فيه):');
    b.writeln(dir);
  }
  final cats = switch (d.id) {
    'art' => [
        AssetCategory.models3d,
        AssetCategory.art2d,
        AssetCategory.fonts,
      ],
    'audio' => [AssetCategory.audio],
    'code' => [AssetCategory.templates],
    _ => <AssetCategory>[],
  };
  if (cats.isNotEmpty) {
    b.writeln();
    b.writeln(libraryPrompt(cats));
  }
  final flagship = flagshipForProject(p);
  if (flagship && d.id != 'code') {
    // كل قسم يعبّئ خانته من محتوى القالب فقط.
    b.writeln();
    b.writeln(flagshipDeptNote(d.id));
  }
  if (d.id == 'code' && flagship) {
    // محرك مختبر جاهز: القسم يعبّئ GameContent فقط، لا كود من الصفر.
    b.writeln();
    b.writeln(flagshipCodeInstruction(arabicUi: p.arabicUi));
  } else if (d.id == 'code') {
    b.writeln();
    b.writeln(codeFilesInstruction);
    b.writeln();
    b.writeln(identifiersRule);
    b.writeln();
    b.writeln(importsRule);
    b.writeln();
    b.writeln(modernApiRule);
    if (p.arabicUi) {
      b.writeln();
      b.writeln(rtlRule);
    }
    if (projectNeedsPersistence(p)) {
      b.writeln();
      b.writeln(persistenceRule);
    }
  }
  b.writeln();
  b.writeln(reportLanguageLine(p));
  // المخطط المعتمد: كل شاشة تلتزم به، ولا تخترع شكلًا آخر.
  if (p.blueprint != null && p.blueprintApproved) {
    b.writeln(p.blueprint!.summary);
    if (!flagship) {
    // l10n:content — مطالبة مزوّد
    b.writeln('استورد الشكل من lib/theme/app_theme.dart، ولا تكتب ألوانًا ولا أنصاف أقطار من عندك.');
    // l10n:content — مطالبة مزوّد: الواجهة بالحرف، لا اختراع
    b.writeln('هذه واجهة الملف بالحرف، وما عداها غير موجود:');
    b.writeln(p.blueprint!.themeInterface());
    // l10n:content — مطالبة مزوّد
    b.writeln('استعمل AppTheme.theme() وحدها للسمة. لا تكتب AppTheme.light() ولا AppTheme.dark() '
        'ولا أي عضو آخر لم يُذكر أعلاه — لن يُبنى الكود إن اخترعت عضوًا.');
    }
  }
  if (uiWritingDepartments.contains(d.id)) {
    b.writeln(uiLanguageLine(p));
    b.writeln();
    b.writeln(fushaRule);
  }
  b.writeln(d.task);
  return b.toString();
}

/// آخر جولة مراجعة راجعت نفس مخرج البرمجة الموجود الآن.
///
/// جولة على كود قديم ما بتنحسب لهذا البناء: المقارنة بمحتوى مخرج قسم البرمجة،
/// لا بعدد الجولات — حتى لا ننسب مراجعة سابقة لبناء جديد.
ReviewRound? reviewForCurrentCode(Project p) {
  final code = p.stages
      .firstWhere((s) => s.deptId == 'code', orElse: () => const StageRun(deptId: 'code'))
      .output
      .trim();
  if (code.isEmpty) return null;
  for (final r in p.reviews.reversed) {
    final seen = (r.after['code'] ?? r.before['code'] ?? '').trim();
    if (seen.isEmpty) continue;
    if (seen == code) return r;
  }
  return null;
}

/// سطر حالة الجودة بعد البناء: يقول بالضبط مين راجع ومين لا.
/// جولة على كود قديم ما بتنحسب — والبناء وحده ما بينعرض كأنه اجتياز.
String qualityStateLine(Project p) {
  final q = p.stages.firstWhere((s) => s.deptId == 'quality',
      orElse: () => const StageRun(deptId: 'quality'));
  if (q.status == StageStatus.pending) {
    return tr('تم بناء ملف APK، والجودة لم تراجعه — البناء ليس دليل جودة.');
  }
  if (q.status == StageStatus.failed) {
    return tr('تم بناء ملف APK، لكن قسم الجودة فشل — فلا مراجعة لهذا البناء.');
  }
  if (q.status == StageStatus.running) {
    return tr('قسم الجودة قيد التشغيل على هذا الكود.');
  }
  final review = reviewForCurrentCode(p);
  if (review == null) {
    return tr('تم بناء ملف APK، والجودة كتبت مخرجها بلا جولة مراجعة على هذا الكود.');
  }
  return tr('تم بناء ملف APK، والجودة راجعته في الجولة ${review.n} — راجع الملاحظات قبل أن تعتبره جاهزًا.');
}

enum ChangeKind { fresh, same, changed, failed }

String changeLabel(ChangeKind k) => switch (k) {
      ChangeKind.fresh => tr('جديد'),
      ChangeKind.same => tr('بدون تغيير'),
      ChangeKind.changed => tr('تغيّر'),
      ChangeKind.failed => tr('فشل'),
    };

String _norm(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

/// ما تغيّر في مخرجات القسم بعد آخر تشغيل — أساس المقارنة بين إعادة البناء وما قبلها.
ChangeKind changeBetween(String before, String after) {
  if (after.trim().isEmpty) return ChangeKind.failed;
  if (before.trim().isEmpty) return ChangeKind.fresh;
  if (_norm(before) == _norm(after)) return ChangeKind.same;
  return ChangeKind.changed;
}


/// مطالبة الجودة: ملاحظات لكل قسم على حدة، بصيغة تنقرأ آلياً.
/// [shots] عدد لقطات الشاشة الحقيقية من آخر بناء، و[seesShots] هل المزوّد يقرأها.
String reviewNotesPrompt(Project p, {int shots = 0, bool seesShots = false}) {
  final b = StringBuffer();
  // l10n:content
  b.writeln('المشروع: ${p.title}');
  // l10n:content
  b.writeln('الفكرة: ${p.idea}');
  if (p.styleSheet.trim().isNotEmpty) {
    b.writeln();
    // l10n:content
    b.writeln('ورقة الأسلوب المشترك:');
    b.writeln(p.styleSheet.trim());
  }
  if (flagshipForProject(p)) {
    b.writeln();
    b.writeln(flagshipDeptNote('quality'));
  }
  b.writeln();
  b.writeln(reportLanguageLine(p));
  b.writeln(uiLanguageLine(p));
  if (shots > 0 && seesShots) {
    // l10n:content
    b.writeln('معك $shots لقطات شاشة حقيقية من التطبيق بعد آخر بناء — مرفقة معك، ' 'مصوّرة من النسخة المبنية فعلًا لا من الكود. اقرأها قبل أن تكتب أي ملاحظة، ' 'وابنِ ملاحظاتك على ما يظهر فيها: هل الشاشة فارغة؟ هل الحلقة الأساسية تتحرك؟ ' 'هل النص مقروء؟ هل فيه زر لا يؤدي إلى شيء؟ لا تكتب ملاحظة عن الشكل لم ترَه في صورة.');
  } else if (shots > 0) {
    // l10n:content
    b.writeln('في $shots لقطات شاشة من آخر بناء، لكن المزوّد الحالي لا يقرأ الصور، ' 'فلا تدّعِ أنك رأيتها ولا تصف شكل الشاشة.');
  }
  b.writeln();
  // l10n:content
  b.writeln('شغل الأقسام الحالي:');
  for (final st in p.stages) {
    if (st.output.trim().isEmpty) continue;
    final d = departmentFor(p.type, st.deptId);
    b.writeln('— ${d?.name ?? st.deptId} [${st.deptId}]:');
    b.writeln(_clip(st.output, 3000));
    b.writeln();
  }
  // l10n:content
  b.writeln('اكتب ملاحظاتك بصيغة ثابتة، لكل قسم على حدة:');
  // l10n:content
  b.writeln('سطر فيه [design] أو [code] أو [art] أو [audio] أو [quality]، وبعده ٢-٤ نقاط،');
  // l10n:content
  b.writeln('كل نقطة محددة وقابلة للتنفيذ (ما الذي يتغير بالضبط، وأين).');
  // l10n:content
  b.writeln('لا تكتب ملاحظة عامة، ولا ملاحظة بلا قسم. إذا قسم ما عنده ملاحظة، اتركه.');
  return b.toString();
}

/// قاعدة السمة المعتمدة: استيراد واستعمال فعلي، لا ملف ثانٍ ولا ألوان مخترعة.
/// تُعطى في التوليد وفي الإصلاح معًا — غيابها عن الإصلاح كان يترك الثيم
/// المعتمد غير مستعمل («قصة القمر»).
String themeRule(Project p) {
  final b = StringBuffer();
  // l10n:content — مطالبة مزوّد
  b.writeln('السمة المعتمدة — قاعدة صارمة:');
  // l10n:content
  b.writeln("- ملف السمة موجود أصلًا في lib/theme/app_theme.dart ويكتبه الاستوديو من المخطط؛ لا تنشئه ولا تعدّله ولا تكتب ملف سمة ثانيًا باسم AppTheme.");
  // l10n:content
  b.writeln("- في lib/main.dart استورد 'theme/app_theme.dart' وضع theme: AppTheme.theme() في MaterialApp؛ الاستيراد بلا استعمال مرفوض في فحص الاكتمال.");
  // l10n:content
  b.writeln("- من الشاشات استورد '../theme/app_theme.dart' واستعمل AppTheme.primary وAppTheme.color0..color3 وAppTheme.radius وAppTheme.gap بدل ألوان وأنصاف أقطار من عندك.");
  if (p.blueprint != null) {
    // l10n:content
    b.writeln('هذه واجهة الملف بالحرف، وما عداها غير موجود:');
    b.writeln(p.blueprint!.themeInterface());
  }
  return b.toString().trimRight();
}

/// سقف طلب إصلاح الكود كاملًا (المطالبة كلها): طلب صغير مركّز لا يرفضه
/// حدّ المزوّد. كان طلب الإصلاح يحمل ورقة أسلوب وبيانًا وتوجيهًا وقواعد
/// كاملة فجاء «الطلب أكبر من المسموح» ولم يُصلح شيء.
const int codeRepairPromptMaxChars = 9000;

/// مطالبة إصلاح كود مركّزة: نقطة واحدة، بلا ورقة أسلوب ولا بيان مشترك،
/// والقواعد التي تمسّ النقطة فقط، ومخرج حالي مقصوص ليناسب السقف.
String codeRepairPrompt(Project p, String ownOutput, String notes) {
  if (flagshipForProject(p)) {
    // إصلاح المحتوى لا المحرك: نقطة واحدة، ومخرج JSON كامل وحده.
    final head = StringBuffer();
    // l10n:content — مطالبة مزوّد
    head.writeln('المشروع: ${_clip(p.title, 120)}');
    // الإصلاح يرى الفكرة: بلا بها يصلح النموذج الهوية نحو مثال عام.
    // l10n:content — مطالبة مزوّد
    head.writeln('الفكرة: ${_clip(p.idea, 600)}');
    final dir = p.directionFor('code').trim();
    if (dir.isNotEmpty) {
      // l10n:content — مطالبة مزوّد
      head.writeln('توجيه صاحب المشروع: ${_clip(dir, 300)}');
    }
    head.writeln(flagshipRepairNote([notes.trim()], arabic: p.arabicUi));
    head.writeln();
    head.writeln(flagshipCodeInstruction(arabicUi: p.arabicUi));
    // l10n:content
    const marker = '\nمحتواك الحالي:\n';
    final budget =
        codeRepairPromptMaxChars - head.length - marker.length - 32;
    final clipped = _clip(ownOutput, budget < 800 ? 800 : budget);
    final out = '$head$marker$clipped';
    return out.length <= codeRepairPromptMaxChars
        ? out
        : out.substring(0, codeRepairPromptMaxChars);
  }
  final head = StringBuffer();
  // l10n:content — مطالبة مزوّد
  head.writeln('المشروع: ${_clip(p.title, 120)}');
  // l10n:content — مطالبة مزوّد
  head.writeln('الفكرة: ${_clip(p.idea, 600)}');
  // l10n:content
  head.writeln('أصلح النقطة التالية فقط في كودك، وأعد إخراج الملفات كاملة بنفس صيغة المسارات. لا تعلّق ولا تكتب مقدمة.');
  head.writeln(_clip(notes.trim(), 1500));
  head.writeln();
  head.writeln(codeFilesInstruction);
  head.writeln();
  head.writeln(importsRule);
  head.writeln();
  head.writeln(modernApiRule);
  if (p.arabicUi) {
    head.writeln();
    head.writeln(rtlRule);
  }
  if (p.blueprint != null && p.blueprintApproved) {
    head.writeln();
    head.writeln(themeRule(p));
  }
  // قاعدة الحفظ طويلة: لا تُحمل إلا إذا كانت النقطة عنها أو الكود يستعملها.
  if (notes.contains('AppStore') ||
      notes.contains('app_store') ||
      ownOutput.contains('AppStore')) {
    if (projectNeedsPersistence(p)) {
      head.writeln();
      head.writeln(persistenceRule);
    }
  }
  // l10n:content
  const marker = '\nشغلك الحالي:\n';
  final budget =
      codeRepairPromptMaxChars - head.length - marker.length - 32;
  final clipped = _clip(ownOutput, budget < 800 ? 800 : budget);
  final out = '$head$marker$clipped';
  return out.length <= codeRepairPromptMaxChars
      ? out
      : out.substring(0, codeRepairPromptMaxChars);
}

/// مطالبة القسم: يراجع شغله هو، على ملاحظاته هو بس.
String revisionPrompt(Department d, Project p, String ownOutput, String notes) {
  final b = StringBuffer();
  // l10n:content
  b.writeln('المشروع: ${p.title}');
  // l10n:content
  b.writeln('الفكرة: ${p.idea}');
  if (uiDepartments.contains(d.id) && p.styleSheet.trim().isNotEmpty) {
    b.writeln();
    b.writeln(profileFor(p.type).sheetPromptLabel);
    b.writeln(p.styleSheet.trim());
  }
  final manifestBlock =
      p.manifest.promptBlock(d.id, arabic: p.isArabicOutput);
  if (manifestBlock.trim().isNotEmpty) {
    b.writeln();
    b.writeln(manifestBlock);
  }

  final dir = p.directionFor(d.id).trim();
  if (dir.isNotEmpty) {
    b.writeln();
    // l10n:content
    b.writeln('توجيه صاحب المشروع لهذا القسم:');
    b.writeln(dir);
  }
  b.writeln();
  // l10n:content
  b.writeln('شغلك الحالي:');
  b.writeln(_clip(ownOutput, 5000));
  b.writeln();
  // l10n:content
  b.writeln('ملاحظات الجودة على عملك أنت فقط:');
  b.writeln(notes.trim());
  b.writeln();
  // l10n:content
  if (d.id == 'code' && flagshipForProject(p)) {
    b.writeln();
    b.writeln(flagshipCodeInstruction(arabicUi: p.arabicUi));
  } else if (d.id == 'code') {
    b.writeln();
    b.writeln(codeFilesInstruction);
    b.writeln();
    b.writeln(importsRule);
    b.writeln();
    b.writeln(modernApiRule);
    if (p.arabicUi) {
      b.writeln();
      b.writeln(rtlRule);
    }
    if (projectNeedsPersistence(p)) {
      b.writeln();
      b.writeln(persistenceRule);
    }
    if (p.blueprint != null && p.blueprintApproved) {
      b.writeln();
      b.writeln(themeRule(p));
    }
  }
  // l10n:content
  b.writeln('أعد كتابة مخرجك كاملًا بعد معالجة كل نقطة. لا تعلّق على الملاحظات، ولا تكتب مقدمة — المخرج النهائي فقط.');
  return b.toString();
}

/// بيقرأ الملاحظات من رد الجودة: معرّف القسم بين قوسين، وبعده نقاطه.
Map<String, String> parseDeptNotes(String text) {
  final out = <String, String>{};
  final re = RegExp(r'\[\s*(design|code|art|audio|quality)\s*\]', caseSensitive: false);
  final matches = re.allMatches(text).toList();
  for (var i = 0; i < matches.length; i++) {
    final id = matches[i].group(1)!.toLowerCase();
    final start = matches[i].end;
    final end = i + 1 < matches.length ? matches[i + 1].start : text.length;
    final body = text.substring(start, end).trim();
    if (body.isEmpty) continue;
    out[id] = out.containsKey(id) ? '${out[id]}\n$body' : body;
  }
  return out;
}

/// ملاحظات تجريبية بلا مفتاح — حتى يرى المستخدم شكل الجولة.
String demoReviewNotes(Project p) {
  final b = StringBuffer();
  final isGame = p.type == ProjectType.game;
  b.writeln('[design]');
  if (isGame) {
    // l10n:content
    b.writeln('- حدّد حلقة اللعب في ٣ خطوات مكتوبة.');
  } else {
    // l10n:content
    b.writeln('- حدّد المهمة الواحدة والشاشات التي تخدمها فقط.');
  }
  b.writeln('[code]');
  if (isGame) {
    // l10n:content
    b.writeln('- اختصر main.dart وأضف تعليق عند كل قسم.');
  } else {
    // l10n:content
    b.writeln('- أضف تحققًا من الإدخال ورسالة خطأ واضحة.');
  }
  b.writeln('[art]');
  if (isGame) {
    // l10n:content
    b.writeln('- اذكر مصدر كل أصل بترخيصه.');
  } else {
    // l10n:content
    b.writeln('- حدّد الأيقونة ولوحة الألوان بلا أصول زائدة.');
  }
  b.writeln('[audio]');
  if (isGame) {
    // l10n:content
    b.writeln('- اربط كل مؤثر بحدث واضح.');
  } else {
    // l10n:content
    b.writeln('- قل صريحًا إن كان الصوت غير مطلوب لهذا النوع.');
  }
  return b.toString();
}


/// خطة البناء قبل الصرف: ما ينوي كل قسم عمله، انطلاقًا من توجيهه ومخرجاته الحالية.
/// ما بتكلّف أي طلب — مبنية من اللي عنده الآن.
class BuildStep {
  final String deptId;
  final String deptName;
  final String action; // 'new' أو 'revise' أو 'same'
  final String detail;
  const BuildStep({
    required this.deptId,
    required this.deptName,
    required this.action,
    required this.detail,
  });
}

List<BuildStep> planFor(Project p) {
  final out = <BuildStep>[];
  for (final base in departments) {
    final d = departmentFor(p.type, base.id) ?? base;
    final st = p.stages.firstWhere((s) => s.deptId == d.id);
    final dir = p.directionFor(d.id).trim();
    final has = st.output.trim().isNotEmpty;
    final action = !has ? 'new' : (dir.isEmpty ? 'same' : 'revise');
    final detail = switch (action) {
      'new' => dir.isEmpty
          ? '${tr('يكتب')} ${tr(d.task)}'
          : '${tr('يكتب')} ${tr(d.task)} — ${tr('والتوجيه:')} $dir',
      'same' => tr('لديه مخرج، ولا يوجد توجيه جديد — يُعاد كما هو'),
      _ => '${tr('بيعيد على مخرجاته بموجب توجيهك:')} $dir',
    };
    out.add(BuildStep(
        deptId: d.id, deptName: d.name, action: action, detail: detail));
  }
  return out;
}

/// عدد الطلبات اللي راح تنصرف بهالبناء (كل قسم إله مزوّد جاهز = طلب).
int plannedCalls(Project p, StudioSettings s) {
  var n = 0;
  for (final d in departments) {
    if (s.providerFor(d.id).ready) n++;
  }
  return n;
}

/// تشخيص فشل البناء بالعربي: نأخذ سجل الـworkflow ونطلب من المزوّد تحديد ما انكسر.
String failurePrompt(String log) {
  final b = StringBuffer();
  // l10n:content
  b.writeln('هذا سجل بناء فاشل من GitHub Actions لمشروع Flutter:');
  b.writeln('```');
  b.writeln(_clip(log, 6000));
  b.writeln('```');
  b.writeln();
  // l10n:content
  b.writeln('اكتب بالعربي، بلا مقدمات:');
  // l10n:content
  b.writeln('١) ما الذي انكسر بالضبط (سطر أو سطرين، بلغة واضحة).');
  // l10n:content
  b.writeln('٢) ما التغيير المطلوب — بالضبط، وأين في الملف أو الخطوة.');
  // l10n:content
  b.writeln('٣) إذا في احتمالين، رتّبهم بالأرجح أولاً.');
  // l10n:content
  b.writeln('لا تُعِد السجل، ولا تكتب كلامًا عامًّا. وإن لم يكفِ السجل، فبيّن ما ينقص.');
  return b.toString();
}

/// أخطاء dart analyze من سجل GitHub Actions → ملاحظة إصلاح لقسم البرمجة.
/// هذا نفس فكرة «حلّل الفشل»، لكن قبل البناء لا بعده: نلتقط الخطأ في أسرع مكان.
///
/// صيغة dart analyze الحقيقية (مقيسة من تشغيل على Actions):
///   error - main.dart:11:15 - The method 'X' isn't defined … - undefined_method
/// وبعض الإصدارات تكتبها بفواصل نقطية: error • الرسالة • lib/main.dart:11:15 • code
/// فنتقبل الشكلين، ولا نعتمد على شكل واحد.
/// أقصى عدد محاولات إصلاح تلقائي لكود يرفضه المحلّل قبل التوقف وطلب تدخّل.
const int autoFixMaxPasses = 4;

/// ميزانية إصلاح البوابة وحدها، حتى لا تجوّع إصلاحات analyze.
const int gateFixMaxPasses = 4; // كل محاولة نقطة واحدة صغيرة، فالميزانية أوسع

/// هل نجرّب إصلاحًا آخر؟ [passes] عدد المحاولات التي جرت، و[note] ملاحظة المحلّل.
bool shouldAutoFixAgain(int passes, String note) =>
    note.trim().isNotEmpty && passes < autoFixMaxPasses;

/// رسالة التوقف بعد استنفاد المحاولات: تقول كم حاولنا وتعرض أخطاء
/// المحلّل نفسها (سطور «- ملف:سطر — رسالة») لا ترويسة الملاحظة.
String autoFixExhaustedMessage(String note) {
  final errors = note
      .split('\n')
      .map((e) => e.trim())
      .where((e) => e.startsWith('- '))
      .map((e) => e.substring(2))
      .take(3)
      .toList();
  final shown = errors.isEmpty
      ? note.split('\n').map((e) => e.trim()).firstWhere((e) => e.isNotEmpty,
          orElse: () => '')
      : errors.join('\n');
  final short = shown.length > 600 ? '${shown.substring(0, 600)}…' : shown;
  return tr('dart analyze ما زال يرفض الكود بعد $autoFixMaxPasses محاولات إصلاح تلقائي. ' 'افتح قسم البرمجة وعدّل الكود يدويًّا، أو اضغط «حلّل الفشل» أسفل هذه الرسالة. أخطاء المحلّل:\n$short');
}

/// سجل البناء كما يُعرض للمستخدم عند الفشل: أخطاء المحلّل نفسها أولًا،
/// لا ذيل السجل (تنظيف ما بعد المهمة) الذي لا يقول شيئًا عن السبب.
/// سجل البناء كما يُعرض ويُنسخ: أسرار المستخدم المضبوطة وأي نمط مفتاح
/// معروف تُخفى قبل العرض، فلا تتسرب في صورة أو نسخ.
String buildLogForDisplay(String log, {Iterable<String> secrets = const []}) {
  log = redactSecrets(log, secrets: secrets);
  final note = analyzeNoteFromLog(log);
  if (note.isNotEmpty) return note.trim();
  final hits = <String>[];
  for (final raw in log.split('\n')) {
    final line = raw
        .replaceFirst(RegExp(r'^\d{4}-\d\d-\d\dT[\d:.]+Z\s?'), '')
        .trim();
    if (line.isEmpty) continue;
    if (RegExp(r'error|Error|ERROR|FAILED|failed|Exception|##\[error\]')
        .hasMatch(line)) {
      hits.add(line);
      if (hits.length >= 12) break;
    }
  }
  if (hits.isNotEmpty) return hits.join('\n');
  return log.length > 2500 ? log.substring(log.length - 2500) : log;
}

/// توقيع الخطأ: نصّ الأخطاء بلا أرقام الأسطر ولا التواريخ — لمعرفة هل تغيّر
/// شيء بين محاولتين. توقيع متكرر يعني أن الحلقة تدور، لا أن الإصلاح يتقدّم.
String failureSignature(String note) {
  final parts = <String>[];
  for (final raw in note.split('\n')) {
    final line = raw.trim();
    if (!line.startsWith('- ')) continue;
    final segs = line.substring(2).split(' — ').map((e) => e.trim()).toList();
    if (segs.isEmpty) continue;
    // الموقع بلا أرقام أسطر: نقل السطر ليس عطلًا جديدًا.
    final where = segs.first.replaceAll(RegExp(r':\d+(:\d+)?'), '');
    // سطور التوجيه في الملاحظة تبدأ بـ«- » أيضًا — نتجاهلها: ليست أخطاء.
    if (!where.contains('.dart')) continue;
    final code = segs.length > 1 ? segs.last : '';
    // الرسالة بلا أسماء بين علامتي تنصيص وبأول ٨٠ محرفًا: اختلاف الاسم وحده
    // (sinh مقابل cosh) هو نفس العطل، ونصيحة المحلّل الطويلة تُقصّ.
    final body = (segs.length > 2 ? segs.sublist(1, segs.length - 1).join(' ') : '')
        .replaceAll(RegExp(r"'[A-Za-z_][A-Za-z0-9_]*'"), "''")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    // نصيحة المحلّل («Try correcting the name…») زخرفة تتغيّر مع كل اسم.
    final hint = body.indexOf('Try correcting');
    final core = hint >= 0 ? body.substring(0, hint).trim() : body;
    final short = core.length > 80 ? core.substring(0, 80) : core;
    parts.add('$where|$code|$short');
  }
  parts.sort();
  return parts.join('\n');
}

/// هل الخطأ من نوع «دالة/عضو غير موجود»؟ هذه تُنفَّذ يدويًّا، لا تُستورد.
bool noteHasUndefinedNames(String note) =>
    note.contains('undefined_method') ||
    note.contains('undefined_function') ||
    note.contains("isn't defined") ||
    note.contains('غير معرّفة'); // l10n:content — مطابقة رسالة مزوّد

/// توجيه يُضاف لملاحظة الإصلاح حين يكون الخطأ اسمًا غير موجود.
// l10n:content — مطالبة مزوّد
const String undefinedNamesGuidance = '''
قاعدة الأسماء غير الموجودة:
- إذا قال المحلّل إن دالة أو عضوًا غير معرّف، فهو ليس في المكتبة: نفّذه أنت.
- لا تُضِف استيرادًا ولا تفترض وجود الدالة في dart:math — غير الموجودة لا تُستورد.
- مثال محسوم: dart:math فيها sin وcos وtan وexp وlog وsqrt وpow، ولا يوجد فيها sinh ولا cosh ولا tanh.
  اكتبها بنفسك:
    double sinh(double x) => (exp(x) - exp(-x)) / 2;
    double cosh(double x) => (exp(x) + exp(-x)) / 2;
    double tanh(double x) => sinh(x) / cosh(x);
- وينطبق هذا على أي دالة أخرى يشتكي منها المحلّل: عرّفها في الكود ثم استعملها.
''';

/// رسالة توقف حين يتكرر نفس الخطأ: تسمّي المتكرر وتقول إن محاولة أخرى لا تفيد.
String repeatedFailureMessage(String note) {
  final first = note
      .split('\n')
      .map((e) => e.trim())
      .where((e) => e.startsWith('- '))
      .map((e) => e.substring(2))
      .firstWhere((e) => e.isNotEmpty, orElse: () => '');
  final short = first.length > 180 ? '${first.substring(0, 180)}…' : first;
  return tr('توقّفت: نفس الخطأ رجع كما هو، ومحاولة إصلاح أخرى بنفس التعليم لن تغيّره. المتكرر: $short');
}

String analyzeNoteFromLog(String log) {
  final errors = <String>[];
  for (final raw in log.split('\n')) {
    final line = raw
        .replaceFirst(RegExp(r'^\d{4}-\d\d-\d\dT[\d:.]+Z\s?'), '')
        .trim();
    final m = RegExp(r'^error\s*[-•]\s*(.+)$').firstMatch(line);
    if (m == null) continue;
    final parts = m
        .group(1)!
        .split(RegExp(r'\s+[-•]\s+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) continue;
    // موقع الخطأ قد يكون أول جزء أو أوسطه — نبحث عنه في كل الأجزاء.
    String? where;
    final rest = <String>[];
    for (final part in parts) {
      final at = RegExp(r'([A-Za-z0-9_./-]+\.dart):(\d+):(\d+)').firstMatch(part);
      if (at == null) {
        rest.add(part);
        continue;
      }
      var path = at.group(1)!;
      if (!path.startsWith('lib/') && !path.startsWith('assets/')) {
        path = 'lib/$path';
      }
      where = '$path:${at.group(2)}:${at.group(3)}';
      final tail = part.substring(at.end).trim();
      if (tail.isNotEmpty) rest.add(tail);
    }
    if (where == null) continue;
    errors.add('- ${[where, ...rest].join(' — ')}');
    if (errors.length >= 3) break; // طلب إصلاح مركّز: أول ثلاث نقاط فقط
  }
  if (errors.isEmpty) return '';
  final b = StringBuffer();
  // l10n:content
  b.writeln('dart analyze رفض الكود قبل البناء. هذه الأخطاء كما رجعت من المحلّل:');
  for (final e in errors) {
    b.writeln(e);
  }
  b.writeln();
  // l10n:content
  b.writeln('أصلح كل خطأ في الملف المذكور بالضبط (لا تعيد كتابة ما ليس فيه خطأ)، '
      'وأعد إخراج الملفات كاملة بنفس صيغة المسارات: مسار كل ملف فوق بلوكه.');
  if (errors.join(' ').contains('undefined_named_parameter') &&
      (errors.join(' ').contains("'primary'") ||
          errors.join(' ').contains("'onPrimary'"))) {
    // l10n:content — مطالبة مزوّد
    b.writeln();
    b.writeln('تنبيه محسوم: primary وonPrimary أُزيلا من styleFrom في Flutter الحديث. '
        'استبدل primary: بـbackgroundColor: وonPrimary: بـforegroundColor: في كل موضع، ولا تلمس AppTheme.primary ولا primaryColor.');
  }
  if (noteHasUndefinedNames(errors.join(' '))) {
    // l10n:content — مطالبة مزوّد
    b.writeln();
    b.write(undefinedNamesGuidance);
  }
  return b.toString();
}

/// المحرّك: يمشي على الأقسام بالترتيب، وكل قسم بياخذ مخرجات اللي قبله.
class StudioEngine {
  final Transport transport;

  /// الانتظار عند حدّ السرعة — الاختبارات بتحط نسخة ما بتنام.
  final Future<void> Function(Duration)? wait;
  StudioEngine(this.transport, {this.wait});

  /// المرفقات اللي بينبعث بهاي الطلب: صور للمزوّدين اللي بيقروها، وصوت لجيميني.
  Future<List<MediaPart>> _mediaFor(
      ProviderConfig cfg, Project p, String deptId) async {
    final files = p.filesFor(deptId);
    final media = <MediaPart>[];
    var images = 0;
    var audios = 0;
    for (final f in files) {
      if (f.isImage && configReadsImages(cfg) && images < 3) {
        final bytes = await readBytes(f.path);
        if (bytes == null) continue;
        media.add(MediaPart(mimeOf(f.name), base64Of(bytes), f.name));
        images++;
      } else if (f.isAudio && providerReadsAudio(cfg.kind) && audios < 1) {
        final bytes = await readBytes(f.path);
        if (bytes == null) continue;
        media.add(MediaPart(mimeOf(f.name), base64Of(bytes), f.name));
        audios++;
      }
    }
    return media;
  }


  /// تحليل فشل البناء: بياخذ السجل، وبياسترجاع تشخيص عربي من مزوّد قسم الجودة.
  Future<String> analyseFailure(String log, StudioSettings settings,
      {bool fallbackOn = true}) async {
    final cfg = settings.providerFor('quality');
    if (!cfg.usable) {
      return tr('لا يوجد مزوّد جاهز لقسم الجودة، فلا أستطيع تحليل السجل. ' 'أدخل مفتاحًا ورابطًا لقسم الجودة ثم أعد المحاولة.');
    }
    final res = await completeWithChain(
        transport, cfg,
        // l10n:content
        'أنت مهندس بناء (build engineer) هادئ ومحدد. تقرأ سجل فشل وتحدد ما انكسر وما يُصلح.',
        failurePrompt(log),
        wait: wait,
        chain: settings.fallbackChain,
        on: fallbackOn);
    return res.text.trim();
  }

  /// جولة مراجعة كاملة: الجودة بتكتب ملاحظات لكل قسم، وكل قسم بيعدّل على ملاحظاته.
  /// الميزانية: طلب واحد للمراجعة + طلب لكل قسم عنده ملاحظات (٥ كحد أقصى).
  Future<Project> runReview(
    Project project,
    StudioSettings settings, {
    void Function(Project)? onUpdate,
    void Function(ProviderKind kind, String? error)? onCall,
    /// لقطات الشاشة الحقيقية من آخر بناء — الجودة تكتب ملاحظاتها من الصورة.
    List<MediaPart> shots = const [],

    /// يُسأل قبل طلب الملاحظات وقبل كل قسم: الوقف حقيقي، لا يُصرف
    /// طلب جديد بعده. الطلب الجاري نفسه لا يُلغى.
    bool Function()? shouldStop,
  }) async {
    var p = project;
    final before = {for (final s in p.stages) s.deptId: s.output};
    if (p.stages.any((s) => s.status == StageStatus.done)) {
      p = p.withVersion(p.snapshot('review'));
    }

    final qCfg = settings.providerFor('quality');
    final seesShots = configReadsImages(qCfg);
    final shotMedia = seesShots ? shots.take(3).toList() : const <MediaPart>[];
    String notesText;
    if (shouldStop != null && shouldStop()) {
      notesText = '';
    } else if (qCfg.ready) {
      try {
        final notesRes = await completeWithChain(
            transport,
            qCfg,
            departmentFor(p.type, 'quality')?.systemPrompt ?? departmentById('quality')!.systemPrompt,
            reviewNotesPrompt(p, shots: shots.length, seesShots: seesShots),
            media: shotMedia,
            wait: wait,
            chain: settings.fallbackChain,
            on: p.fallbackOn);
        notesText = notesRes.text;
        onCall?.call(qCfg.kind, null);
      } catch (e) {
        onCall?.call(qCfg.kind, e.toString());
        notesText = '';
      }
    } else {
      notesText = demoReviewNotes(p);
    }
    final notes = parseDeptNotes(notesText);

    for (final base in departments) {
      // الوقف بين الأقسام: ما نبدأ تعديل قسم جديد بعد ضغط «وقف».
      if (shouldStop != null && shouldStop()) break;
      final dept = departmentFor(p.type, base.id) ?? base;
      if (dept.id == 'quality') continue;
      final own = notes[dept.id] ?? '';
      if (own.trim().isEmpty) continue; // بلا ملاحظات = بلا طلب
      final existing = p.stages.firstWhere((s) => s.deptId == dept.id);
      if (existing.output.trim().isEmpty) continue;
      final cfg = settings.providerFor(dept.id);
      p = p.withStage(existing.copyWith(status: StageStatus.running, error: ''));
      onUpdate?.call(p);
      final sw = Stopwatch()..start();
      try {
        var passes = 1;
        var text = existing.output;
        if (cfg.usable) {
          final res = await completeWithFallback(transport, cfg, p,
              dept.systemPrompt, revisionPrompt(dept, p, existing.output, own),
              wait: wait, arabicContinue: requestIsArabic(p),
              chain: settings.fallbackChain);
          if (!res.complete) {
            throw ApiException(tr(
                'انقطع رد المزوّد ولم يكتمل بعد ثلاث محاولات — بقي المخرج السابق كما هو. أعد المحاولة.'));
          }
          text = res.text;
          passes = res.passes;
        } else if (!existing.demo) {
          // بلا مفتاح: التجريبي لا يستبدل مخرجاً حقيقياً قائماً أبداً.
          text = existing.output;
          passes = existing.passes;
        } else {
          text = demoOutput(dept, p);
        }
        if (cfg.usable) onCall?.call(cfg.kind, null);
        final parsed = parseManifestBlock(text);
        if (parsed.found) {
          text = parsed.text;
          p = p.withManifest(p.manifest.mergeWrites(dept.id, parsed.values));
        }
        sw.stop();
        p = p.withStage(StageRun(
          deptId: dept.id,
          status: StageStatus.done,
          output: text,
          providerName: cfg.usable
              ? providerShort(cfg.kind)
              : existing.providerName,
          demo: cfg.usable ? false : existing.demo,
          ms: sw.elapsedMilliseconds,
          passes: passes,
        ));
        onUpdate?.call(p);
      } catch (e) {
        onCall?.call(cfg.kind, e.toString());
        sw.stop();
        p = p.withStage(existing.copyWith(
          status: StageStatus.failed,
          error: e.toString(),
        ));
        onUpdate?.call(p);
        break;
      }
    }

    final after = {for (final s in p.stages) s.deptId: s.output};
    return p.withReview(ReviewRound(
      n: p.reviews.length + 1,
      at: DateTime.now(),
      notes: notes,
      before: before,
      after: after,
    ));
  }

  /// إصلاح قسم واحد بملاحظات جاهزة — نفس مسار إعادة الكتابة في المراجعة،
  /// لكن الملاحظة تأتي من البناء (أخطاء dart analyze) لا من قسم الجودة.
  /// يرجّع المشروع بعد الكتابة، ويرمي الخطأ إن فشل المزوّد.
  Future<Project> reviseWithNote(
    Project project,
    StudioSettings settings,
    String deptId,
    String notes, {
    void Function(Project)? onUpdate,
    void Function(ProviderKind kind, String? error)? onCall,
  }) async {
    final dept = departmentFor(project.type, deptId);
    if (dept == null) return project;
    var p = project;
    final existing = p.stages.firstWhere((s) => s.deptId == deptId);
    final cfg = settings.providerFor(deptId);
    if (!cfg.usable) {
      throw ApiException(tr('لا يوجد مزوّد جاهز لقسم البرمجة، فلا أستطيع إصلاح الأخطاء تلقائيًا.'));
    }
    p = p.withStage(existing.copyWith(status: StageStatus.running, error: ''));
    onUpdate?.call(p);
    final sw = Stopwatch()..start();
    try {
      final res = await completeWithChain(
          transport, cfg, dept.systemPrompt,
          deptId == 'code'
              ? codeRepairPrompt(p, existing.output, notes)
              : revisionPrompt(dept, p, existing.output, notes),
          wait: wait, chain: settings.fallbackChain, on: p.fallbackOn);
      if (!res.complete) {
        throw ApiException(tr('انقطع رد المزوّد ولم يكتمل — بقي الكود السابق كما هو.'));
      }
      var text = res.text;
      final parsed = parseManifestBlock(text);
      if (parsed.found) {
        text = parsed.text;
        p = p.withManifest(p.manifest.mergeWrites(deptId, parsed.values));
      }
      sw.stop();
      onCall?.call(cfg.kind, null);
      p = p.withStage(StageRun(
        deptId: deptId,
        status: StageStatus.done,
        output: text,
        providerName: res.servedBy.isNotEmpty ? res.servedBy : providerShort(cfg.kind),
        demo: false,
        ms: sw.elapsedMilliseconds,
        passes: res.passes,
      ));
      onUpdate?.call(p);
      return p;
    } catch (e) {
      onCall?.call(cfg.kind, e.toString());
      sw.stop();
      p = p.withStage(existing.copyWith(
          status: StageStatus.failed, error: e.toString()));
      onUpdate?.call(p);
      rethrow;
    }
  }

  Future<Project> run(
    Project project,
    StudioSettings settings, {
    String? only,
    bool force = false,
    void Function(Project)? onUpdate,
    void Function(ProviderKind kind, String? error)? onCall,

    /// تقدّم محاولات القسم الجاري (من ننتظر، وإلى من انتقلنا) للواجهة.
    void Function(String deptId, String message)? onProgress,

    /// يُسأل قبل كل قسم: إذا رجّع true نتوقف قبل ما ينصرف أي طلب جديد.
    bool Function()? shouldStop,
  }) async {
    var p = project;
    // كل تشغيل يُحفظ كنسخة قبل أن نمسّ أي مخرج.
    if (p.stages.any((s) => s.status == StageStatus.done)) {
      p = p.withVersion(p.snapshot(only ?? 'all'));
    }
    // الأقسام الخمسة هي هي في كل نوع، وكل واحد يُسأل بكلام نوعه:
    // تصميم اللعبة/التطبيق/الأداة، والفن/الهوية البصرية/الواجهة والأيقونة…
    final ids = p.type.defaultDepartments;
    final queue = only == null
        ? [
            for (final d in departments)
              if (ids.contains(d.id)) departmentFor(p.type, d.id) ?? d
          ]
        : [
            for (final d in departments)
              if (d.id == only) departmentFor(p.type, d.id) ?? d
          ];
    for (final dept in queue) {
      // الوقف بين الأقسام: ما نبدأ قسمًا جديدًا بعد ضغط «وقف».
      if (shouldStop != null && shouldStop()) break;
      final existing = p.stages.firstWhere((s) => s.deptId == dept.id);
      // بتشغيل قسم لحاله بنعيد حتى لو منجز؛ بالبناء الكامل بنكمّل الناقص بس.
      if (only == null && !force && existing.status == StageStatus.done) {
        continue;
      }

      final cfg = settings.providerFor(dept.id);
      // بلا مفتاح ومخرج حقيقي قائم: التجريبي لا يستبدله، يبقى كما هو.
      if (!cfg.usable &&
          !existing.demo &&
          existing.status == StageStatus.done &&
          existing.output.trim().isNotEmpty) {
        continue;
      }
      p = p.withStage(existing.copyWith(
        status: StageStatus.running,
        error: '',
        providerName: providerShort(cfg.kind),
        demo: !cfg.usable,
      ));
      onUpdate?.call(p);

      final sw = Stopwatch()..start();
      var passes = 1;
      try {
        final prior = p.stages
            .where((s) => s.status == StageStatus.done && s.deptId != dept.id)
            .toList();
        String text;
        bool demo;
        var servedBy = '';
        if (cfg.usable) {
          final media = await _mediaFor(cfg, p, dept.id);
          final res = await completeWithFallback(
              transport, cfg, p, dept.systemPrompt,
              buildUserPrompt(dept, p, prior),
              media: media,
              wait: wait,
              arabicContinue: requestIsArabic(p),
              onProgress: onProgress == null
                  ? null
                  : (m) => onProgress(dept.id, m),
              chain: settings.fallbackChain);
          if (!res.complete) {
            throw ApiException(tr(
                'انقطع رد المزوّد ولم يكتمل بعد ثلاث محاولات — لم يُخزَّن أي شيء. أعد تشغيل القسم.'));
          }
          text = res.text;
          passes = res.passes;
          servedBy = res.servedBy;
          onCall?.call(cfg.kind, null);
          demo = false;
        } else {
          text = demoOutput(dept, p);
          demo = true;
        }
        final parsed = parseManifestBlock(text);
        if (parsed.found) {
          text = parsed.text;
          p = p.withManifest(p.manifest.mergeWrites(dept.id, parsed.values));
        }
        sw.stop();
        p = p.withStage(StageRun(
          deptId: dept.id,
          status: StageStatus.done,
          output: text,
          providerName: servedBy.isEmpty ? providerShort(cfg.kind) : servedBy,
          fallbackBy: servedBy,
          demo: demo,
          ms: sw.elapsedMilliseconds,
          passes: passes,
        ));
        onUpdate?.call(p);
      } catch (e) {
        onCall?.call(cfg.kind, e.toString());
        sw.stop();
        p = p.withStage(StageRun(
          deptId: dept.id,
          status: StageStatus.failed,
          error: e.toString(),
          errorRaw: e is ApiException ? e.raw : '',
          providerName: providerShort(cfg.kind),
          demo: false,
          ms: sw.elapsedMilliseconds,
        ));
        onUpdate?.call(p);
        return p;
      }
    }
    return p;
  }
}

/// مخرجات تجريبية بلا مفتاح — حتى يرى المستخدم الشكل ويمضي على الخمسة.
/// النسخة التجريبية تحكي نوع المشروع أيضًا: أداة لا تُعطى وثيقة تصميم لعبة.
String demoOutput(Department d, Project p) {
  // بلا مفتاح، لعبة المنصات تأخذ محتوى قالب صالحاً من فكرتها هي،
  // لا هوية «قفزة النجم» الثابتة لكل فكرة.
  if (d.id == 'code' && flagshipForProject(p)) {
    return flagshipDemoContent(
      arabicUi: p.arabicUi,
      title: p.title,
      idea: p.idea,
      ideaHint: [
        for (final e in p.directions.entries) e.value,
        p.styleSheet,
      ].join(' '),
    );
  }
  // النسخة التجريبية بلغة الطلب أيضًا: طلب إنجليزي لا يستلم مخرجًا عربيًّا.
  if (!requestIsArabic(p)) {
    return p.type == ProjectType.game ? _demoGameEn(d, p) : _demoProductEn(d, p);
  }
  if (p.type == ProjectType.game) return _demoGame(d, p);
  return _demoProduct(d, p);
}

/// النسخة التجريبية الإنجليزية للعبة. نفس بنية العربية، ومعلَّمة صراحةً
/// بأنها مخرجات محلية لا مخرج مزوّد.
String _demoGameEn(Department d, Project p) {
  // l10n:content
  final title = p.title.isEmpty ? 'Untitled game' : p.title;
  // l10n:content
  final idea = p.idea.isEmpty ? 'The game idea' : p.idea;
  switch (d.id) {
    case 'design':
      // l10n:content
      return '''Trial output — no key. This is local demo content, not a provider result.

# Design document: $title

## The idea in one line
$idea

## Core loop (every ten seconds)
The player taps, the state changes, the result shows at once, then they repeat. The goal is a fast sense of improvement before anything else.

## Progression
- Stage 1: the basic loop, one clear goal.
- Stage 2: a new element that raises difficulty gradually.
- Stage 3: a faster rhythm and a reward for accuracy.

## Economy
- Currency: one simple point.
- Income: from finishing a round.
- Spend: one upgrade at a time, with a visible price.

## What this document leaves to you
Names, art direction and the final call on whether the game feels good.''';
    case 'code':
      // l10n:content
      return '''Trial output — no key. This is local demo content, not a provider result.

# Flutter project skeleton: $title

- pubspec.yaml — a plain Flutter project, no external packages
- lib/main.dart — the play screen and the counter
- lib/game.dart — the core loop logic
- test/game_test.dart — logic tests

## main.dart (short)
```dart
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: PlayPage()));

class PlayPage extends StatefulWidget {
  const PlayPage({super.key});
  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> {
  int score = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('\$score', style: const TextStyle(fontSize: 64)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => setState(() => score += 1),
                child: const Text('Tap'),
              ),
            ],
          ),
        ),
      );
}
```

## Next step
Replace the counter with the real loop from the design document, then add the upgrade screen.''';
    case 'art':
      // l10n:content
      return '''Trial output — no key. This is local demo content, not a provider result.

# Art: $title

## Direction
One strong accent colour, a dark background, and a single shape language: rounded squares with wide corners.

## Palette
| Use | Colour |
| --- | --- |
| Background | near-black |
| Surface | dark grey |
| Accent | warm amber |
| Success | green |

## Assets
| Need | Size | Source |
| --- | --- | --- |
| Buttons and icons | 128×128 | KayKit (CC0) |
| Character or piece | 256×256 | KayKit (CC0) |
| Complex animation | — | outside the agent's scope |

## Store screenshots
1. The first play screen with the big number.
2. The reward moment after a good round.
3. The upgrade screen with a clear price.

## Honestly
Ready-made assets and interfaces are strong here. Drawing from scratch and complex animation are weak, and a project that needs them needs an artist.''';
    case 'audio':
      // l10n:content
      return '''Trial output — no key. This is local demo content, not a provider result.

# Sound: $title

## Mood
Light and close, with short cues that stay pleasant if the player leaves sound on for an hour.

## Effects
- Tap → a short click → Kenney Audio (CC0)
- Round won → a rising note → Kenney Audio (CC0)
- Round lost → a soft falling note → Kenney Audio (CC0)
- Upgrade → a metal ring → freesound (CC0)
- Counter → a tick each second → freesound (CC0)

## Motif
Three notes on a simple instrument (marimba), at 100 BPM, rising a semitone every three rounds.

## Honestly
The sources are free and CC0, but they are not tailored to your taste; custom music needs a composer.''';
    case 'quality':
      // l10n:content
      return '''Trial output — no key. This is local demo content, not a provider result.

# Production: $title

## Stage plan
| Stage | Time | Output |
| --- | --- | --- |
| Core loop | 2 days | One screen and one working loop |
| Content and economy | 3 days | Three stages and an upgrade |
| Sound and visuals | 2 days | Assets wired in |
| Test and fix | 2 days | A shippable build |

## Quality check (12 items)
1. The app opens without crashing.
2. Play works with no network.
3. The score survives a restart.
4. Every button responds.
5. Text is readable at a glance.
6. Sound stops when the game leaves the screen.
7. No ad in the first minute of play.
8. The layout holds on 6" and 6.7" screens.
9. No memory leak after 10 rounds.
10. Leaving and returning restores the same state.
11. No errors in the system log.
12. A signed build ready to upload.

## Store text
$title — short rounds, one clear goal, no clutter.

## Ad ideas
1. A 15-second video: the first round and the first upgrade.
2. A before/after shot of the number.
3. A challenge: how far in 60 seconds.

## Honestly
Downloads and campaigns are your job, not the agent's. The agent prepares the text and the plan.''';
  }
  return '';
}

/// النسخة التجريبية الإنجليزية للتطبيق والأداة.
String _demoProductEn(Department d, Project p) {
  final isTool = p.type == ProjectType.tool;
  // l10n:content
  final title = p.title.isEmpty ? (isTool ? 'Untitled tool' : 'Untitled app') : p.title;
  // l10n:content
  final idea = p.idea.isEmpty ? (isTool ? 'The tool task' : 'The app idea') : p.idea;
  // l10n:content
  final kindName = isTool ? 'tool' : 'app';
  switch (d.id) {
    case 'design':
      // l10n:content
      return '''Trial output — no key. This is local demo content, not a provider result.

# $kindName design document: $title

## The idea in one line
$idea

## User and task
Someone opens the $kindName to finish one task and closes it having done that. No time spent exploring the interface.

## Screens
- Main screen: inputs on top, the result in the middle, one primary button.
- Result or details screen: what was done, and what can follow.
- A short settings screen: language, backup, delete.

## Flow
Open → enter what is needed → read the result → save or share. One screen between opening and the answer.

## What this document leaves to you
The name, the visual direction, and the final call on whether it feels right.''';
    case 'code':
      // l10n:content
      return '''Trial output — no key. This is local demo content, not a provider result.

# Flutter project skeleton: $title

- pubspec.yaml — a plain Flutter project, no external packages
- lib/main.dart — the input screen and the result
- lib/logic.dart — the calculation or task logic
- test/logic_test.dart — logic tests

## main.dart (short)
```dart
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: CalcPage()));

class CalcPage extends StatefulWidget {
  const CalcPage({super.key});
  @override
  State<CalcPage> createState() => _CalcPageState();
}

class _CalcPageState extends State<CalcPage> {
  final input = TextEditingController();
  String result = '';
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(controller: input),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => setState(() => result = input.text.trim()),
                child: const Text('Run'),
              ),
              const SizedBox(height: 12),
              Text(result, style: const TextStyle(fontSize: 24)),
            ],
          ),
        ),
      );
}
```

## Next step
Move the real logic into lib/logic.dart and cover it with tests before wiring more screens.''';
    case 'art':
      // l10n:content
      return '''Trial output — no key. This is local demo content, not a provider result.

# Look and identity: $title

## Direction
Calm and legible: one accent colour, generous spacing, and type that stays readable at a glance.

## Palette
| Use | Colour |
| --- | --- |
| Background | near-black |
| Surface | dark grey |
| Accent | warm amber |
| Muted text | grey |

## Assets
| Need | Size | Source |
| --- | --- | --- |
| Icons | 24×24 | Material icons |
| Illustration (optional) | 512×512 | CC0 packs |

## Honestly
The interface can be strong without custom art. A distinctive illustration or animation needs an artist.''';
    case 'audio':
      // l10n:content
      return '''Trial output — no key. This is local demo content, not a provider result.

# Sound: $title

## Does it need sound
A $kindName rarely needs sound; a short confirmation cue is enough.

## Effects
- Done → a short soft click → Kenney Audio (CC0)
- Error → a low short tone → Kenney Audio (CC0)

## Honestly
Keep it optional and off by default; sound in a utility is noise unless it confirms something.''';
    case 'quality':
      // l10n:content
      return '''Trial output — no key. This is local demo content, not a provider result.

# Production: $title

## Stage plan
| Stage | Time | Output |
| --- | --- | --- |
| Core screen and logic | 2 days | One working task end to end |
| Polish | 1 day | Empty states, errors, dark mode |
| Test and fix | 1 day | A shippable build |

## Quality check
1. The app opens without crashing.
2. The main task completes without network where possible.
3. Input survives a rotation.
4. Every button responds.
5. Errors say what to do next.
6. The layout holds on 6" and 6.7" screens.
7. No errors in the system log.
8. A signed build ready to upload.

## Store text
$title — one task, done quickly, without clutter.

## Honestly
Downloads and campaigns are your job. The agent prepares the text and the plan.''';
  }
  return '';
}

String _demoGame(Department d, Project p) {
  // l10n:content
  final title = p.title.isEmpty ? 'لعبة بلا اسم' : p.title;
  // l10n:content
  final idea = p.idea.isEmpty ? 'فكرة اللعبة' : p.idea;
  switch (d.id) {
    case 'design':
      // l10n:content
      return '''نسخة تجريبية — بلا مفتاح. هذه مخرجات محلية وليست من مزوّد.

# وثيقة تصميم: $title

## الفكرة بجملة
$idea

## الحلقة الأساسية (كل عشر ثوانٍ)
اللاعب يضغط، فتتغيّر الحركة، ويرى نتيجة فورية على الشاشة، ثم يكرّر. الهدف: إحساس سريع بالتحسّن قبل أي شيء آخر.

## التقدّم
- مرحلة ١: أساس اللعب، هدف واحد واضح.
- مرحلة ٢: عنصر جديد يزيد الصعوبة تدريجيًّا.
- مرحلة ٣: إيقاع أسرع، ومكافأة على الدقة.

## الاقتصاد
- العملة: نقطة واحدة بسيطة.
- الدخل: من إتمام الجولة.
- المصروف: ترقية واحدة في كل مرة، بلا صناديق عشوائية.
- ما يُترك لك: السعر النهائي وسرعة كسب النقاط.

## ما يُترك لصاحب المشروع
اسم اللعبة، الأيقونة، والذوق النهائي.''';
    case 'code':
      // l10n:content
      return '''نسخة تجريبية — بلا مفتاح. هذه مخرجات محلية وليست من مزوّد.

# هيكل مشروع Flutter: $title

- pubspec.yaml — مشروع Flutter عادي بلا حزم خارجية
- lib/main.dart — شاشة اللعب والعداد
- lib/game.dart — منطق الحلقة الأساسية
- test/game_test.dart — اختبار المنطق

## main.dart (مختصر)
```dart
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: PlayPage()));

class PlayPage extends StatefulWidget {
  const PlayPage({super.key});
  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> {
  int score = 0;

  void tap() => setState(() => score++);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('$title')),
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('\$score', style: const TextStyle(fontSize: 64)),
          const SizedBox(height: 24),
          FilledButton(onPressed: tap, child: const Text('العب')),
        ]),
      ),
    );
  }
}
```

## التشغيل
`flutter create .` داخل المجلد ثم `flutter run`. المنطق كله في شاشة واحدة لحد أول اختبار حقيقي.''';
    case 'art':
      // l10n:content
      return '''نسخة تجريبية — بلا مفتاح. هذه مخرجات محلية وليست من مزوّد.

# الاتجاه الفني: $title

## ثلاث كلمات
بسيط، دافئ، واضح.

## لوحة الألوان
- #0B0F14 خلفية
- #141A21 سطح
- #E3B341 لمسة أساسية
- #2EA043 نجاح
- #D29922 تنبيه
- #E6EDF3 نص

## الأصول
| الأصل | الحجم | المصدر |
| --- | --- | --- |
| أيقونة اللعبة | 512×512 | رسم مخصص |
| خلفية | 1080×1920 | Kenney (CC0) |
| أزرار وواجهة | 9-slice | Kenney UI Pack (CC0) |
| شخصية/عنصر لعب | 256×256 | KayKit (CC0) |
| أنيميشن معقّد | — | خارج نطاق الوكيل |

## لقطات المتجر
1. شاشة اللعب الأولى مع الرقم الكبير.
2. لحظة المكافأة بعد جولة ناجحة.
3. شاشة الترقية بسعر واضح.

## بصراحة
الأصول الجاهزة والواجهات قوية. أما الرسم من الصفر والأنيميشن المعقّد فضعيف — وإذا احتاجهما المشروع، فهما يحتاجان فنانًا.''';
    case 'audio':
      // l10n:content
      return '''نسخة تجريبية — بلا مفتاح. هذه مخرجات محلية وليست من مزوّد.

# الصوت: $title

## المزاج
خفيف وقريب، بإيقاع قصير لا يزعج لو أبقى اللاعب الصوت مفتوحًا ساعة.

## المؤثرات
- ضغطة ← نقرة قصيرة ← Kenney Audio (CC0)
- نجاح جولة ← نغمة صاعدة ← Kenney Audio (CC0)
- فشل ← نغمة هابطة خفيفة ← Kenney Audio (CC0)
- ترقية ← رنّة معدنية ← freesound (CC0)
- عدّاد ← تكّة كل ثانية ← freesound (CC0)

## الموتيف
ثلاث نغمات، بآلة بسيطة (marimba)، بمعدل ١٠٠ نبضة في الدقيقة، وترتفع نصف درجة كل ثلاث جولات.

## بصراحة
المصادر مجانية وCC0، لكنها غير مخصصة لذوقك — ومن أراد موسيقى على قياسه احتاج ملحّنًا.''';
    case 'quality':
      // l10n:content
      return '''نسخة تجريبية — بلا مفتاح. هذه مخرجات محلية وليست من مزوّد.

# الإنتاج: $title

## جدول المراحل
| المرحلة | المدة | المخرج |
| --- | --- | --- |
| أساس اللعب | ٢ يوم | شاشة وحلقة واحدة تشتغل |
| محتوى واقتصاد | ٣ أيام | ثلاث مراحل وترقية |
| صوت وصورة | ٢ يوم | أصول مركّبة |
| فحص وإصلاح | ٢ يوم | نسخة قابلة للنشر |

## فحص الجودة (١٢ بند)
1. التطبيق يفتح بلا انهيار.
2. اللعب يشتغل بلا شبكة.
3. النقاط تنحفظ بعد الإغلاق.
4. الأزرار كلها تستجيب.
5. النص العربي مقروء.
6. الصوت يتوقف عندما تخرج اللعبة من الشاشة.
7. لا يوجد إعلان قبل أول دقيقة لعب.
8. الشاشة تشتغل على ٦ بوصة و٦.٧ بوصة.
9. لا يوجد تسريب ذاكرة بعد ١٠ جولات.
10. الخروج والدخول يستعيدان الحالة نفسها.
11. لا أخطاء في سجل النظام.
12. نسخة موقّعة وجاهزة للرفع.

## نص المتجر
$title — لعبة قصيرة، جولة بعد جولة، بلا تعقيد.

## أفكار إعلانية
1. فيديو ١٥ ثانية: أول جولة وأول ترقية.
2. صورة قبل/بعد للرقم.
3. تحدي: كم تجيب بأول ٦٠ ثانية.

## بصراحة
جلب التنزيلات والحملات مسؤوليتك أنت، لا الوكيل. فالوكيل يجهّز النص والخطة، ولا يجلب مشتركين.''';
  }
  return '';
}

/// النسخة التجريبية للتطبيق والأداة: شاشات ومهمة، لا حلقة لعب.
String _demoProduct(Department d, Project p) {
  final isTool = p.type == ProjectType.tool;
  // l10n:content
  final title = p.title.isEmpty ? (isTool ? 'أداة بلا اسم' : 'تطبيق بلا اسم') : p.title;
  // l10n:content
  final idea = p.idea.isEmpty ? (isTool ? 'مهمة الأداة' : 'فكرة التطبيق') : p.idea;
  // l10n:content
  final kindName = isTool ? 'أداة' : 'تطبيق';
  switch (d.id) {
    case 'design':
      // l10n:content
      return '''نسخة تجريبية — بلا مفتاح. هذه مخرجات محلية وليست من مزوّد.

# وثيقة تصميم $kindName: $title

## الفكرة بجملة
$idea

## المستخدم والمهمة
مستخدم يفتح ال$kindName ليقضي مهمة واحدة، ويقفلها وقد أنجزها. لا وقت يُضاع في استكشاف واجهة.

## الشاشات
- شاشة رئيسية: المدخلات في الأعلى، والنتيجة في الوسط، وزر واحد أساسي.
- شاشة نتيجة/تفاصيل: ما أنجزه، وما يمكن فعله بعده.
- شاشة إعدادات قصيرة: اللغة، والنسخ الاحتياطي، والحذف.

## التدفّق
فتح ← إدخال ← نتيجة فورية ← حفظ محلي ← رجوع. ثلاث ضغطات كحد أقصى للمهمة الواحدة.

## حدود
- لا حسابات ولا شبكة في النسخة الأولى.
- تُحفظ البيانات محليًّا على الجهاز.

## ما يُترك لصاحب المشروع
الاسم، والأيقونة، والسعر، والذوق النهائي.''';
    case 'code':
      // l10n:content
      return '''نسخة تجريبية — بلا مفتاح. هذه مخرجات محلية وليست من مزوّد.

# هيكل مشروع Flutter: $title

- pubspec.yaml — مشروع Flutter عادي بلا حزم خارجية
- lib/main.dart — الشاشة الرئيسية والتدفّق
- lib/data.dart — التخزين المحلي
- test/data_test.dart — اختبار المنطق

## main.dart (مختصر)
```dart
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: HomePage()));

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _input = TextEditingController();
  String _result = '';

  void _run() => setState(() => _result = _input.text.trim().isEmpty
      ? 'أدخل قيمة أولًا'
      : 'النتيجة: \${_input.text.trim()}');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('$title')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          TextField(controller: _input, decoration: const InputDecoration(labelText: 'المدخل')),
          const SizedBox(height: 12),
          FilledButton(onPressed: _run, child: const Text('نفّذ')),
          const SizedBox(height: 16),
          Text(_result),
        ]),
      ),
    );
  }
}
```

## التشغيل
`flutter create .` داخل المجلد ثم `flutter run`. شاشة واحدة، وحفظ محلي، بلا حزم.''';
    case 'art':
      // l10n:content
      return '''نسخة تجريبية — بلا مفتاح. هذه مخرجات محلية وليست من مزوّد.

# هوية الواجهة: $title

## ثلاث كلمات
هادئ، واضح، عملي.

## لوحة الألوان
- #0B0F14 خلفية
- #141A21 سطح
- #E6EDF3 نص
- #2EA043 تمييز

## الخط
خط عربي واحد بوزنين: ١٦ للنص، و٢٠ للعناوين. أرقام لاتينية للقيم.

## أيقونة ال$kindName
مربّع بزوايا دائرية ٢٢٪، خلفية داكنة، ورمز واحد فقط في الوسط بلا نص.

## قواعد الشاشة
هوامش ١٦، زوايا ١٢، زر أساسي بعرض الشاشة وارتفاع ٤٨، وتباين نص لا يقل عن ٤.٥:١.

## لقطات المتجر
1. الشاشة الرئيسية بمدخلات حقيقية.
2. النتيجة بعد الإدخال.
3. الشاشة الثانية (التفاصيل) بلا بيانات وهمية.

## بصراحة
الأصول الجاهزة والواجهات قوية، والرسم من الصفر ضعيف — وال$kindName لا يحتاج رسمًا أصلًا.''';
    case 'audio':
      // l10n:content
      return '''نسخة تجريبية — بلا مفتاح. هذه مخرجات محلية وليست من مزوّد.

# الصوت: $title

## القرار
${isTool ? 'الأداة لا تحتاج صوتًا. الصمت هو الافتراضي الصحيح، وأي صوت هنا زيادة لا قيمة لها.' : 'التطبيق يحتاج صوتًا واحدًا فقط: تأكيد عند نجاح المهمة، ولا موسيقى في الخلفية.'}

## إن أردت صوتًا اختياريًّا
- نجاح المهمة ← نقرة صاعدة قصيرة ← Kenney Audio (CC0)
- خطأ في الإدخال ← نقرة منخفضة ← Kenney Audio (CC0)

## الاهتزاز
اهتزاز خفيف عند النجاح، ولا اهتزاز عند الخطأ.

## بصراحة
المصادر CC0 مجانية، وأي موسيقى خلفية في $kindName تُغلق من أول أسبوع.''';
    case 'quality':
      // l10n:content
      return '''نسخة تجريبية — بلا مفتاح. هذه مخرجات محلية وليست من مزوّد.

# الإنتاج: $title

## جدول المراحل
| المرحلة | المدة | المخرج |
| --- | --- | --- |
| الشاشة والمهمة | ٢ يوم | الشاشة الرئيسية تعمل |
| الحفظ والتحقق | ٢ يوم | بيانات محفوظة ورسائل خطأ واضحة |
| الهوية والإصدار | ١ يوم | أيقونة ونص متجر |
| فحص وإصلاح | ١ يوم | نسخة قابلة للنشر |

## فحص الجودة (١٢ بند)
1. ال$kindName يفتح بلا انهيار.
2. المهمة تُنجز بثلاث ضغطات كحد أقصى.
3. الإدخال الفارغ يعطي رسالة واضحة لا شاشة بيضاء.
4. البيانات تبقى بعد إغلاق ال$kindName.
5. لا صلاحيات غير مستخدمة في البيان.
6. النص العربي مقروء بلا قطع.
7. الشاشة تعمل على ٦ بوصة و٦.٧ بوصة.
8. لا يوجد زر لا يؤدي إلى شيء.
9. الحالة الفارغة لها نص.
10. العمل بلا شبكة لا يعطّل شيئًا.
11. لا أخطاء في سجل النظام.
12. نسخة موقّعة وجاهزة للرفع.

## نص المتجر
$title — $kindName ينجز مهمة واحدة بسرعة، بلا تعقيد وبلا حساب.

## أفكار للنمو
1. مشاركة النتيجة كصورة من داخل ال$kindName.
2. صفحة واحدة تشرح المهمة في ثلاث خطوات.
3. دعوة أول مئة مستخدم من مجموعة واحدة يخدمها ال$kindName فعلًا.

## بصراحة
جلب التنزيلات والحملات مسؤوليتك أنت، لا الوكيل.''';
  }
  return '';
}
