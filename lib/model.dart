import 'dart:convert';

import 'manifest.dart';
import 'blueprint.dart';
import 'l10n.dart';

/// المزوّدون الخمسة اللي بيشتغل عليهم الاستوديو.
enum ProviderKind { openai, anthropic, gemini, deepseek, custom }

String providerLabel(ProviderKind k) => switch (k) {
      ProviderKind.openai => 'ChatGPT · OpenAI',
      ProviderKind.anthropic => 'Claude · Anthropic',
      ProviderKind.gemini => 'Gemini · Google',
      ProviderKind.deepseek => 'DeepSeek',
      ProviderKind.custom => tr('رابط مخصص'),
    };

/// نص سبب النسخة التجريبية للمستخدم — يقول الجزء الناقص لا عبارة عامة.
String demoReasonText(String reason) => switch (reason) {
      'key' => tr('بلا مفتاح'),
      'base' => tr('بلا عنوان'),
      'model' => tr('بلا موديل'),
      'deleted' => tr('المزوّد المخصص محذوف'),
      _ => tr('بلا مزوّد'),
    };

String providerShort(ProviderKind k) => switch (k) {
      ProviderKind.openai => 'ChatGPT',
      ProviderKind.anthropic => 'Claude',
      ProviderKind.gemini => 'Gemini',
      ProviderKind.deepseek => 'DeepSeek',
      ProviderKind.custom => tr('مخصص'),
    };

String providerDefaultModel(ProviderKind k) => switch (k) {
      ProviderKind.openai => 'gpt-4o-mini',
      ProviderKind.anthropic => 'claude-sonnet-4-5',
      ProviderKind.gemini => 'gemini-2.5-flash',
      ProviderKind.deepseek => 'deepseek-chat',
      ProviderKind.custom => '',
    };

String providerDefaultBase(ProviderKind k) => switch (k) {
      ProviderKind.openai => 'https://api.openai.com/v1',
      ProviderKind.anthropic => 'https://api.anthropic.com/v1',
      ProviderKind.gemini => 'https://generativelanguage.googleapis.com/v1beta',
      ProviderKind.deepseek => 'https://api.deepseek.com/v1',
      ProviderKind.custom => '',
    };

String providerKeyHint(ProviderKind k) => switch (k) {
      ProviderKind.openai => 'sk-...',
      ProviderKind.anthropic => 'sk-ant-...',
      ProviderKind.gemini => 'AIza...',
      ProviderKind.deepseek => 'sk-...',
      ProviderKind.custom => tr('مفتاح الخدمة'),
    };

/// ملاحظة تظهر جنب خانة المفتاح — قبل لصق المفتاح، لا بعده.
String providerFreeNote(ProviderKind k) => switch (k) {
      ProviderKind.gemini =>
        tr('الطبقة المجانية في Gemini تستخدم محتواك لتحسين منتجات Google. إن لم ترغب في ذلك، يلزم مفتاح مدفوع.'),
      _ => '',
    };

/// سقف يومي افتراضي نقترحه — الرقم بيتغيّر عند المزوّد، والتطبيق بيحسب عليه
/// وبيعرض رسالة المزوّد نفسها لو رفض.
int providerDefaultDailyCap(ProviderKind k) => switch (k) {
      ProviderKind.gemini => 200,
      _ => 0,
    };

/// مزوّد جاهز معروف: اسمه وعنوانه وموديله — يُضاف بضغطة بدل كتابة كل حقل.
/// الحقائق هنا من صفحات المزوّدين نفسها (ديسمبر ٢٠٢٦)، والرقم في الملاحظة هو
/// الحد المعلن في وثائق المزوّد، لا وعدًا من التطبيق.
class EndpointPreset {
  final String name;
  final String baseUrl;
  final String model;
  final String note;
  /// سطر يظهر للمستخدم عند اختيار هذا المزوّد، غير وصف السياق.
  final String hint;
  final bool vision;

  const EndpointPreset({
    required this.name,
    required this.baseUrl,
    required this.model,
    required this.note,
    this.hint = '',
    this.vision = false,
  });
}

const List<EndpointPreset> endpointPresets = [
  EndpointPreset(
    name: 'Groq',
    baseUrl: 'https://api.groq.com/openai/v1',
    model: 'openai/gpt-oss-120b',
    // l10n:data
    note: 'مجاني بلا بطاقة. حده الأساسي عدد الرموز في الدقيقة.',
  ),
  EndpointPreset(
    name: 'Cerebras',
    baseUrl: 'https://api.cerebras.ai/v1',
    model: 'gpt-oss-120b',
    // l10n:data
    note: 'سياق ٦٥ ألف رمز. لا طبقة مجانية دائمة: الوصول التجريبي يشترط وسيلة دفع موثّقة، بخلاف Groq. يناسب قسم البرمجة.',
    // l10n:data
    hint: 'يتطلب الوصول التجريبي وسيلة دفع موثّقة.',
  ),
];

/// إعداد مزوّد واحد: المفتاح والموديل والعنوان.
/// مزوّد احتياطي بصيغة OpenAI: يُجرَّب بعد 429 أو انتهاء مهلة المضبوط،
/// ولا يلمس أي مزوّد أو موديل مضبوط عند المستخدم.
class FallbackProvider {
  final String name;
  final String baseUrl;
  final String model;
  final String apiKey;

  /// بعض نقاط النهاية لا تحتاج مفتاحًا (OVH) — تُستعمل بلا مفتاح.
  final bool keyless;

  const FallbackProvider({
    required this.name,
    required this.baseUrl,
    required this.model,
    this.apiKey = '',
    this.keyless = false,
  });

  bool get usable =>
      baseUrl.trim().isNotEmpty &&
      model.trim().isNotEmpty &&
      (keyless || apiKey.trim().isNotEmpty);

  ProviderConfig toConfig() => ProviderConfig(
        kind: ProviderKind.custom,
        apiKey: apiKey.trim(),
        model: model.trim(),
        baseUrl: baseUrl.trim(),
        label: name,
      );

  FallbackProvider withKey(String key) => FallbackProvider(
      name: name, baseUrl: baseUrl, model: model, apiKey: key, keyless: keyless);

  /// عنوان Cloudflare يحمل معرّف الحساب داخل المسار.
  FallbackProvider withAccount(String account) => FallbackProvider(
        name: name,
        baseUrl: account.isEmpty
            ? baseUrl
            : 'https://api.cloudflare.com/client/v4/accounts/$account/ai/v1',
        model: model,
        apiKey: apiKey,
        keyless: keyless,
      );

  /// [includeKey] خطأ عند خروج المشروع من الهاتف (GitHub/تصدير/حافظة):
  /// مفتاح الاحتياطي سرٌّ مكانه الإعدادات، ولا يسافر داخل ملف المشروع أبدًا.
  Map<String, dynamic> toJson({bool includeKey = true}) => {
        'name': name,
        'baseUrl': baseUrl,
        'model': model,
        'key': includeKey ? apiKey : '',
        'keyless': keyless,
      };

  factory FallbackProvider.fromJson(Map<String, dynamic> j) => FallbackProvider(
        name: (j['name'] ?? '') as String,
        baseUrl: (j['baseUrl'] ?? '') as String,
        model: (j['model'] ?? '') as String,
        apiKey: (j['key'] ?? '') as String,
        keyless: (j['keyless'] ?? false) as bool,
      );

