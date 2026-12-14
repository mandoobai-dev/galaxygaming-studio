import 'dart:convert';

import 'net.dart';

/// نسخة أحدث على GitHub — التطبيق بيسأل المستودع العام، بلا توكن.
class UpdateInfo {
  final String tag;
  final int build;
  final String url;
  const UpdateInfo({required this.tag, required this.build, required this.url});
}

/// رقم البناء من وسم مثل studio-4.
int buildFromTag(String tag) {
  final m = RegExp(r'studio-(\d+)').firstMatch(tag);
  return m == null ? 0 : int.tryParse(m.group(1)!) ?? 0;
}

/// يُستخدم في الاختبارات وفي التشغيل بلا شبكة: يوقف فحص التحديث.
const bool kSkipUpdateCheck = bool.fromEnvironment('SKIP_UPDATE_CHECK');

const String defaultRepo = 'mandoobai-dev/galaxygaming-studio';

/// بياسترجاع أحدث إصدار إذا كان أحدث من اللي عندك، وإلا null.
Future<UpdateInfo?> checkForUpdate(
  Transport t, {
  required int currentBuild,
  String repo = defaultRepo,
}) async {
  try {
    final res = await t.get('https://api.github.com/repos/$repo/releases', {
      'accept': 'application/vnd.github+json',
    });
    if (res.status < 200 || res.status >= 300) return null;
    final list = jsonDecode(res.body);
    if (list is! List) return null;
    UpdateInfo? best;
    for (final raw in list) {
      if (raw is! Map) continue;
      final tag = (raw['tag_name'] ?? '').toString();
      final build = buildFromTag(tag);
      if (build <= 0) continue;
      if (best == null || build > best.build) {
        best = UpdateInfo(
          tag: tag,
          build: build,
          url: (raw['html_url'] ?? '').toString(),
        );
      }
    }
    if (best == null || best.build <= currentBuild) return null;
    return best;
  } catch (_) {
    return null;
  }
}
