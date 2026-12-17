// تنزيل الـAPK إلى الهاتف بدل فتح صفحة GitHub.
//
// الرابط من إصدار GitHub، والمستودع خاص، فالتنزيل يحتاج التوكن نفسه.
// نفصل التنزيل والحفظ في دالتين قابلتين للاستبدال في الاختبار،
// فلا يلمس الاختبار الشبكة ولا منتقي الملفات.
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// يجلب بايتات الملف من رابط https. يرجّع null إذا فشل.
typedef ApkFetcher = Future<Uint8List?> Function(String url, String token);

/// يحفظ الملف ويعيد مساره الظاهر للمستخدم، أو null إذا ألغى.
typedef ApkSaver = Future<String?> Function(String fileName, Uint8List bytes);

ApkFetcher apkFetcher = defaultApkFetcher;
ApkSaver apkSaver = defaultApkSaver;

/// اسم الملف من آخر الرابط، وإلا اسم افتراضي.
String apkFileName(String url) {
  final path = Uri.tryParse(url)?.path ?? '';
  final name = path.split('/').where((s) => s.isNotEmpty).lastOrNull ?? '';
  return name.toLowerCase().endsWith('.apk') ? name : 'game-studio.apk';
}

/// لا يُرسل توكن GitHub إلا إلى مضيفي GitHub أنفسهما.
bool shouldSendToken(Uri uri) =>
    uri.scheme == 'https' &&
    (uri.host == 'api.github.com' || uri.host == 'github.com');

Future<Uint8List?> defaultApkFetcher(String url, String token) async {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') {
    throw StateError('https only');
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
  try {
    final req = await client.getUrl(uri);
    if (token.trim().isNotEmpty && shouldSendToken(uri)) {
      req.headers.set('Authorization', 'Bearer ${token.trim()}');
    }
    req.headers.set('Accept', 'application/octet-stream');
    final res = await req.close();
    if (res.statusCode < 200 || res.statusCode >= 300) return null;
    final out = BytesBuilder(copy: false);
    await for (final chunk in res) {
      out.add(chunk);
    }
    return out.takeBytes();
  } finally {
    client.close(force: true);
  }
}

Future<String?> defaultApkSaver(String fileName, Uint8List bytes) async {
  final uri = await FilePicker.saveFile(
    fileName: fileName,
    bytes: bytes,
    type: FileType.custom,
    allowedExtensions: const ['apk'],
  );
  if (uri == null) return null;
  return uri.scheme == 'file' ? uri.path : uri.toString();
}
