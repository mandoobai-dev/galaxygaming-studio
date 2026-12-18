// تنزيل الـAPK إلى الهاتف بدل فتح صفحة GitHub.
//
// الرابط من إصدار GitHub، والمستودع خاص، فالتنزيل يحتاج التوكن نفسه:
// رابط المتصفح لإصدار خاص لا يعمل بلا جلسة، فيُحوَّل إلى أصل الإصدار
// عبر API بالتوكن، ثم يُتابع التحويل إلى الرابط الموقّع بلا توكن
// (المضيف الموقّع يرفض هيدر التوكن). التنزيل متدفق قطعة قطعة إلى
// الحفظ، فلا يُحمَّل الملف كاملًا في الذاكرة أبدًا.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// يحفظ تدفق بايتات ويعيد مساره الظاهر للمستخدم، أو null إذا ألغى.
typedef ApkStreamSaver = Future<String?> Function(
    String fileName, Stream<Uint8List> data);

ApkStreamSaver apkSaver = defaultApkSaver;

/// مصدر تدفق التنزيل — يُستبدل في الاختبار فلا يلمس الشبكة.
typedef ApkDownloader = Stream<Uint8List> Function(String url, String token);

ApkDownloader apkDownloader =
    (url, token) => downloadStream(url, token: token);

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

/// سقف تنزيل واحد — حزمة لعبة عشرات الميغابايت، لا غيغابايتات.
const int maxStreamDownloadBytes = 500 * 1024 * 1024;

/// مهلة خمول بين القطع: اتصال صامت لا يعلّق التنزيل للأبد.
const Duration downloadIdleTimeout = Duration(seconds: 60);

/// تفكيك رابط أصل إصدار GitHub من رابط متصفح، أو null إن لم يكن كذلك.
({String owner, String repo, String tag, String name})? parseReleaseAssetUrl(
    String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host != 'github.com') return null;
  final parts = uri.pathSegments;
  if (parts.length != 6 || parts[2] != 'releases' || parts[3] != 'download') {
    return null;
  }
  return (owner: parts[0], repo: parts[1], tag: parts[4], name: parts[5]);
}

/// يحلّ رابط التنزيل الفعلي: أصل إصدار خاص يُجلب معرّفه بالتوكن،
/// وغيره يبقى كما هو.
Future<String> resolveDownloadUrl(String url, String token) async {
  final parsed = parseReleaseAssetUrl(url);
  if (parsed == null || token.trim().isEmpty) return url;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
  try {
    final api = Uri.parse(
        'https://api.github.com/repos/${parsed.owner}/${parsed.repo}/releases/tags/${Uri.encodeComponent(parsed.tag)}');
    final req = await client.getUrl(api).timeout(downloadIdleTimeout);
    req.headers.set('Authorization', 'Bearer ${token.trim()}');
    req.headers.set('Accept', 'application/vnd.github+json');
    final res = await req.close().timeout(downloadIdleTimeout);
    final body =
        await res.transform(utf8.decoder).join().timeout(downloadIdleTimeout);
    if (res.statusCode < 200 || res.statusCode >= 300) return url;
    final j = jsonDecode(body);
    if (j is Map && j['assets'] is List) {
      for (final a in j['assets'] as List) {
        if (a is Map && a['name'] == parsed.name && a['url'] is String) {
          return a['url'] as String;
        }
      }
    }
    return url;
  } catch (_) {
    return url;
  } finally {
    client.close(force: true);
  }
}

/// تدفق بايتات ملف من رابط https، بالتوكن لمضيفي GitHub فقط،
/// والتحويلات تُتابع يدويًا بلا توكن إلى المضيف الموقّع.
/// [allowInsecureHttp] للاختبار المحلي وحده؛ الواجهة لا تمرّره أبدًا.
Stream<Uint8List> downloadStream(
  String url, {
  String token = '',
  bool allowInsecureHttp = false,
  int maxBytes = maxStreamDownloadBytes,
}) async* {
  final resolved = await resolveDownloadUrl(url, token);
  var uri = Uri.tryParse(resolved);
  bool schemeOk(Uri? u) =>
      u != null &&
      (u.scheme == 'https' || (allowInsecureHttp && u.scheme == 'http'));
  if (!schemeOk(uri)) {
    throw StateError('https only');
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
  try {
    for (var hop = 0; hop < 6; hop++) {
      final req = await client.getUrl(uri!).timeout(downloadIdleTimeout);
      req.followRedirects = false;
      if (token.trim().isNotEmpty && shouldSendToken(uri)) {
        req.headers.set('Authorization', 'Bearer ${token.trim()}');
      }
      req.headers.set('Accept', 'application/octet-stream');
      final res = await req.close().timeout(downloadIdleTimeout);
      if (res.statusCode >= 300 && res.statusCode < 400) {
        final loc = res.headers.value('location');
        await res.drain<void>().timeout(downloadIdleTimeout);
        if (loc == null || loc.isEmpty) {
          throw StateError('redirect without location');
        }
        uri = uri.resolve(loc);
        if (!schemeOk(uri)) throw StateError('https only');
        continue;
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        await res.drain<void>().timeout(downloadIdleTimeout);
        throw StateError('download failed: HTTP ${res.statusCode}');
      }
      var total = 0;
      await for (final chunk in res.timeout(downloadIdleTimeout)) {
        total += chunk.length;
        if (total > maxBytes) {
          throw StateError('download too large');
        }
        yield Uint8List.fromList(chunk);
      }
      return;
    }
    throw StateError('too many redirects');
  } finally {
    client.close(force: true);
  }
}

/// ينزّل إلى ملف قطعة قطعة. false عند أي فشل، ويُحذف الناقص.
Future<bool> downloadToFile(
  String url,
  File dest, {
  String token = '',
  bool allowInsecureHttp = false,
  int maxBytes = maxStreamDownloadBytes,
}) async {
  IOSink? sink;
  try {
    sink = dest.openWrite();
    var any = false;
    await for (final chunk in downloadStream(url,
        token: token, allowInsecureHttp: allowInsecureHttp, maxBytes: maxBytes)) {
      any = true;
      sink.add(chunk);
    }
    await sink.flush();
    await sink.close();
    sink = null;
    if (!any) {
      if (await dest.exists()) await dest.delete();
      return false;
    }
    return true;
  } catch (_) {
    try {
      await sink?.close();
    } catch (_) {}
    try {
      if (await dest.exists()) await dest.delete();
    } catch (_) {}
    return false;
  }
}

Future<String?> defaultApkSaver(String fileName, Stream<Uint8List> data) async {
  if (!FilePicker.supportsSaveFileFromStream) {
    // منصة بلا حفظ متدفق: نجمع ثم نحفظ كما كان، بصدق لا بصمت.
    final builder = BytesBuilder(copy: false);
    await for (final chunk in data) {
      builder.add(chunk);
    }
    final uri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: builder.takeBytes(),
      mimeType: 'application/vnd.android.package-archive',
    );
    if (uri == null) return null;
    return uri.scheme == 'file' ? uri.path : uri.toString();
  }
  final uri = await FilePicker.saveFileFromStream(
    fileName: fileName,
    data: data,
    mimeType: 'application/vnd.android.package-archive',
  );
  if (uri == null) return null;
  return uri.scheme == 'file' ? uri.path : uri.toString();
}
