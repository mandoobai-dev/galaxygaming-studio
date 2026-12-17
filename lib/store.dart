import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'model.dart';
import 'net.dart';

class StudioStore {
  static const _kSettings = 'studio.settings.v1';
  static const _kProjects = 'studio.projects.v1';
  static const _kUsage = 'studio.usage.v1';
  static const _kOnboarded = 'studio.seenOnboarding';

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
      return [
        for (final item in list)
          if (item is Map) Project.fromJson(Map<String, dynamic>.from(item)),
      ];
    } catch (_) {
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

  AppState(this.store) {
    // كل رد من مزوّد يمرّ هنا: نأخذ منه كم بقي، ولا نحسبه من عندنا.
    rateLimitSink = (kind, limit) => noteRateLimit(kind, limit);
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

  Future<void> recordCall(ProviderKind k, {String? error}) async {
    final e = usageFor(k);
    final today = todayKey();
    final updated = UsageEntry(
      day: today,
      calls: e.day == today ? e.calls + 1 : 1,
      lastError: error ?? '',
    );
    usage[k] = updated;
    await store.saveUsage({for (final x in usage.entries) x.key.name: x.value});
    notifyListeners();
  }

  /// مسح كل شي: المشاريع وملفاتها، المفاتيح، الإعدادات، سجل الاستخدام.
  Future<void> markOnboarded() async {
    onboarded = true;
    await store.saveOnboarded(true);
    notifyListeners();
  }

  Future<void> deleteAll() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove('studio.projects.v1');
    await sp.remove('studio.settings.v1');
    await sp.remove('studio.usage.v1');
    await sp.remove('studio.seenOnboarding');
    projects = [];
    onboarded = false;
    settings = StudioSettings.defaults();
    usage = _freshUsage({});
    notifyListeners();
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
