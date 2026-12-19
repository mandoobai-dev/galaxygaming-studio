/// Persistent player progress: unlocked levels and best results.
///
/// Stored with shared_preferences on device; an in-memory implementation
/// is used in tests (and as a safe fallback if storage is unavailable).
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'shop.dart';

class LevelResult {
  const LevelResult({
    required this.gold,
    required this.treasures,
    required this.deaths,
    required this.seconds,
  });

  final int gold;
  final int treasures;
  final int deaths;
  final double seconds;

  Map<String, dynamic> toJson() => {
        'gold': gold,
        'treasures': treasures,
        'deaths': deaths,
        'seconds': seconds,
      };

  factory LevelResult.fromJson(Map<String, dynamic> j) => LevelResult(
        gold: (j['gold'] as num?)?.toInt() ?? 0,
        treasures: (j['treasures'] as num?)?.toInt() ?? 0,
        deaths: (j['deaths'] as num?)?.toInt() ?? 0,
        seconds: (j['seconds'] as num?)?.toDouble() ?? 0,
      );

  /// Keep the better of two results (more gold wins; then fewer deaths).
  LevelResult better(LevelResult other) {
    if (other.gold != gold) return other.gold > gold ? other : this;
    if (other.treasures != treasures) {
      return other.treasures > treasures ? other : this;
    }
    return other.deaths < deaths ? other : this;
  }
}

class Progress {
  Progress({
    this.unlockedLevels = 1,
    Map<int, LevelResult>? best,
    this.muted = false,
    this.musicMuted = false,
    this.coins = 0,
    Map<String, int>? upgrades,
    this.adsRemoved = false,
    this.completions = 0,
  })  : best = best ?? {},
        upgrades = upgrades ?? {};

  /// Highest level number the player may enter (1-based).
  int unlockedLevels;
  final Map<int, LevelResult> best;
  bool muted;
  bool musicMuted;

  /// Spendable shop currency earned by completing vaults.
  int coins;

  /// Owned upgrade levels by [UpgradeDef.id].
  final Map<String, int> upgrades;

  /// Entitlement granted only by a verified future Play Billing purchase
  /// (or restore), never by tapping a bundle in an unlinked build.
  bool adsRemoved;

  /// Lifetime completions, used only to cap future ad frequency.
  int completions;

  bool isUnlocked(int levelId) => levelId <= unlockedLevels;
  bool isCompleted(int levelId) => best.containsKey(levelId);

  int get totalGold => best.values.fold(0, (s, r) => s + r.gold);
  int get totalTreasures => best.values.fold(0, (s, r) => s + r.treasures);

  int upgradeLevel(String id) => upgrades[id] ?? 0;

  /// Buy the next level of [def] with earned coins. Returns false when
  /// maxed out or unaffordable; coins are only spent on success.
  bool buyUpgrade(UpgradeDef def) {
    final owned = upgradeLevel(def.id);
    final cost = def.costForLevel(owned);
    if (cost == null || coins < cost) return false;
    coins -= cost;
    upgrades[def.id] = owned + 1;
    return true;
  }

  /// Record a completion and award shop coins. First clears pay for the
  /// gold/treasure found plus a bonus; replays pay a small completion
  /// amount plus any improvement over the previous best, so the shop is
  /// reachable without endless grinding. Returns coins awarded.
  int recordCompletion(int levelId, LevelResult result, int totalLevels) {
    final prev = best[levelId];
    best[levelId] = prev == null ? result : prev.better(result);
    if (levelId >= unlockedLevels && unlockedLevels < totalLevels) {
      unlockedLevels = levelId + 1;
    }
    completions++;
    final int award;
    if (prev == null) {
      award = 150 + result.gold * 20 + result.treasures * 100;
    } else {
      final goldGain = (result.gold - prev.gold).clamp(0, 99);
      final treasureGain = (result.treasures - prev.treasures).clamp(0, 9);
      award = 40 + goldGain * 20 + treasureGain * 100;
    }
    coins += award;
    return award;
  }

  Map<String, dynamic> toJson() => {
        'unlockedLevels': unlockedLevels,
        'muted': muted,
        'musicMuted': musicMuted,
        'coins': coins,
        'upgrades': upgrades,
        'adsRemoved': adsRemoved,
        'completions': completions,
        'best': {
          for (final e in best.entries) '${e.key}': e.value.toJson(),
        },
      };

  factory Progress.fromJson(Map<String, dynamic> j) {
    final best = <int, LevelResult>{};
    final raw = j['best'];
    if (raw is Map) {
      raw.forEach((k, v) {
        final id = int.tryParse('$k');
        if (id != null && v is Map) {
          best[id] = LevelResult.fromJson(Map<String, dynamic>.from(v));
        }
      });
    }
    final upgrades = <String, int>{};
    final rawUpgrades = j['upgrades'];
    if (rawUpgrades is Map) {
      rawUpgrades.forEach((k, v) {
        if (v is num) upgrades['$k'] = v.toInt();
      });
    }
    // Players upgrading from before the shop keep the value of the gold
    // they already stole instead of starting from zero.
    final seededCoins =
        best.values.fold(0, (sum, r) => sum + r.gold * 20 + r.treasures * 100);
    return Progress(
      unlockedLevels: (j['unlockedLevels'] as num?)?.toInt() ?? 1,
      muted: j['muted'] == true,
      musicMuted: j['musicMuted'] == true,
      coins: (j['coins'] as num?)?.toInt() ?? seededCoins,
      upgrades: upgrades,
      adsRemoved: j['adsRemoved'] == true,
      completions: (j['completions'] as num?)?.toInt() ?? best.length,
      best: best,
    );
  }
}

abstract class ProgressStore {
  Future<Progress> load();
  Future<void> save(Progress progress);
}

class SharedPrefsProgressStore implements ProgressStore {
  static const _key = 'thief_vault_progress_v1';

  @override
  Future<Progress> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return Progress();
      return Progress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // Corrupt / unavailable storage must never block playing.
      return Progress();
    }
  }

  @override
  Future<void> save(Progress progress) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(progress.toJson()));
    } catch (_) {
      // Best-effort persistence.
    }
  }
}

/// Test / fallback store.
class MemoryProgressStore implements ProgressStore {
  MemoryProgressStore([Progress? initial]) : _progress = initial ?? Progress();
  Progress _progress;
  int saveCount = 0;

  @override
  Future<Progress> load() async => _progress;

  @override
  Future<void> save(Progress progress) async {
    _progress = progress;
    saveCount++;
  }
}
