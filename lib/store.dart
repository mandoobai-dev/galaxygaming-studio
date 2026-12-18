import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n.dart';
import 'model.dart';
import 'net.dart';

class StudioStore {
  static const _kSettings = 'studio.settings.v1';
  static const _kProjects = 'studio.projects.v1';
  static const _kUsage = 'studio.usage.v1';
  static const _kOnboarded = 'studio.seenOnboarding';

  /// نسخة معزولة من بيانات تالفة: الأصل لا يُمحى بصمت ولا يثبّت أولُ حفظٍ
  /// ضياعَه — يبقى هنا للاسترداد اليدوي حتى يمسح المستخدم كل شيء.
  static String backupKey(String key) => '$key.corrupt-backup';

  /// رسالة واضحة للمستخدم إن وُجدت بيانات تالفة عند التحميل ('' = سليم).
  String loadNotice = '';

  void _note(String msg) {
    if (!loadNotice.contains(msg)) {
      loadNotice = loadNotice.isEmpty ? msg : '$loadNotice\n$msg';
    }
  }

  /// يعزل النص التالف في نسخة احتياطية قبل أي حفظ لاحق يطغى عليه.
  /// أول نسخة معزولة تبقى؛ لا تُستبدل بتلف أحدث.
  Future<void> _quarantine(
      SharedPreferences sp, String key, String raw) async {
    final bk = backupKey(key);
    if ((sp.getString(bk) ?? '').isEmpty) {
      await sp.setString(bk, raw);
    }
  }

  Future<bool> loadOnboarded() async {
    final sp = await SharedPreferences.getInstance();
    return sp.getBool(_kOnboarded) ?? false;
  }

  Future<void> saveOnboarded(bool v) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_kOnboarded, v);
  }

  Future<StudioSettings> loadSettings() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_kSettings);
    if (raw == null || raw.isEmpty) return StudioSettings.defaults();
    try {
      return StudioSettings.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (_) {
      // تالف: نعزل الأصل أولًا، ثم نحاول إنقاذ ما يصلح حقلًا حقلًا بدل
      // إسقاط كل المفاتيح بصمت. أول حفظ لاحق لا يمحو النسخة المعزولة.
      await _quarantine(sp, _kSettings, raw);
      _note(tr(
          'وُجدت إعدادات تالفة فعُزلت نسخة منها على الهاتف ولم تُمحَ. راجع مفاتيحك في «المفاتيح» وأعد إدخال ما نقص.'));
      try {
        final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        for (final drop in [null, ...map.keys]) {
          try {
            final m = Map<String, dynamic>.from(map);
            if (drop != null) m.remove(drop);
            return StudioSettings.fromJson(m);
          } catch (_) {
            continue;
          }
        }
      } catch (_) {}
      return StudioSettings.defaults();
    }
  }

  Future<void> saveSettings(StudioSettings s) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kSettings, jsonEncode(s.toJson()));
  }

  Future<List<Project>> loadProjects() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_kProjects);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      final out = <Project>[];
      var skipped = 0;
      for (final item in list) {
        if (item is! Map) {
          skipped++;
          continue;
        }
        try {
          out.add(Project.fromJson(Map<String, dynamic>.from(item)));
        } catch (_) {
          skipped++;
        }
      }
      if (skipped > 0) {
        await _quarantine(sp, _kProjects, raw);
        _note(tr(
            'تعذّرت قراءة بعض المشاريع المحفوظة فعُزلت نسخة من البيانات الأصلية على الهاتف ولم تُمحَ. المشاريع السليمة ظاهرة كما هي.'));
      }
      return out;
    } catch (_) {
      await _quarantine(sp, _kProjects, raw);
      _note(tr(
          'وُجدت بيانات مشاريع تالفة فعُزلت نسخة منها على الهاتف ولم تُمحَ، وبدأت القائمة فارغة. ما حُفظ على GitHub يمكن استرجاعه من «المفاتيح».'));
      return [];
    }
  }

  Future<Map<String, UsageEntry>> loadUsage() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_kUsage);
    if (raw == null || raw.isEmpty) return {};
    try {
      final j = jsonDecode(raw) as Map;
      return {
        for (final e in j.entries)
          if (e.value is Map)
            e.key: UsageEntry.fromJson(Map<String, dynamic>.from(e.value as Map)),
      };
    } catch (_) {
      await _quarantine(sp, _kUsage, raw);
      return {};
    }
  }

  Future<void> saveUsage(Map<String, UsageEntry> usage) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kUsage,
        jsonEncode({for (final e in usage.entries) e.key: e.value.toJson()}));
  }

  Future<void> saveProjects(List<Project> projects) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(
        _kProjects, jsonEncode([for (final p in projects) p.toJson()]));
  }
}

class AppState extends ChangeNotifier {
  final StudioStore store;
  StudioSettings settings = StudioSettings.defaults();
  List<Project> projects = [];
  Map<ProviderKind, UsageEntry> usage = {};
  bool ready = false;
  bool onboarded = false;

  /// تنبيه بيانات تالفة عُزلت عند التحميل — يُعرض للمستخدم مرة واحدة.
  String get dataNotice => store.loadNotice;
  void acknowledgeDataNotice() {
    store.loadNotice = '';
    notifyListeners();
  }

