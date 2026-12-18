import 'dart:io';

import 'package:archive/archive_io.dart';

import 'apk_to_phone.dart';

/// حزمة رفع Play بعد تجهيزها: مسار الزيب، وما دخل فيه، وما فشل تنزيله.
class PlayPack {
  final String zipPath;
  final List<String> files;
  final List<String> failed;
  const PlayPack({
    required this.zipPath,
    required this.files,
    required this.failed,
  });
}

/// ينزّل رابطًا إلى ملف قطعة قطعة. true إن نجح.
typedef FileDownloader = Future<bool> Function(String url, File dest);

/// ينزّل ملفات الإصدار، ويكتب ملفات النصوص، ويضغط الكل في زيب واحد.
///
/// التطبيق لا يرفع إلى Play: لا يوجد تكامل مع Play Developer API. هذا يجمع
/// كل ما تطلبه صفحة الرفع في مكان واحد، ليرسله المستخدم بضغطة واحدة.
/// أصول إصدار من مستودع خاص تُنزَّل بتوكن المستخدم عبر API، لا برابط
/// متصفح بلا جلسة. ولا ملف يُحمَّل كاملًا في الذاكرة: التنزيل والضغط
/// متدفقان من القرص إلى القرص.
Future<PlayPack> assemblePlayPack({
  required Directory outDir,
  required String zipName,
  required Map<String, String> textFiles,
  required Map<String, String> assetUrls,
  FileDownloader? download,
  String token = '',
}) async {
  final fetch = download ??
      (String url, File dest) =>
          downloadToFile(url, dest, token: token, maxBytes: maxDownloadBytes);
  final files = <String>[];
  final failed = <String>[];

  if (!await outDir.exists()) await outDir.create(recursive: true);

  for (final e in assetUrls.entries) {
    final name = safeFileName(e.key);
    if (name.isEmpty) continue;
    // رابط فارغ نقصٌ يُذكر بالاسم، لا يُتخطى بصمت فتخرج حزمة ناقصة
    // تُسمّى جاهزة.
    if (e.value.trim().isEmpty) {
      failed.add(name);
      continue;
    }
    final dest = File('${outDir.path}/$name');
    final ok = await fetch(e.value, dest);
    if (!ok || !await dest.exists() || await dest.length() == 0) {
      failed.add(name);
      continue;
    }
    files.add(name);
  }

  for (final e in textFiles.entries) {
    final name = safeFileName(e.key);
    if (name.isEmpty) continue;
    await File('${outDir.path}/$name').writeAsString(e.value, flush: true);
    files.add(name);
  }

  final path = '${outDir.path}/$zipName';
  final encoder = ZipFileEncoder();
  encoder.create(path);
  for (final name in files) {
    await encoder.addFile(File('${outDir.path}/$name'), name);
  }
  await encoder.close();

  return PlayPack(zipPath: path, files: files, failed: failed);
}

/// اسم ملف آمن: بلا مسارات، وبلا محارف تكسر أنظمة الملفات.
String safeFileName(String raw) {
  final base = raw.split('/').last.split('\\').last.trim();
  if (base.isEmpty) return '';
  return base.replaceAll(RegExp(r'[^\w\u0600-\u06FF.\- ]'), '_');
}

/// أقصى حجم لملف واحد يُنزَّل — الحزمة نفسها قد تكون عشرات الميغابايت.
const int maxDownloadBytes = 300 * 1024 * 1024;