  /// OVH: بلا حساب وبلا مفتاح — يعمل فورًا.
  static const ovh = FallbackProvider(
    name: 'OVH AI Endpoints',
    baseUrl: 'https://oai.endpoints.kepler.ai.cloud.ovh.net/v1',
    model: 'Olala-v1.0-mini-7A1B',
    keyless: true,
  );

  /// Cloudflare Workers AI: يحتاج حسابًا ومفتاحًا من صاحبه.
  static const cloudflare = FallbackProvider(
    name: 'Cloudflare Workers AI',
    baseUrl: 'https://api.cloudflare.com/client/v4/accounts/ACCOUNT_ID/ai/v1',
    model: '@cf/openai/gpt-oss-20b',
  );

  /// Z.AI GLM: يحتاج مفتاحًا.
  static const zai = FallbackProvider(
    name: 'Z.AI GLM',
    baseUrl: 'https://api.z.ai/api/paas/v4',
    model: 'glm-4.7-flash',
  );

  static const builtIn = [ovh, cloudflare, zai];
}

class ProviderConfig {
  final ProviderKind kind;
  final String apiKey;
  final String model;
  final String baseUrl;
  final int dailyCap;

  /// اسم بيتعرض للمستخدم — لموديلاته الخاصة.
  final String label;

  /// هل هذا الموديل يقرأ الصور؟ يُسأل عنه صاحبه في الموديلات المضافة،
  /// لأن بعض خدمات صيغة OpenAI تقبل الصور وبعضها ترفضها.
  final bool vision;

  const ProviderConfig({
    required this.kind,
    this.apiKey = '',
    this.model = '',
    this.baseUrl = '',
    this.dailyCap = 0,
    this.label = '',
    this.vision = false,
  });

  String get modelOrDefault =>
      model.trim().isEmpty ? providerDefaultModel(kind) : model.trim();

  String get baseOrDefault {
    final b = baseUrl.trim().isEmpty ? providerDefaultBase(kind) : baseUrl.trim();
    return b.replaceAll(RegExp(r'/+$'), '');
  }

  bool get hasKey => apiKey.trim().isNotEmpty;

  /// جاهز يعني في مفتاح وعنوان — وقتها بنكلّم المزوّد فعلاً.
  bool get ready => hasKey && baseOrDefault.isNotEmpty && modelOrDefault.isNotEmpty;

  /// الشرط الوحيد للأهلية، يستخدمه المحرّك والواجهة معًا:
  /// مفتاح وعنوان وموديل. لا نسخة ثانية من الشرط في أي مكان.
  bool get usable => ready;

  /// الجزء الناقص الذي يمنع الاتصال: 'key' أو 'base' أو 'model' أو ''.
  String get missingPart {
    if (!hasKey) return 'key';
    if (baseOrDefault.isEmpty) return 'base';
    if (modelOrDefault.isEmpty) return 'model';
    return '';
  }

  ProviderConfig copyWith(
          {String? apiKey,
          String? model,
          String? baseUrl,
          int? dailyCap,
          String? label,
          bool? vision}) =>
      ProviderConfig(
        kind: kind,
        apiKey: apiKey ?? this.apiKey,
        model: model ?? this.model,
        baseUrl: baseUrl ?? this.baseUrl,
        dailyCap: dailyCap ?? this.dailyCap,
        label: label ?? this.label,
        vision: vision ?? this.vision,
      );

  /// الاسم اللي بينعرض: اسم موديله إذا حطّه، وإلا اسم المزوّد.
  String get displayName => label.trim().isNotEmpty ? label.trim() : providerShort(kind);

  Map<String, dynamic> toJson() => {
        'key': apiKey,
        'model': model,
        'base': baseUrl,
        'cap': dailyCap,
        'vision': vision,
        'label': label,
      };

  factory ProviderConfig.fromJson(ProviderKind kind, Map<String, dynamic> j) =>
      ProviderConfig(
        kind: kind,
        apiKey: (j['key'] ?? '') as String,
        model: (j['model'] ?? '') as String,
        baseUrl: (j['base'] ?? '') as String,
        dailyCap: (j['cap'] ?? 0) as int,
        vision: j['vision'] == true,
        label: (j['label'] ?? '') as String,
      );
}

/// ترتيب الأقسام ثابت: التصميم، البرمجة، الفن، الصوت، الجودة والإنتاج.
const List<String> departmentOrder = ['design', 'code', 'art', 'audio', 'quality'];

/// نوع المشروع: يغيّر ما يُطلب من الأقسام، ويجعل الفن والصوت اختياريين لغير الألعاب.
enum ProjectType { game, app, tool }

extension ProjectTypeInfo on ProjectType {
  String get labelAr => switch (this) {
        ProjectType.game => tr('لعبة'),
        ProjectType.app => tr('تطبيق'),
        ProjectType.tool => tr('أداة'),
      };
  String get labelEn => switch (this) {
        ProjectType.game => 'Game',
        ProjectType.app => 'App',
        ProjectType.tool => 'Tool',
      };
  /// الوصف اللي يدخل في مطالبة كل قسم.
  String get promptLine => switch (this) {
        ProjectType.game =>
          // l10n:content
          'نوع المشروع: لعبة جوال. الحلقة الأساسية هي اللعب، والفن والصوت جزء من التجربة.',
        ProjectType.app =>
          // l10n:content
          'نوع المشروع: تطبيق جوال. الهدف خدمة وظيفة محددة للمستخدم: شاشات وتدفّق وحفظ بيانات. '
              'لا حلقة لعب ولا مراحل ولا نقاط — أي مخرج فيه لعبة مرفوض.',
        ProjectType.tool =>
          // l10n:content
          'نوع المشروع: أداة جوال. الهدف إنجاز مهمة واحدة بدقة: مدخلات، ومخرجات، وتحقق من الإدخال. '
              'الواجهة عملية لا استعراضية، ولا حلقة لعب ولا مراحل.',
      };
  /// الأقسام التي تعمل لهذا النوع. الخمسة هي هي في كل نوع — التغيير في ما
  /// يُطلب من كل قسم، لا في عدد الأقسام.
  List<String> get defaultDepartments => departmentOrder;
}

/// إعداد GitHub: التوكن واسم المستودع على تلفونه.
/// لا مستودع افتراضي مكتوب في الكود: مستودع العمل يُشتق من مستودع
/// المستخدم نفسه (owner/repo-work)، فلا يُكتب مشروع أحد في مستودع المطوّر.

class GitHubConfig {
  final String token;

  /// مستودع الكود المصدري (عام): التطبيق وسير العمل والإصدارات.
  final String repo; // owner/name

  /// مستودع أعماله (خاص): مشاريعه وألعابه. إذا فضي بينشتق تلقائياً.
  final String workRepo;

  final bool privateRepo;

  const GitHubConfig({
    this.token = '',
    this.repo = '',
    this.workRepo = '',
    this.privateRepo = false,
  });

  /// مستودع العمل الفعلي: اللي كتبه، أو اسم مشتق من مستودع الكود الذي
  /// أدخله هو. بلا مستودع كود لا يوجد مستودع عمل — فارغ، لا مستودع غيره.
  String get workRepoEffective {
    final explicit = workRepo.trim();
    if (explicit.contains('/')) return explicit;
    return derivedWorkRepo;
  }

