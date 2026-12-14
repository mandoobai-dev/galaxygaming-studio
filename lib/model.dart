import 'dart:convert';

/// المزوّدون الخمسة اللي بيشتغل عليهم الاستوديو.
enum ProviderKind { openai, anthropic, gemini, deepseek, custom }

String providerLabel(ProviderKind k) => switch (k) {
      ProviderKind.openai => 'ChatGPT · OpenAI',
      ProviderKind.anthropic => 'Claude · Anthropic',
      ProviderKind.gemini => 'Gemini · Google',
      ProviderKind.deepseek => 'DeepSeek',
      ProviderKind.custom => 'رابط مخصص · Manus وغيره',
    };

String providerShort(ProviderKind k) => switch (k) {
      ProviderKind.openai => 'ChatGPT',
      ProviderKind.anthropic => 'Claude',
      ProviderKind.gemini => 'Gemini',
      ProviderKind.deepseek => 'DeepSeek',
      ProviderKind.custom => 'مخصص',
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
      ProviderKind.custom => 'مفتاح الخدمة',
    };

/// ملاحظة تظهر جنب خانة المفتاح — قبل ما يلصق المفتاح، مش بعدين.
String providerFreeNote(ProviderKind k) => switch (k) {
      ProviderKind.gemini =>
        'الطبقة المجانية في Gemini تستخدم محتواك لتحسين منتجات Google. إذا ما بدك هذا، لازم مفتاح مدفوع.',
      _ => '',
    };

/// سقف يومي افتراضي نقترحه — الرقم بيتغيّر عند المزوّد، والتطبيق بيحسب عليه
/// وبيعرض رسالة المزوّد نفسها لو رفض.
int providerDefaultDailyCap(ProviderKind k) => switch (k) {
      ProviderKind.gemini => 200,
      _ => 0,
    };

/// إعداد مزوّد واحد: المفتاح والموديل والعنوان.
class ProviderConfig {
  final ProviderKind kind;
  final String apiKey;
  final String model;
  final String baseUrl;
  final int dailyCap;

  const ProviderConfig({
    required this.kind,
    this.apiKey = '',
    this.model = '',
    this.baseUrl = '',
    this.dailyCap = 0,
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

  ProviderConfig copyWith(
          {String? apiKey, String? model, String? baseUrl, int? dailyCap}) =>
      ProviderConfig(
        kind: kind,
        apiKey: apiKey ?? this.apiKey,
        model: model ?? this.model,
        baseUrl: baseUrl ?? this.baseUrl,
        dailyCap: dailyCap ?? this.dailyCap,
      );

  Map<String, dynamic> toJson() => {
        'key': apiKey,
        'model': model,
        'base': baseUrl,
        'cap': dailyCap,
      };

  factory ProviderConfig.fromJson(ProviderKind kind, Map<String, dynamic> j) =>
      ProviderConfig(
        kind: kind,
        apiKey: (j['key'] ?? '') as String,
        model: (j['model'] ?? '') as String,
        baseUrl: (j['base'] ?? '') as String,
        dailyCap: (j['cap'] ?? 0) as int,
      );
}

/// ترتيب الأقسام ثابت: التصميم، البرمجة، الفن، الصوت، الجودة والإنتاج.
const List<String> departmentOrder = ['design', 'code', 'art', 'audio', 'quality'];

/// إعداد GitHub: التوكن واسم المستودع على تلفونه.
class GitHubConfig {
  final String token;
  final String repo; // owner/name
  final bool privateRepo;

  const GitHubConfig({this.token = '', this.repo = '', this.privateRepo = false});

  String get owner {
    final p = repo.trim().split('/');
    return p.length == 2 ? p[0] : '';
  }

  String get name {
    final p = repo.trim().split('/');
    return p.length == 2 ? p[1] : '';
  }

  bool get ready => token.trim().isNotEmpty && owner.isNotEmpty && name.isNotEmpty;

  GitHubConfig copyWith({String? token, String? repo, bool? privateRepo}) =>
      GitHubConfig(
        token: token ?? this.token,
        repo: repo ?? this.repo,
        privateRepo: privateRepo ?? this.privateRepo,
      );

  Map<String, dynamic> toJson() =>
      {'token': token, 'repo': repo, 'private': privateRepo};

  factory GitHubConfig.fromJson(Map<String, dynamic> j) => GitHubConfig(
        token: (j['token'] ?? '') as String,
        repo: (j['repo'] ?? '') as String,
        privateRepo: (j['private'] ?? false) as bool,
      );
}

class StudioSettings {
  final Map<ProviderKind, ProviderConfig> providers;
  final Map<String, ProviderKind> assignment;
  final GitHubConfig github;

  /// قراءة الأجوبة بصوت — بيحترم اختياره، والافتراضي شغّال.
  final bool voiceEnabled;

  /// كتم كل الأصوات دفعة وحدة.
  final bool muted;

  /// لغة الواجهة: 'ar' أو 'en'.
  final String language;

  StudioSettings({
    required this.providers,
    required this.assignment,
    this.github = const GitHubConfig(),
    this.voiceEnabled = true,
    this.muted = false,
    this.language = 'ar',
  });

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

  ProviderConfig providerFor(String deptId) =>
      providers[assignment[deptId] ?? ProviderKind.openai] ??
      ProviderConfig(kind: ProviderKind.openai);

  StudioSettings copyWith({
    Map<ProviderKind, ProviderConfig>? providers,
    Map<String, ProviderKind>? assignment,
    GitHubConfig? github,
    bool? voiceEnabled,
    bool? muted,
    String? language,
  }) =>
      StudioSettings(
        providers: providers ?? this.providers,
        assignment: assignment ?? this.assignment,
        github: github ?? this.github,
        voiceEnabled: voiceEnabled ?? this.voiceEnabled,
        muted: muted ?? this.muted,
        language: language ?? this.language,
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
    );
  }
}

/// عدّاد الطلبات اليومي لكل مزوّد — أساس «الكم المتبقي» اللي التطبيق يعرفه.
class UsageEntry {
  final String day;
  final int calls;
  final String lastError;

