import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'l10n.dart';

/// بلاغ عن مخرج مولّد بالذكاء الاصطناعي.
///
/// يُحفظ على الجهاز فقط. لا يوجد خادم ولا جهة تتلقى البلاغ، والتطبيق يقول ذلك
/// بصراحة بدل ما يوهم المستخدم إن أحدًا قرأه.
class ReportRecord {
  final String id;
  final String projectId;
  final String projectTitle;
  final String deptId;
  final String reason;
  final String note;
  final String excerpt;
  final DateTime at;

  const ReportRecord({
    required this.id,
    required this.projectId,
    required this.projectTitle,
    required this.deptId,
    required this.reason,
    required this.note,
    required this.excerpt,
    required this.at,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'project': projectId,
        'title': projectTitle,
        'dept': deptId,
        'reason': reason,
        'note': note,
        'excerpt': excerpt,
        'at': at.toIso8601String(),
      };

  factory ReportRecord.fromJson(Map<String, dynamic> j) => ReportRecord(
        id: (j['id'] ?? '') as String,
        projectId: (j['project'] ?? '') as String,
        projectTitle: (j['title'] ?? '') as String,
        deptId: (j['dept'] ?? '') as String,
        reason: (j['reason'] ?? '') as String,
        note: (j['note'] ?? '') as String,
        excerpt: (j['excerpt'] ?? '') as String,
        at: DateTime.tryParse((j['at'] ?? '') as String) ?? DateTime(2026, 1, 1),
      );
}

/// أسباب جاهزة، وأي بلاغ يقبل سببًا حرًّا أيضًا.
/// getter لا final: تُبنى بلغة الواجهة الحالية عند كل استعمال،
/// فلا تبقى بلغة أول فتح بعد تبديل اللغة.
List<String> get reportReasons => [
  tr('محتوى مسيء أو غير لائق'),
  tr('محتوى خطير أو مؤذٍ'),
  tr('معلومة خاطئة عني أو عن غيري'),
  tr('سبب آخر'),
];

class ReportStore {
  static const _key = 'studio.reports.v1';

  Future<List<ReportRecord>> load() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return [
        for (final e in list)
          ReportRecord.fromJson(Map<String, dynamic>.from(e as Map))
      ];
    } catch (_) {
      // بلاغات تالفة: تُعزل نسخة منها بدل أن يمحوها أول بلاغ لاحق بصمت.
      const bk = '$_key.corrupt-backup';
      if ((sp.getString(bk) ?? '').isEmpty) await sp.setString(bk, raw);
      return [];
    }
  }

  Future<ReportRecord> add(ReportRecord r) async {
    final sp = await SharedPreferences.getInstance();
    final all = await load();
    final next = [...all, r];
    await sp.setString(_key, jsonEncode([for (final x in next) x.toJson()]));
    return r;
  }

  Future<void> clear() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_key);
  }

  /// أول مقطع من المخرج، حتى يبقى البلاغ مفهومًا بلا حفظ المخرج كله.
  static String excerptOf(String output, {int max = 240}) {
    final t = output.trim().replaceAll(RegExp(r'\s+'), ' ');
    return t.length <= max ? t : '${t.substring(0, max)}…';
  }
}