  /// الاسم المشتق من مستودع الكود. يُستعمل للتحقق من الاسم الصحيح
  /// حين يكون المكتوب في الإعدادات غير موجود على GitHub.
  String get derivedWorkRepo {
    if (owner.isEmpty || name.isEmpty) return '';
    return '$owner/$name-work';
  }

  String get owner {
    final p = repo.trim().split('/');
    return p.length == 2 ? p[0] : '';
  }

  String get name {
    final p = repo.trim().split('/');
    return p.length == 2 ? p[1] : '';
  }

  bool get ready => token.trim().isNotEmpty && owner.isNotEmpty && name.isNotEmpty;

  GitHubConfig copyWith(
          {String? token,
          String? repo,
          String? workRepo,
          bool? privateRepo}) =>
      GitHubConfig(
        token: token ?? this.token,
        repo: repo ?? this.repo,
        workRepo: workRepo ?? this.workRepo,
        privateRepo: privateRepo ?? this.privateRepo,
      );

  Map<String, dynamic> toJson() => {
        'token': token,
        'repo': repo,
        'work': workRepo,
        'private': privateRepo,
      };

  factory GitHubConfig.fromJson(Map<String, dynamic> j) => GitHubConfig(
        workRepo: (j['work'] ?? '') as String,
        token: (j['token'] ?? '') as String,
        repo: (j['repo'] ?? '') as String,
        privateRepo: (j['private'] ?? false) as bool,
      );
}

/// مزوّد أضافه المستخدم بنفسه: أي خدمة بتحكي نفس صيغة OpenAI.
class CustomProvider {
  final String id;
  final String name;
  final String baseUrl;
  final String apiKey;
  final String model;
  final int dailyCap;

  /// هل الخدمة تقرأ الصور؟ يحدّده صاحب المشروع عند الإضافة.
  final bool vision;

  const CustomProvider({
    required this.id,
    required this.name,
    this.baseUrl = '',
    this.apiKey = '',
    this.model = '',
    this.dailyCap = 0,
    this.vision = false,
  });

  bool get ready =>
      apiKey.trim().isNotEmpty && baseUrl.trim().isNotEmpty && model.trim().isNotEmpty;

  CustomProvider copyWith(
          {String? name,
          String? baseUrl,
          String? apiKey,
          String? model,
          int? dailyCap,
          bool? vision}) =>
      CustomProvider(
        id: id,
        name: name ?? this.name,
        baseUrl: baseUrl ?? this.baseUrl,
        apiKey: apiKey ?? this.apiKey,
        model: model ?? this.model,
        dailyCap: dailyCap ?? this.dailyCap,
        vision: vision ?? this.vision,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'base': baseUrl,
        'key': apiKey,
        'model': model,
        'cap': dailyCap,
        'vision': vision,
      };

  factory CustomProvider.fromJson(Map<String, dynamic> j) => CustomProvider(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        baseUrl: (j['base'] ?? '').toString(),
        apiKey: (j['key'] ?? '').toString(),
        model: (j['model'] ?? '').toString(),
        dailyCap: (j['cap'] is int) ? j['cap'] as int : 0,
        vision: j['vision'] == true,
      );
}

/// الموديلات المجانية الثلاثة على Groq — كل واحد له ١٠٠ طلب يوميًّا مستقلّة.
const List<String> groqFreeModels = [
  'openai/gpt-oss-120b',
  'openai/gpt-oss-20b',
  'qwen/qwen3.8-27b',
];

/// موديلات لا يستطيع مفتاح مجاني نداءها (Enterprise) — لا تُعرض ولا تُقترح.
const List<String> enterpriseOnlyModels = [
  'llama-3.3-70b-versatile',
  'llama-3.1-8b-instant',
];

bool isEnterpriseOnlyModel(String id) =>
    enterpriseOnlyModels.contains(id.trim());

/// التوزيع الافتراضي: كل موديل يحمل قدرًا محدودًا، فلا يحمل موديل واحد الأقسام الخمسة.
String defaultGroqModelFor(String deptId) => switch (deptId) {
      'design' => 'openai/gpt-oss-120b',
      'code' => 'openai/gpt-oss-120b',
      'art' => 'openai/gpt-oss-20b',
      'audio' => 'openai/gpt-oss-20b',
      'quality' => 'qwen/qwen3.8-27b',
      _ => 'openai/gpt-oss-20b',
    };

class StudioSettings {
  final Map<ProviderKind, ProviderConfig> providers;
  final Map<String, ProviderKind> assignment;
  final GitHubConfig github;

  /// قراءة الأجوبة بصوت — يحترم اختياره، والافتراضي مفعّل.
  final bool voiceEnabled;

  /// كتم كل الأصوات دفعة وحدة.
  final bool muted;

  /// لغة الواجهة: 'ar' أو 'en'.
  final String language;

  /// موديلات أضافها هو — أي خدمة بصيغة OpenAI.
  final List<CustomProvider> customs;

  /// قسم ← معرّف موديل من موديلاته (إذا اختار).
  final Map<String, String> customAssignment;

  /// مفتاح Cloudflare Workers AI (وسلسلة الاحتياط).
  final String cfToken;

  /// معرّف حساب Cloudflare، أو العنوان الكامل الذي يحتويه.
  final String cfAccount;

  /// مفتاح Z.AI GLM.
  final String zaiKey;

  /// قسم ← موديل Groq الذي يستخدمه. الفارغ = التوزيع الافتراضي.
  final Map<String, String> deptModel;

  StudioSettings({
    required this.providers,
    required this.assignment,
    this.github = const GitHubConfig(),
    this.voiceEnabled = true,
    this.muted = false,
    this.language = 'ar',
    this.customs = const [],
    this.customAssignment = const {},
    this.cfToken = '',
    this.cfAccount = '',
    this.zaiKey = '',
    this.deptModel = const {},
  });

  /// معرّف حساب Cloudflare: يقبل ٣٢ حرفًا سادس عشريًّا أو عنوانًا كاملًا.
  String get cloudflareAccount {
    final raw = cfAccount.trim();
    if (raw.isEmpty) return '';
    final m = RegExp(r'[0-9a-fA-F]{32}').firstMatch(raw);
    return m?.group(0) ?? raw;
  }

  /// مزوّد Groq الجاهز إن كان مضبوطًا عند المستخدم — أول الاحتياط وأقواه مجانًا.
  FallbackProvider? get groqFallback {
    final c = providers[ProviderKind.custom];
    if (c == null || !c.usable) return null;
    final url = c.baseOrDefault.trim();
    if (url.isEmpty) return null;
    return FallbackProvider(
      name: 'Groq',
      baseUrl: url,
      model: c.model.trim(),
      apiKey: c.apiKey.trim(),
    );
  }

  /// سلسلة الاحتياط الجاهزة، بترتيب الأفضل خدمةً لا الأرخص:
  /// Groq ← Cloudflare ← OVH ← Z.AI.
  /// OVH آخر ما يُعتمد عليه لأنه يحدّ بالـIP، وعلى شبكة الجوال المشتركة يردّ
  /// بمهلة انتظار عبثية (١٥ يومًا) فلا يخدم أحدًا.
  List<FallbackProvider> get fallbackChain => [
        if (groqFallback != null) groqFallback!,
        FallbackProvider.cloudflare
            .withKey(cfToken.trim())
            .withAccount(cloudflareAccount),
        FallbackProvider.ovh,
        FallbackProvider.zai.withKey(zaiKey.trim()),
      ];