  const UsageEntry({this.day = '', this.calls = 0, this.lastError = ''});

  UsageEntry copyWith({String? day, int? calls, String? lastError}) => UsageEntry(
        day: day ?? this.day,
        calls: calls ?? this.calls,
        lastError: lastError ?? this.lastError,
      );

  Map<String, dynamic> toJson() =>
      {'day': day, 'calls': calls, 'error': lastError};

  factory UsageEntry.fromJson(Map<String, dynamic> j) => UsageEntry(
        day: (j['day'] ?? '') as String,
        calls: (j['calls'] ?? 0) as int,
        lastError: (j['error'] ?? '') as String,
      );
}

String todayKey([DateTime? now]) {
  final d = now ?? DateTime.now();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

enum StageStatus { pending, running, done, failed }

String stageStatusLabel(StageStatus s) => switch (s) {
      StageStatus.pending => 'بالانتظار',
      StageStatus.running => 'شغّال',
      StageStatus.done => 'خلص',
      StageStatus.failed => 'وقف',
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

  const StageRun({
    required this.deptId,
    this.status = StageStatus.pending,
    this.output = '',
    this.error = '',
    this.errorRaw = '',
    this.providerName = '',
    this.demo = false,
    this.ms = 0,
  });

  StageRun copyWith({
    StageStatus? status,
    String? output,
    String? error,
    String? providerName,
    bool? demo,
    int? ms,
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
        ms: (j['ms'] ?? 0) as int,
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
    return 'مراجعة $n · $hh:$mm';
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
    if (bytes < 1024) return '$bytes بايت';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} ك.ب';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} م.ب';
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

/// نسخة محفوظة من المشروع — كل إعادة بناء بتنحفظ عشان يرجع لأي وحدة.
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
    final who = trigger == 'all' ? 'إعادة بناء كاملة' : 'قسم ${trigger}';
    final hh = at.hour.toString().padLeft(2, '0');
    final mm = at.minute.toString().padLeft(2, '0');
    return 'نسخة $n · $who · $hh:$mm';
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

class Project {
  final String id;
  final String title;
  final String idea;
  final DateTime createdAt;
  final List<StageRun> stages;

  /// توجيه صاحب المشروع لكل قسم — بينحفظ وبينتقل مع كل إعادة بناء.
  final Map<String, String> directions;

  /// آخر النسخ المحفوظة، الأحدث بالآخر.
  final List<ProjectVersion> versions;

  /// ملفات الأقسام + الملفات المشتركة (الستايل شيت والصورة المرجعية).
  final List<DeptFile> files;

  /// الستايل شيت المشترك — بيوصل لكل قسم بيطلع واجهات.
  final String styleSheet;

  /// جولات المراجعة، الأحدث بالآخر (بنسيح آخر ٥).
  final List<ReviewRound> reviews;

  Project({
    required this.id,
    required this.title,
    required this.idea,
    required this.createdAt,
    required this.stages,
    this.directions = const {},
    this.versions = const [],
    this.files = const [],
    this.styleSheet = '',
    this.reviews = const [],
  });

  factory Project.create(String title, String idea) => Project(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title.trim(),
        idea: idea.trim(),
        createdAt: DateTime.now(),
        stages: [for (final d in departmentOrder) StageRun(deptId: d)],
      );

  int get doneCount => stages.where((s) => s.status == StageStatus.done).length;

  bool get finished => doneCount == stages.length;

  Project withStage(StageRun run) => Project(
        id: id,
        title: title,
        idea: idea,
        createdAt: createdAt,
        stages: [
          for (final s in stages) s.deptId == run.deptId ? run : s,
        ],
        directions: directions,
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
      );

  String directionFor(String deptId) => directions[deptId] ?? '';

  List<DeptFile> filesFor(String deptId) => [
        for (final f in files)
          if (f.deptId == deptId || f.deptId == 'shared') f,
      ];

  List<DeptFile> filesOwnedBy(String deptId) =>
      [for (final f in files) if (f.deptId == deptId) f];

  Project withFile(DeptFile f) => Project(
        id: id,
        title: title,
        idea: idea,
        createdAt: createdAt,
        stages: stages,
        directions: directions,
        versions: versions,
        files: [...files, f],
        styleSheet: styleSheet,
        reviews: reviews,
      );

  Project withoutFile(String fileId) => Project(
        id: id,
        title: title,
        idea: idea,
        createdAt: createdAt,
        stages: stages,
        directions: directions,
        versions: versions,
        files: [for (final f in files) if (f.id != fileId) f],
        styleSheet: styleSheet,
        reviews: reviews,
      );

  Project withReview(ReviewRound r) {
    final list = [...reviews, r];
    return Project(
      id: id,
      title: title,
      idea: idea,
      createdAt: createdAt,
      stages: stages,
      directions: directions,
      versions: versions,
      files: files,
      styleSheet: styleSheet,
      reviews: list.length > 5 ? list.sublist(list.length - 5) : list,
    );
  }

  Project withStyleSheet(String text) => Project(
        id: id,
        title: title,
        idea: idea,
        createdAt: createdAt,
        stages: stages,
        directions: directions,
        versions: versions,
        files: files,
        styleSheet: text,
      );

  Project withDirection(String deptId, String text) => Project(
        id: id,
        title: title,
        idea: idea,
        createdAt: createdAt,
        stages: stages,
        directions: {...directions, deptId: text},
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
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
      id: id,
      title: title,
      idea: idea,
      createdAt: createdAt,
      stages: stages,
      directions: directions,
      versions: list.length > 20 ? list.sublist(list.length - 20) : list,
      files: files,
      styleSheet: styleSheet,
      reviews: reviews,
    );
  }

  /// رجوع لنسخة محفوظة: مخرجاتها بترجع، وأي قسم ما كان منجز فيها بيرجع فاضي.
  Project restore(ProjectVersion v) => Project(
        id: id,
        title: title,
        idea: idea,
        createdAt: createdAt,
        directions: {...directions, ...v.directions},
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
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

  /// يرجّع المشروع لكل الأقسام بالانتظار وبيمسح المخرجات.
  Project cleared() => Project(
        id: id,
        title: title,
        idea: idea,
        createdAt: createdAt,
        stages: [for (final s in stages) StageRun(deptId: s.deptId)],
        directions: directions,
        versions: versions,
        files: files,
        styleSheet: styleSheet,
        reviews: reviews,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'idea': idea,
        'created': createdAt.toIso8601String(),
        'stages': [for (final s in stages) s.toJson()],
        'directions': directions,
        'versions': [for (final v in versions) v.toJson()],
        'files': [for (final f in files) f.toJson()],
        'styleSheet': styleSheet,
        'reviews': [for (final r in reviews) r.toJson()],
      };

  factory Project.fromJson(Map<String, dynamic> j) => Project(
        id: (j['id'] ?? '') as String,
        title: (j['title'] ?? '') as String,
        idea: (j['idea'] ?? '') as String,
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
      );

  String encode() => jsonEncode(toJson());

  factory Project.decode(String s) =>
      Project.fromJson(Map<String, dynamic>.from(jsonDecode(s) as Map));
}
