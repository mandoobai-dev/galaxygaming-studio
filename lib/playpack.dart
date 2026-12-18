import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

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

/// ينزّل رابطًا ويعيد بايتاته، أو null إذا فشل.
typedef Downloader = Future<Uint8List?> Function(String url);

/// ينزّل ملفات الإصدار، ويكتب ملفات النصوص، ويضغط الكل في زيب واحد.
///
/// التطبيق لا يرفع إلى Play: لا يوجد تكامل مع Play Developer API. هذا يجمع
/// كل ما تطلبه صفحة الرفع في مكان واحد، ليرسله المستخدم بضغطة واحدة.
Future<PlayPack> assemblePlayPack({
  required Directory outDir,
  required String zipName,
  required Map<String, String> textFiles,
  required Map<String, String> assetUrls,
  Downloader? download,
}) async {
  final fetch = download ?? downloadBytes;
  final files = <String>[];
  final failed = <String>[];

  if (!await outDir.exists()) await outDir.create(recursive: true);

  for (final e in assetUrls.entries) {
    final name = safeFileName(e.key);
    if (name.isEmpty || e.value.isEmpty) continue;
    final bytes = await fetch(e.value);
    if (bytes == null || bytes.isEmpty) {
      failed.add(name);
      continue;
    }
    await File('${outDir.path}/$name').writeAsBytes(bytes, flush: true);
    files.add(name);
  }

  for (final e in textFiles.entries) {
    final name = safeFileName(e.key);
    if (name.isEmpty) continue;
    await File('${outDir.path}/$name').writeAsString(e.value, flush: true);
    files.add(name);
  }

  final zip = Archive();
  for (final name in files) {
    final bytes = await File('${outDir.path}/$name').readAsBytes();
    zip.addFile(ArchiveFile(name, bytes.length, bytes));
  }
  final encoded = ZipEncoder().encode(zip);
  final path = '${outDir.path}/$zipName';
  await File(path)
      .writeAsBytes(encoded is Uint8List ? encoded : Uint8List.fromList(encoded),
          flush: true);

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

/// تنزيل بسيط يتابع التحويلات. يعيد null بدل أن يرمي.
Future<Uint8List?> downloadBytes(String url) async {
  if (Uri.tryParse(url)?.scheme != 'https') return null;
  HttpClient? client;
  try {
    client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    final req = await client.getUrl(Uri.parse(url));
    req.followRedirects = true;
    final res = await req.close();
    if (res.statusCode != 200) return null;
    final builder = BytesBuilder(copy: false);
    await for (final chunk in res) {
      builder.add(chunk);
      if (builder.length > maxDownloadBytes) return null;
    }
    return builder.takeBytes();
  } catch (_) {
    return null;
  } finally {
    client?.close(force: true);
  }
}