  /// كل سرٍّ مضبوط عند المستخدم، لإخفائه من أي رسالة خطأ أو سجل معروض:
  /// مفاتيح المزوّدين والمخصصات والاحتياطي (Cloudflare/Z.AI) وتوكن GitHub.
  List<String> get allSecrets => [
        for (final c in providers.values) c.apiKey,
        for (final c in customs) c.apiKey,
        cfToken,
        zaiKey,
        github.token,
      ];

  factory StudioSettings.defaults() => StudioSettings(
        providers: {
          for (final k in ProviderKind.values) k: ProviderConfig(kind: k),
        },
        assignment: {
          'design': ProviderKind.openai,
          'code': ProviderKind.anthropic,
          'art': ProviderKind.gemini,
          'audio': ProviderKind.deepseek,
          'quality': ProviderKind.custom,
        },
      );

  /// الموديل الفعلي للقسم: ما اختاره هو، وإلا التوزيع الافتراضي على موديلات
  /// Groq المجانية — وكل موديل يحمل حصته اليومية وحدها.
  String modelFor(String deptId, String written, String baseUrl) {
    final chosen = (deptModel[deptId] ?? '').trim();
    if (chosen.isNotEmpty) return chosen;
    final base = baseUrl.toLowerCase();
    if (base.contains('api.groq.com')) return defaultGroqModelFor(deptId);
    return written;
  }

  /// المزوّد الفعلي للقسم: موديله الخاص إذا اختار واحد، وإلا المزوّد المحدد.
  ProviderConfig providerFor(String deptId) {
    final customId = customAssignment[deptId];
    if (customId != null && customId.isNotEmpty) {
      for (final c in customs) {
        if (c.id == customId) {
          return ProviderConfig(
            kind: ProviderKind.custom,
            apiKey: c.apiKey,
            model: modelFor(deptId, c.model, c.baseUrl),
            baseUrl: c.baseUrl,
            dailyCap: c.dailyCap,
            label: c.name,
            vision: c.vision,
          );
        }
      }
    }
    return providers[assignment[deptId] ?? ProviderKind.openai] ??
        ProviderConfig(kind: ProviderKind.openai);
  }

  /// لماذا سيعمل هذا القسم بنسخة تجريبية؟ '' يعني المزوّد صالح.
  /// 'deleted' = القسم موجّه إلى مزوّد مخصص لم يعد موجودًا.
  String demoReasonFor(String deptId) {
    final id = customAssignment[deptId];
    if (id != null && id.isNotEmpty && customById(id) == null) return 'deleted';
    return providerFor(deptId).missingPart;
  }

  CustomProvider? customById(String id) {
    for (final c in customs) {
      if (c.id == id) return c;
    }
    return null;
  }

  StudioSettings withCustom(CustomProvider c) => copyWith(
        customs: [
          for (final old in customs)
            if (old.id != c.id) old,
          c,
        ],
      );

  StudioSettings withoutCustom(String id) => copyWith(
        customs: [for (final c in customs) if (c.id != id) c],
        customAssignment: {
          for (final e in customAssignment.entries)
            if (e.value != id) e.key: e.value,
        },
      );

  StudioSettings assignCustom(String deptId, String customId) => copyWith(
        customAssignment: {...customAssignment, deptId: customId},
      );

  StudioSettings copyWith({
    Map<ProviderKind, ProviderConfig>? providers,
    Map<String, ProviderKind>? assignment,
    GitHubConfig? github,
    bool? voiceEnabled,
    bool? muted,
    String? language,
    List<CustomProvider>? customs,
    Map<String, String>? customAssignment,
    String? cfToken,
    String? cfAccount,
    String? zaiKey,
    Map<String, String>? deptModel,
  }) =>
      StudioSettings(
        providers: providers ?? this.providers,
        assignment: assignment ?? this.assignment,
        github: github ?? this.github,
        voiceEnabled: voiceEnabled ?? this.voiceEnabled,
        muted: muted ?? this.muted,
        language: language ?? this.language,
        customs: customs ?? this.customs,
        customAssignment: customAssignment ?? this.customAssignment,
        cfToken: cfToken ?? this.cfToken,
        cfAccount: cfAccount ?? this.cfAccount,
        zaiKey: zaiKey ?? this.zaiKey,
        deptModel: deptModel ?? this.deptModel,
      );

  Map<String, dynamic> toJson() => {
        'providers': {
          for (final e in providers.entries) e.key.name: e.value.toJson(),
        },
        'assignment': {
          for (final e in assignment.entries) e.key: e.value.name,
        },
        'github': github.toJson(),
        'voice': voiceEnabled,
        'muted': muted,
        'lang': language,
        'customs': [for (final c in customs) c.toJson()],
        'customAssign': customAssignment,
        // مفاتيح الاحتياطي ونماذج الأقسام: كانت تُقرأ عند التحميل ولا
        // تُكتب عند الحفظ، فتضيع Cloudflare وZ.AI عند كل إعادة فتح.
        'cfToken': cfToken,
        'cfAccount': cfAccount,
        'zaiKey': zaiKey,
        'deptModel': deptModel,
      };

  factory StudioSettings.fromJson(Map<String, dynamic> j) {
    final base = StudioSettings.defaults();
    final pj = (j['providers'] as Map?) ?? {};
    final aj = (j['assignment'] as Map?) ?? {};
    final providers = <ProviderKind, ProviderConfig>{};
    for (final k in ProviderKind.values) {
      final raw = pj[k.name];
      providers[k] = raw is Map
          ? ProviderConfig.fromJson(k, Map<String, dynamic>.from(raw))
          : base.providers[k]!;
    }
    final assignment = Map<String, ProviderKind>.from(base.assignment);
    for (final d in departmentOrder) {
      final name = aj[d];
      if (name is String) {
        final match = ProviderKind.values.where((k) => k.name == name);
        if (match.isNotEmpty) assignment[d] = match.first;
      }
    }
    final gh = j['github'];
    return StudioSettings(
      providers: providers,
      assignment: assignment,
      github: gh is Map
          ? GitHubConfig.fromJson(Map<String, dynamic>.from(gh))
          : const GitHubConfig(),
      voiceEnabled: (j['voice'] is bool) ? j['voice'] as bool : true,
      muted: (j['muted'] is bool) ? j['muted'] as bool : false,
      language: (j['lang'] is String && (j['lang'] as String).isNotEmpty)
          ? j['lang'] as String
          : 'ar',
      customs: [
        for (final raw in (j['customs'] as List? ?? const []))
          if (raw is Map) CustomProvider.fromJson(Map<String, dynamic>.from(raw)),
      ],
      customAssignment: {
        for (final e in ((j['customAssign'] ?? const {}) as Map).entries)
          e.key.toString(): e.value.toString(),
      },
      cfToken: (j['cfToken'] ?? '') as String,
      cfAccount: (j['cfAccount'] ?? '') as String,
      zaiKey: (j['zaiKey'] ?? '') as String,
      deptModel: {
        for (final e in ((j['deptModel'] ?? const {}) as Map).entries)
          e.key.toString(): e.value.toString(),
      },
    );
  }
}

/// عدّاد الطلبات اليومي لكل مزوّد — أساس «الكم المتبقي» اللي التطبيق يعرفه.
class UsageEntry {
  final String day;
  final int calls;
  final String lastError;