  AppState(this.store) {
    // كل رد من مزوّد يمرّ هنا: نأخذ منه كم بقي، ولا نحسبه من عندنا.
    rateLimitSink = (kind, limit) => noteRateLimit(kind, limit);
    // كل طلب فعلي يخرج لمزوّد يُعدّ لحظتها (محاولة وإعادة واستكمال)،
    // وسقف اليوم يُقرأ من العدّ نفسه قبل الإرسال.
    callSink = (kind) => noteCallAttempt(kind);
    usageToday = (kind) => usageFor(kind).day == todayKey()
        ? usageFor(kind).calls
        : 0;
  }

  Future<void> load() async {
    settings = await store.loadSettings();
    projects = await store.loadProjects();
    usage = _freshUsage(await store.loadUsage());
    onboarded = await store.loadOnboarded();
    ready = true;
    notifyListeners();
  }

  Future<void> saveSettings(StudioSettings s) async {
    settings = s;
    await store.saveSettings(s);
    notifyListeners();
  }

  Map<ProviderKind, UsageEntry> _freshUsage(Map<String, UsageEntry> raw) {
    final today = todayKey();
    final out = <ProviderKind, UsageEntry>{};
    for (final k in ProviderKind.values) {
      final e = raw[k.name];
      out[k] = (e == null || e.day != today)
          ? UsageEntry(day: today)
          : e;
    }
    return out;
  }

  UsageEntry usageFor(ProviderKind k) =>
      usage[k] ?? UsageEntry(day: todayKey());

  /// كم بقي اليوم — من رقم المزوّد نفسه فقط.
  /// null يعني «المزوّد لم يقل»، ولا يُحسب من سقف المستخدم: رقم مخترع أسوأ من
  /// «غير معروف»، لأنه يجعل المستخدم يبني على حصة ليست موجودة.
  int? remainingToday(ProviderKind k) => usageFor(k).remainingRequests;

  /// سقف المستخدم اليومي — للعرض وحده، لا يُقدَّم على أنه «كم بقي عند المزوّد».
  int capToday(ProviderKind k) => settings.providers[k]?.dailyCap ?? 0;

  /// يُسجّل ما أعلنه المزوّد في هيدرز رده (نجاحًا كان أو 429).
  void noteRateLimit(ProviderKind k, RateLimit rl) {
    final e = usageFor(k);
    final today = todayKey();
    final next = (e.day == today ? e : UsageEntry(day: today)).copyWith(
      remainingRequests: rl.remainingRequests,
      remainingTokens: rl.remainingTokens,
    );
    usage[k] = next;
    store.saveUsage({for (final x in usage.entries) x.key.name: x.value});
    notifyListeners();
  }

  /// طلب واحد خرج فعلًا: يُعدّ فورًا، ولا يمحو ما أعلنه المزوّد عن
  /// كم بقي (كان العدّ يصفّر «كم بقي» بعد كل نداء).
  void noteCallAttempt(ProviderKind k) {
    final e = usageFor(k);
    final today = todayKey();
    usage[k] = e.day == today
        ? e.copyWith(calls: e.calls + 1)
        : UsageEntry(day: today, calls: 1);
    store.saveUsage({for (final x in usage.entries) x.key.name: x.value});
    notifyListeners();
  }

  /// نتيجة نداء قسم: آخر خطأ فقط، بلا عدّ ثانٍ — العدّ عند الإرسال.
  Future<void> noteCallResult(ProviderKind k, {String? error}) async {
    final e = usageFor(k);
    final today = todayKey();
    usage[k] = e.day == today
        ? e.copyWith(lastError: error ?? '')
        : UsageEntry(day: today, lastError: error ?? '');
    await store.saveUsage({for (final x in usage.entries) x.key.name: x.value});
    notifyListeners();
  }

  Future<void> recordCall(ProviderKind k, {String? error}) async {
    noteCallAttempt(k);
    if (error != null) await noteCallResult(k, error: error);
  }

  Future<void> markOnboarded() async {
    onboarded = true;
    await store.saveOnboarded(true);
    notifyListeners();
  }

  /// مسح كل شيء فعلًا: كل التفضيلات (المشاريع والمفاتيح والإعدادات
  /// والقفل والبلاغات وسجل الاستخدام والنسخ المعزولة) وملفات المشاريع
  /// المرفوعة وحزم Play على القرص. [docsDir] للاختبار فقط.
  Future<void> deleteAll({Directory? docsDir}) async {
    final sp = await SharedPreferences.getInstance();
    await sp.clear();
    store.loadNotice = '';
    // الحالة الحيّة تُصفَّر أولًا: لو تعثّر حذف الملفات أو تأخر، لا تبقى
    // المفاتيح في الذاكرة قابلة للإحياء بحفظ لاحق.
    projects = [];
    onboarded = false;
    settings = StudioSettings.defaults();
    usage = _freshUsage({});
    notifyListeners();
    try {
      final docs = docsDir ?? await getApplicationDocumentsDirectory();
      for (final name in ['files', 'play']) {
        final dir = Directory('${docs.path}/$name');
        if (await dir.exists()) await dir.delete(recursive: true);
      }
    } catch (_) {
      // غياب مجلد المستندات (اختبار/منصة) لا يمنع مسح التفضيلات.
    }
  }

  Future<void> deleteProject(String id) async {
    projects = [for (final p in projects) if (p.id != id) p];
    await store.saveProjects(projects);
    notifyListeners();
  }

  Future<void> upsertProject(Project p) async {
    final idx = projects.indexWhere((x) => x.id == p.id);
    if (idx >= 0) {
      projects[idx] = p;
    } else {
      projects.insert(0, p);
    }
    projects.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    await store.saveProjects(projects);
    notifyListeners();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