  /// ما أعلنه المزوّد نفسه في آخر رد: كم طلبًا بقي، وكم رمزًا بقي.
  /// null يعني «المزوّد لم يقل» — ولا يُستنتج من سقف المستخدم.
  final int? remainingRequests;
  final int? remainingTokens;

  const UsageEntry({
    this.day = '',
    this.calls = 0,
    this.lastError = '',
    this.remainingRequests,
    this.remainingTokens,
  });

  UsageEntry copyWith({
    String? day,
    int? calls,
    String? lastError,
    int? remainingRequests,
    int? remainingTokens,
  }) =>
      UsageEntry(
        day: day ?? this.day,
        calls: calls ?? this.calls,
        lastError: lastError ?? this.lastError,
        remainingRequests: remainingRequests ?? this.remainingRequests,
        remainingTokens: remainingTokens ?? this.remainingTokens,
      );

  Map<String, dynamic> toJson() => {
        'day': day,
        'calls': calls,
        'error': lastError,
        'remainingRequests': remainingRequests,
        'remainingTokens': remainingTokens,
      };

  factory UsageEntry.fromJson(Map<String, dynamic> j) => UsageEntry(
        day: (j['day'] ?? '') as String,
        calls: (j['calls'] ?? 0) as int,
        lastError: (j['error'] ?? '') as String,
        remainingRequests: (j['remainingRequests'] as num?)?.toInt(),
        remainingTokens: (j['remainingTokens'] as num?)?.toInt(),
      );
}

String todayKey([DateTime? now]) {
  final d = now ?? DateTime.now();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

enum StageStatus { pending, running, done, failed }

String stageStatusLabel(StageStatus s) => switch (s) {
      StageStatus.pending => tr('بالانتظار'),
      StageStatus.running => tr('قيد التشغيل'),
      StageStatus.done => tr('انتهى'),
      StageStatus.failed => tr('متوقّف'),
    };

class StageRun {
  final String deptId;
  final StageStatus status;
  final String output;
  final String error;

  /// النص الأصلي من المزوّد — بينعرض تحت الرسالة العربية.
  final String errorRaw;
  final String providerName;
  final bool demo;
  final int ms;

  /// كم مرة احتاج المزوّد ليكمل رده: ١ يعني رد كامل من أول مرة.
  final int passes;

  /// اسم المزوّد الاحتياطي إن أنقذ هذا القسم — يُعرض «تم على …» صراحةً.
  final String fallbackBy;

  const StageRun({
    required this.deptId,
    this.status = StageStatus.pending,
    this.output = '',
    this.error = '',
    this.errorRaw = '',
    this.providerName = '',
    this.demo = false,
    this.ms = 0,
    this.passes = 1,
    this.fallbackBy = '',
  });

  StageRun copyWith({
    StageStatus? status,
    String? output,
    String? error,
    String? providerName,
    bool? demo,
    int? ms,
    int? passes,
    String? fallbackBy,
  }) =>
      StageRun(
        deptId: deptId,
        status: status ?? this.status,
        output: output ?? this.output,
        error: error ?? this.error,
        errorRaw: errorRaw ?? this.errorRaw,
        providerName: providerName ?? this.providerName,
        demo: demo ?? this.demo,
        ms: ms ?? this.ms,
        passes: passes ?? this.passes,
        fallbackBy: fallbackBy ?? this.fallbackBy,
      );

  Map<String, dynamic> toJson() => {
        'dept': deptId,
        'status': status.name,
        'output': output,
        'error': error,
        'errorRaw': errorRaw,
        'provider': providerName,
        'demo': demo,
        'ms': ms,
        'passes': passes,
        'fallbackBy': fallbackBy,
      };

  factory StageRun.fromJson(Map<String, dynamic> j) => StageRun(
        deptId: (j['dept'] ?? '') as String,
        status: StageStatus.values.firstWhere(
          (s) => s.name == j['status'],
          orElse: () => StageStatus.pending,
        ),
        output: (j['output'] ?? '') as String,
        error: (j['error'] ?? '') as String,
        errorRaw: (j['errorRaw'] ?? '') as String,
        providerName: (j['provider'] ?? '') as String,
        demo: (j['demo'] ?? false) as bool,
        passes: (j['passes'] ?? 1) as int,
        ms: (j['ms'] ?? 0) as int,
        fallbackBy: (j['fallbackBy'] ?? '') as String,
      );
}

/// جولة مراجعة: الجودة بتقرأ شغل كل الأقسام، وكل قسم بيعدّل على ملاحظاته هو بس.
class ReviewRound {
  final int n;
  final DateTime at;
  final Map<String, String> notes; // deptId -> ملاحظات موجهة له
  final Map<String, String> before;
  final Map<String, String> after;

  ReviewRound({
    required this.n,
    required this.at,
    required this.notes,
    required this.before,
    required this.after,
  });

  String get label {
    final hh = at.hour.toString().padLeft(2, '0');
    final mm = at.minute.toString().padLeft(2, '0');
    return tr('مراجعة $n · $hh:$mm');
  }

  Map<String, dynamic> toJson() => {
        'n': n,
        'at': at.toIso8601String(),
        'notes': notes,
        'before': before,
        'after': after,
      };

  factory ReviewRound.fromJson(Map<String, dynamic> j) => ReviewRound(
        n: (j['n'] ?? 0) as int,
        at: DateTime.tryParse((j['at'] ?? '') as String) ??
            DateTime.fromMillisecondsSinceEpoch(0),
        notes: {
          for (final e in ((j['notes'] ?? const {}) as Map).entries)
            e.key.toString(): e.value.toString(),
        },
        before: {
          for (final e in ((j['before'] ?? const {}) as Map).entries)
            e.key.toString(): e.value.toString(),
        },
        after: {
          for (final e in ((j['after'] ?? const {}) as Map).entries)
            e.key.toString(): e.value.toString(),
        },
      );
}

/// ملف رفعه صاحب المشروع من جواله، مربوط بقسم معيّن (أو مشترك).
class DeptFile {
  final String id;
  final String deptId; // معرّف القسم، أو 'shared' للمشترك
  final String name;
  final String kind; // image | audio | text | zip | other
  final String path; // مكانه داخل مجلد التطبيق
  final int bytes;
  final String text; // النص المستخرج من الملفات النصية والزيب

  const DeptFile({
    required this.id,
    required this.deptId,
    required this.name,
    required this.kind,
    required this.path,
    required this.bytes,
    this.text = '',
  });

  bool get isImage => kind == 'image';
  bool get isAudio => kind == 'audio';

  String get sizeLabel {
    if (bytes < 1024) return tr('$bytes بايت');
    if (bytes < 1024 * 1024) return tr('${(bytes / 1024).toStringAsFixed(0)} ك.ب');
    return tr('${(bytes / (1024 * 1024)).toStringAsFixed(1)} م.ب');
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'dept': deptId,
        'name': name,
        'kind': kind,
        'path': path,
        'bytes': bytes,
        'text': text,
      };

  factory DeptFile.fromJson(Map<String, dynamic> j) => DeptFile(
        id: (j['id'] ?? '') as String,
        deptId: (j['dept'] ?? '') as String,
        name: (j['name'] ?? '') as String,
        kind: (j['kind'] ?? 'other') as String,
        path: (j['path'] ?? '') as String,
        bytes: (j['bytes'] ?? 0) as int,
        text: (j['text'] ?? '') as String,
      );
}

/// نسخة محفوظة من المشروع — كل إعادة بناء تُحفظ ليرجع إلى أي واحدة.
class ProjectVersion {
  final int n;
  final DateTime at;
  final String trigger; // 'all' لإعادة بناء كاملة، أو معرّف القسم
  final Map<String, String> outputs;
  final Map<String, String> directions;

  ProjectVersion({
    required this.n,
    required this.at,
    required this.trigger,
    required this.outputs,
    required this.directions,
  });

  String get label {
    final who = trigger == 'all' ? tr('إعادة بناء كاملة') : tr('قسم ${trigger}');
    final hh = at.hour.toString().padLeft(2, '0');
    final mm = at.minute.toString().padLeft(2, '0');
    return tr('نسخة $n · $who · $hh:$mm');
  }

  Map<String, dynamic> toJson() => {
        'n': n,
        'at': at.toIso8601String(),
        'trigger': trigger,
        'outputs': outputs,
        'directions': directions,
      };

  factory ProjectVersion.fromJson(Map<String, dynamic> j) => ProjectVersion(
        n: (j['n'] ?? 0) as int,
        at: DateTime.tryParse((j['at'] ?? '') as String) ??
            DateTime.fromMillisecondsSinceEpoch(0),
        trigger: (j['trigger'] ?? 'all') as String,
        outputs: {
          for (final e in ((j['outputs'] ?? const {}) as Map).entries)
            e.key.toString(): e.value.toString(),
        },
        directions: {
          for (final e in ((j['directions'] ?? const {}) as Map).entries)
            e.key.toString(): e.value.toString(),
        },
      );
}

/// حروف عربية — أساس اختيار لغة الواجهة تلقائيًا.
bool hasArabicLetters(String s) =>
    s.runes.any((r) => r >= 0x0600 && r <= 0x06FF);

/// مفتاح مشروع من عنوانه ومعرّفه — كما كان قبل تثبيت المفتاح.
String slugFromTitle(String title, String id) {
  final cleaned = title
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  if (cleaned.length >= 2) {
    return cleaned.substring(0, cleaned.length > 40 ? 40 : cleaned.length);
  }
  final tail = id.length >= 6 ? id.substring(id.length - 6) : id;
  return 'game-$tail';
}

/// مفتاح مشروع جديد: الاسم + ذيل من معرّفه، فمشروعان بنفس الاسم ما
/// بيتصادموا على مجلد ولا وسم ولا إصدار.
String uniqueSlug(String title, String id) {
  final base = slugFromTitle(title, id);
  final tail = id.length >= 6 ? id.substring(id.length - 6) : id;
  return base.endsWith(tail) ? base : '$base-$tail';
}

class Project {
  final String id;
  final String title;
  final String idea;
  final ProjectType type;
  final DateTime createdAt;
  final List<StageRun> stages;

  /// توجيه صاحب المشروع لكل قسم — يُحفظ وينتقل مع كل إعادة بناء.
  final Map<String, String> directions;

  /// آخر النسخ المحفوظة، الأحدث بالآخر.
  final List<ProjectVersion> versions;

  /// ملفات الأقسام + الملفات المشتركة (ورقة الأسلوب والصورة المرجعية).
  final List<DeptFile> files;

  /// ورقة الأسلوب المشترك — يصل إلى كل قسم يُنتج واجهات.
  final String styleSheet;

  /// جولات المراجعة، الأحدث بالآخر (بنسيح آخر ٥).
  final List<ReviewRound> reviews;

  /// البيان المشترك: خانات ثابتة كل قسم بيقرأ ويكتب فيها.
  final ProjectManifest manifest;

  /// مفتاح المشروع في المستودع: اسم المجلد والوسم. يُثبَّت أول مرة ولا يتبع
  /// تغيير العنوان، ومشروعان بنفس الاسم بياخذوا مفتاحين مختلفين.
  /// الفارغ = مشروع قديم، فيُشتق من عنوانه ومعرّفه كما كان.
  final String slug;

  /// المخطط المعتمد للشكل: يُولَّد مرة، يُعرض، يُعتمد، ثم تبني عليه كل شاشة.
  final Blueprint? blueprint;

  /// هل اعتمد صاحب المشروع المخطط؟ لا كود قبل الاعتماد.
  final bool blueprintApproved;

  /// سلسلة الاحتياط المضبوطة لهذا المشروع. الفارغة = السلسلة الافتراضية.
  final List<FallbackProvider> fallbacks;

  /// مفتاح تشغيل الاحتياط لهذا المشروع. مطفأ = لا احتياط إطلاقًا.
  final bool fallbackOn;

  /// لغة المشروع الواحدة: 'ar' أو 'en' — مصدر الحقيقة لكل مخرجات الأقسام.
  /// الفارغ = مشروع قديم قِبل هذا الحقل، فتُشتق لغته من نص الطلب مرة واحدة.
  final String lang;

  /// لغة واجهة التطبيق الناتج: 'auto' (تتبع لغة المشروع) أو 'ar' أو 'en'.
  final String uiLang;

  Project({
    required this.id,
    required this.title,
    required this.idea,
    this.type = ProjectType.game,
    required this.createdAt,
    required this.stages,
    this.directions = const {},
    this.versions = const [],
    this.files = const [],
    this.styleSheet = '',
    this.reviews = const [],
    this.manifest = const ProjectManifest(),
    this.slug = '',
    this.lang = '',
    this.uiLang = 'auto',
    this.fallbacks = const [],
    this.fallbackOn = true,
    this.blueprint,
    this.blueprintApproved = false,
  });

  Project withBlueprint(Blueprint b, {bool approved = false}) => _copy(
      blueprint: b, blueprintApproved: approved);

  Project withBlueprintApproved(bool v) => _copy(blueprintApproved: v);

  Project _copy({
    Blueprint? blueprint,
    bool? blueprintApproved,
  }) =>
      Project(
        id: id,
        title: title,
        idea: idea,
        type: type,
        createdAt: createdAt,
        stages: stages,
        directions: directions,
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
        manifest: manifest,
        slug: slug,
        lang: lang,
        uiLang: uiLang,
        fallbacks: fallbacks,
        fallbackOn: fallbackOn,
        blueprint: blueprint ?? this.blueprint,
        blueprintApproved: blueprintApproved ?? this.blueprintApproved,
      );

  /// السلسلة الفعلية: ما ضبطه صاحب المشروع، وإلا الافتراضية.
  List<FallbackProvider> get fallbackChain =>
      fallbacks.isEmpty ? FallbackProvider.builtIn : fallbacks;

  /// المزوّدون الاحتياطيون الجاهزون فعلًا (منهم من يحتاج مفتاحًا).
  List<FallbackProvider> get usableFallbacks =>
      fallbackOn ? fallbackChain.where((f) => f.usable).toList() : const [];

  Project withFallbackOn(bool on) => Project(
        id: id,
        title: title,
        idea: idea,
        type: type,
        createdAt: createdAt,
        blueprint: blueprint,
        blueprintApproved: blueprintApproved,
        stages: stages,
        directions: directions,
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
        manifest: manifest,
        slug: slug,
        lang: lang,
        uiLang: uiLang,
        fallbacks: fallbacks,
        fallbackOn: on,
      );

  /// لغة المشروع الفعلية: المحفوظة، وإلا اشتقاق مرة واحدة من نص الطلب
  /// (للمشاريع القديمة فقط). بعدها لا تُستنتج لغة داخل أي قسم.
  String get outputLang =>
      lang.isNotEmpty ? lang : (hasArabicLetters('$title $idea') ? 'ar' : 'en');

  bool get isArabicOutput => outputLang == 'ar';

  /// تبديل لغة المشروع الواحدة.
  Project withLang(String code) => Project(
        id: id,
        title: title,
        idea: idea,
        type: type,
        createdAt: createdAt,
        stages: stages,
        directions: directions,
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
        manifest: manifest,
        slug: slug,
        lang: code,
        uiLang: uiLang,
        fallbacks: fallbacks,
        fallbackOn: fallbackOn,
        blueprint: blueprint,
        blueprintApproved: blueprintApproved,
      );

  /// المفتاح الفعلي: المثبّت إن وُجد، وإلا اشتقاق قديم من العنوان والمعرّف.
  /// يُنظَّف دائمًا قبل الاستخدام: المفتاح بيدخل مسارًا واسم ملف في سير البناء،
  /// فلا يقبل إلا حروفًا صغيرة وأرقامًا و«-» و«_» و«.».
  String get repoSlug {
    final raw = slug.isNotEmpty ? slug : slugFromTitle(title, id);
    final clean = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9._-]+'), '-')
        .replaceAll(RegExp(r'^[^a-z0-9]+|[^a-z0-9]+$'), '');
    if (clean.length >= 2) return clean;
    return slugFromTitle('', id);
  }

  /// هل واجهة التطبيق الناتج عربية؟ 'auto' بتقرأ نص الفكرة والعنوان.
  bool get arabicUi {
    if (uiLang == 'ar') return true;
    if (uiLang == 'en') return false;
    return isArabicOutput;
  }

  /// لغة واجهة التطبيق كما تُكتب في الطلب.
  String get uiLangCode => arabicUi ? 'ar' : 'en';

  factory Project.create(String title, String idea,
      {ProjectType type = ProjectType.game, String? lang}) {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    return Project(
      id: id,
      title: title.trim(),
      idea: idea.trim(),
      type: type,
      createdAt: DateTime.now(),
      stages: [for (final d in departmentOrder) StageRun(deptId: d)],
      slug: uniqueSlug(title.trim(), id),
      // لغة المشروع من فكرته وعنوانه أولاً، لا من لغة الاستوديو وحدها:
      // فكرة عربية في استوديو إنجليزي تخرج عربية، والعكس. لغة الاستوديو
      // احتياط فقط إن خلت الفكرة من حروف. وتُحفظ مع المشروع بعدها.
      lang: lang ??
          (hasArabicLetters('$title $idea')
              ? 'ar'
              : RegExp(r'[A-Za-z]').hasMatch('$title $idea')
                  ? 'en'
                  : (isEnglish ? 'en' : 'ar')),
    );
  }

  /// تغيير لغة واجهة التطبيق الناتج.
  Project withUiLang(String lang2) => Project(
        type: type,
        id: id,
        title: title,
        idea: idea,
        createdAt: createdAt,
        blueprint: blueprint,
        blueprintApproved: blueprintApproved,
        stages: stages,
        directions: directions,
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
        manifest: manifest,
        slug: slug,
        lang: lang,
        uiLang: lang2,
      );

  Project withType(ProjectType t) => Project(
        id: id,
        title: title,
        idea: idea,
        type: t,
        createdAt: createdAt,
        blueprint: blueprint,
        blueprintApproved: blueprintApproved,
        stages: stages,
        directions: directions,
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
        manifest: manifest,
        slug: slug,
        lang: lang,
      uiLang: uiLang,
      fallbacks: fallbacks,
      fallbackOn: fallbackOn,
      );

  int get doneCount => stages.where((s) => s.status == StageStatus.done).length;

  bool get finished => doneCount == stages.length;

  Project withStage(StageRun run) => Project(
        type: type,
        id: id,
        title: title,
        idea: idea,
        slug: slug,
        lang: lang,
      uiLang: uiLang,
      fallbacks: fallbacks,
      fallbackOn: fallbackOn,
        createdAt: createdAt,
        blueprint: blueprint,
        blueprintApproved: blueprintApproved,
        stages: [
          for (final s in stages) s.deptId == run.deptId ? run : s,
        ],
        directions: directions,
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
      manifest: manifest,
      );

  String directionFor(String deptId) => directions[deptId] ?? '';

  List<DeptFile> filesFor(String deptId) => [
        for (final f in files)
          if (f.deptId == deptId || f.deptId == 'shared') f,
      ];

  List<DeptFile> filesOwnedBy(String deptId) =>
      [for (final f in files) if (f.deptId == deptId) f];

  Project withFile(DeptFile f) => Project(
        type: type,
        id: id,
        title: title,
        idea: idea,
        slug: slug,
        lang: lang,
      uiLang: uiLang,
      fallbacks: fallbacks,
      fallbackOn: fallbackOn,
        createdAt: createdAt,
        blueprint: blueprint,
        blueprintApproved: blueprintApproved,
        stages: stages,
        directions: directions,
        versions: versions,
        files: [...files, f],
        styleSheet: styleSheet,
        reviews: reviews,
      manifest: manifest,
      );

  Project withoutFile(String fileId) => Project(
        type: type,
        id: id,
        title: title,
        idea: idea,
        slug: slug,
        lang: lang,
      uiLang: uiLang,
      fallbacks: fallbacks,
      fallbackOn: fallbackOn,
        createdAt: createdAt,
        blueprint: blueprint,
        blueprintApproved: blueprintApproved,
        stages: stages,
        directions: directions,
        versions: versions,
        files: [for (final f in files) if (f.id != fileId) f],
        styleSheet: styleSheet,
        reviews: reviews,
      manifest: manifest,
      );

  Project withManifest(ProjectManifest m) => Project(
        type: type,
        id: id,
        title: title,
        idea: idea,
        slug: slug,
        lang: lang,
      uiLang: uiLang,
      fallbacks: fallbacks,
      fallbackOn: fallbackOn,
        createdAt: createdAt,
        blueprint: blueprint,
        blueprintApproved: blueprintApproved,
        stages: stages,
        directions: directions,
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
        manifest: m,
      );

  Project withReview(ReviewRound r) {
    final list = [...reviews, r];
    return Project(
      type: type,
      id: id,
      title: title,
      idea: idea,
      slug: slug,
      lang: lang,
      uiLang: uiLang,
      fallbacks: fallbacks,
      fallbackOn: fallbackOn,
      createdAt: createdAt,
      blueprint: blueprint,
      blueprintApproved: blueprintApproved,
      stages: stages,
      directions: directions,
      versions: versions,
      files: files,
      styleSheet: styleSheet,
      reviews: list.length > 5 ? list.sublist(list.length - 5) : list,
    );
  }

  Project withStyleSheet(String text) => Project(
        type: type,
        id: id,
        title: title,
        idea: idea,
        slug: slug,
        lang: lang,
      uiLang: uiLang,
      fallbacks: fallbacks,
      fallbackOn: fallbackOn,
        createdAt: createdAt,
        blueprint: blueprint,
        blueprintApproved: blueprintApproved,
        stages: stages,
        directions: directions,
        versions: versions,
        files: files,
        styleSheet: text,
      );

  Project withDirection(String deptId, String text) => Project(
        type: type,
        id: id,
        title: title,
        idea: idea,
        slug: slug,
        lang: lang,
      uiLang: uiLang,
      fallbacks: fallbacks,
      fallbackOn: fallbackOn,
        createdAt: createdAt,
        blueprint: blueprint,
        blueprintApproved: blueprintApproved,
        stages: stages,
        directions: {...directions, deptId: text},
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
      manifest: manifest,
      );

  /// لقطة من الحالة الحالية قبل ما نلمسها.
  ProjectVersion snapshot(String trigger) => ProjectVersion(
        n: versions.length + 1,
        at: DateTime.now(),
        trigger: trigger,
        outputs: {
          for (final s in stages)
            if (s.status == StageStatus.done && s.output.trim().isNotEmpty)
              s.deptId: s.output,
        },
        directions: {...directions},
      );

  Project withVersion(ProjectVersion v) {
    final list = [...versions, v];
    return Project(
      type: type,
      id: id,
      title: title,
      idea: idea,
      slug: slug,
      lang: lang,
      uiLang: uiLang,
      fallbacks: fallbacks,
      fallbackOn: fallbackOn,
      createdAt: createdAt,
      blueprint: blueprint,
      blueprintApproved: blueprintApproved,
      stages: stages,
      directions: directions,
      versions: list.length > 20 ? list.sublist(list.length - 20) : list,
      files: files,
      styleSheet: styleSheet,
      reviews: reviews,
      manifest: manifest,
    );
  }

  /// السابق لنسخة محفوظة: مخرجاتها بترجع، وأي قسم ما كان منجز فيها يرجع فارغًا.
  Project restore(ProjectVersion v) => Project(
        type: type,
        id: id,
        title: title,
        idea: idea,
        slug: slug,
        lang: lang,
      uiLang: uiLang,
      fallbacks: fallbacks,
      fallbackOn: fallbackOn,
        createdAt: createdAt,
        blueprint: blueprint,
        blueprintApproved: blueprintApproved,
        directions: {...directions, ...v.directions},
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
      manifest: manifest,
        stages: [
          for (final s in stages)
            (v.outputs[s.deptId] ?? '').isEmpty
                ? StageRun(deptId: s.deptId)
                : StageRun(
                    deptId: s.deptId,
                    status: StageStatus.done,
                    output: v.outputs[s.deptId]!,
                    providerName: s.providerName,
                    ms: s.ms,
                  ),
        ],
      );

  /// ياسترجاع المشروع لكل الأقسام بالانتظار وبيمسح المخرجات.
  Project cleared() => Project(
        type: type,
        id: id,
        title: title,
        idea: idea,
        slug: slug,
        lang: lang,
      uiLang: uiLang,
      fallbacks: fallbacks,
      fallbackOn: fallbackOn,
        createdAt: createdAt,
        blueprint: blueprint,
        blueprintApproved: blueprintApproved,
        stages: [for (final s in stages) StageRun(deptId: s.deptId)],
        directions: directions,
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
      manifest: manifest,
      );

  /// [includeSecrets] خطأ لأي نسخة تخرج من الهاتف: مفاتيح الاحتياطي
  /// تُصفَّر، فلا تصل GitHub ولا الحافظة ولا ملف التصدير.
  Map<String, dynamic> toJson({bool includeSecrets = true}) => {
        'id': id,
        'title': title,
        'idea': idea,
        'type': type.name,
        'created': createdAt.toIso8601String(),
        'stages': [for (final s in stages) s.toJson()],
        'directions': directions,
        'versions': [for (final v in versions) v.toJson()],
        'files': [for (final f in files) f.toJson()],
        'styleSheet': styleSheet,
        'reviews': [for (final r in reviews) r.toJson()],
        'manifest': manifest.toJson(),
        'slug': slug,
        'lang': lang,
        'uiLang': uiLang,
        'fallbacks': [
          for (final f in fallbacks) f.toJson(includeKey: includeSecrets)
        ],
        'fallbackOn': fallbackOn,
        'blueprint': blueprint?.toJson(),
        'blueprintApproved': blueprintApproved,
      };

  factory Project.fromJson(Map<String, dynamic> j) => Project(
        id: (j['id'] ?? '') as String,
        title: (j['title'] ?? '') as String,
        idea: (j['idea'] ?? '') as String,
        type: ProjectType.values.firstWhere(
          (t) => t.name == (j['type'] ?? 'game'),
          orElse: () => ProjectType.game,
        ),
        createdAt: DateTime.tryParse((j['created'] ?? '') as String) ??
            DateTime.fromMillisecondsSinceEpoch(0),
        stages: [
          for (final raw in (j['stages'] as List? ?? const []))
            if (raw is Map) StageRun.fromJson(Map<String, dynamic>.from(raw)),
        ],
        directions: {
          for (final e in ((j['directions'] ?? const {}) as Map).entries)
            e.key.toString(): e.value.toString(),
        },
        versions: [
          for (final raw in (j['versions'] as List? ?? const []))
            if (raw is Map)
              ProjectVersion.fromJson(Map<String, dynamic>.from(raw)),
        ],
        files: [
          for (final raw in (j['files'] as List? ?? const []))
            if (raw is Map) DeptFile.fromJson(Map<String, dynamic>.from(raw)),
        ],
        styleSheet: (j['styleSheet'] ?? '') as String,
        reviews: [
          for (final raw in (j['reviews'] as List? ?? const []))
            if (raw is Map)
              ReviewRound.fromJson(Map<String, dynamic>.from(raw)),
        ],
        manifest: (j['manifest'] is Map)
            ? ProjectManifest.fromJson(
                Map<String, dynamic>.from(j['manifest'] as Map))
            : const ProjectManifest(),
        slug: (j['slug'] ?? '') as String,
        lang: (j['lang'] ?? '') as String,
        uiLang: (j['uiLang'] ?? 'auto') as String,
        fallbacks: [
          for (final e in ((j['fallbacks'] ?? const []) as List))
            if (e is Map) FallbackProvider.fromJson(Map<String, dynamic>.from(e)),
        ],
        fallbackOn: (j['fallbackOn'] ?? true) as bool,
        blueprint: (j['blueprint'] is Map)
            ? Blueprint.fromJson(Map<String, dynamic>.from(j['blueprint'] as Map))
            : null,
        blueprintApproved: (j['blueprintApproved'] ?? false) as bool,
      );

  /// الصيغة الخارجية الوحيدة للمشروع (GitHub/تصدير/حافظة): بلا أسرار.
  /// الحفظ المحلي وحده يستعمل toJson الكاملة داخل الهاتف.
  String encode() => jsonEncode(toJson(includeSecrets: false));

  /// الاستيراد/الاسترجاع: أي مفتاح احتياطي داخل ملف وارد (تصدير قديم مثلًا)
  /// يُصفَّر ولا يُحيا محليًا؛ مفاتيح الاحتياطي مصدرها الإعدادات وحدها.
  factory Project.decode(String s) {
    final p =
        Project.fromJson(Map<String, dynamic>.from(jsonDecode(s) as Map));
    if (p.fallbacks.every((f) => f.apiKey.isEmpty)) return p;
    return Project.fromJson(p.toJson(includeSecrets: false));
  }
}
