import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';

import 'model.dart';

/// نوع الملف من امتداده — تستخدمه الواجهة لتبيّن للمستخدم ما يُقبل.
String kindOf(String name) {
  final ext = name.toLowerCase().split('.').last;
  const images = {'png', 'jpg', 'jpeg', 'webp', 'gif', 'heic', 'bmp'};
  const audio = {'mp3', 'wav', 'm4a', 'ogg', 'opus', 'aac', 'flac'};
  const text = {
    'txt', 'md', 'dart', 'kt', 'java', 'py', 'js', 'ts', 'json', 'yaml',
    'yml', 'xml', 'html', 'css', 'csv', 'log', 'gradle', 'swift', 'c', 'h',
    'cpp', 'sh'
  };
  if (images.contains(ext)) return 'image';
  if (audio.contains(ext)) return 'audio';
  if (text.contains(ext)) return 'text';
  if (ext == 'zip') return 'zip';
  return 'other';
}

/// ما يقبله كل قسم — تُعرض في المكان الفارغ ليعرف المستخدم ما يرفعه.
const Map<String, String> deptAccepts = {
  // l10n:data
  'design': 'نص أو مستند تصميم',
  // l10n:data
  'code': 'ملفات كود، مشروع مضغوط، أو مقتطف',
  // l10n:data
  'art': 'صور مرجعية',
  // l10n:data
  'audio': 'ملفات صوت',
  // l10n:data
  'quality': 'لقطات شاشة أو ملاحظات',
  // l10n:data
  'shared': 'ورقة الشكل والصور المرجعية',
};

const Map<String, List<String>> _deptKinds = {
  'design': ['text', 'zip', 'other'],
  'code': ['text', 'zip', 'other'],
  'art': ['image'],
  'audio': ['audio'],
  'quality': ['image', 'text', 'other'],
  'shared': ['image', 'text'],
};

bool deptAcceptsKind(String deptId, String kind) =>
    (_deptKinds[deptId] ?? const []).contains(kind);

String _clip(String s, [int max = 20000]) =>
    // l10n:content
    s.length <= max ? s : '${s.substring(0, max)}\n… (الباقي مختصر)';

/// نص من ملفات الزيب — بس الملفات النصية، وبحد أقصى معقول.
String textFromZip(Uint8List bytes) {
  try {
    final archive = ZipDecoder().decodeBytes(bytes);
    final b = StringBuffer();
    var files = 0;
    for (final f in archive.files) {
      if (!f.isFile) continue;
      if (kindOf(f.name) != 'text') continue;
      if (f.size > 200000) continue;
      final txt = utf8.decode(f.content, allowMalformed: true);
      b.writeln('--- ${f.name} ---');
      b.writeln(_clip(txt, 6000));
      files++;
      if (b.length > 24000) break;
    }
    if (files == 0) return '';
    return _clip(b.toString());
  } catch (e) {
    return '';
  }
}

/// اسم مجلد آمن من معرّف مشروع: معرّف مستورد فيه ../ لا يخرج
/// بمجلد الملفات من مجلد التطبيق.
String safeProjectDirName(String projectId) {
  final clean = projectId.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
  final trimmed = clean.replaceAll(RegExp(r'^_+|_+$'), '');
  return trimmed.isEmpty ? 'project' : trimmed;
}

/// بياخذ الملف من الجوال، بيحفظه بمجلد التطبيق، وبيستخرج نصه إذا كان نص/زيب.
Future<DeptFile> importFile({
  required String projectId,
  required String deptId,
  required String name,
  required Uint8List bytes,
}) async {
  final dir = await getApplicationDocumentsDirectory();
  final folder = Directory('${dir.path}/files/${safeProjectDirName(projectId)}');
  if (!await folder.exists()) await folder.create(recursive: true);
  final id = DateTime.now().microsecondsSinceEpoch.toString();
  final safe = name.replaceAll(RegExp(r'[^\w\u0600-\u06FF.\- ]'), '_');
  final path = '${folder.path}/$id-$safe';
  await File(path).writeAsBytes(bytes, flush: true);

  final kind = kindOf(name);
  var text = '';
  if (kind == 'text') {
    text = _clip(utf8.decode(bytes, allowMalformed: true));
  } else if (kind == 'zip') {
    text = textFromZip(bytes);
  }

  return DeptFile(
    id: id,
    deptId: deptId,
    name: name,
    kind: kind,
    path: path,
    bytes: bytes.length,
    text: text,
  );
}

/// أقصى حجم بينبعت كمرفق للمزوّد — الباقي بينذكر بالاسم بس.
const int maxMediaBytes = 4 * 1024 * 1024;

Future<Uint8List?> readBytes(String path) async {
  try {
    final f = File(path);
    if (!await f.exists()) return null;
    final len = await f.length();
    if (len > maxMediaBytes) return null;
    return await f.readAsBytes();
  } catch (_) {
    return null;
  }
}

String base64Of(Uint8List bytes) => base64Encode(bytes);

String mimeOf(String name) {
  final ext = name.toLowerCase().split('.').last;
  return switch (ext) {
    'png' => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'webp' => 'image/webp',
    'gif' => 'image/gif',
    'heic' => 'image/heic',
    'bmp' => 'image/bmp',
    'mp3' => 'audio/mpeg',
    'wav' => 'audio/wav',
    'm4a' => 'audio/mp4',
    'ogg' || 'opus' => 'audio/ogg',
    'aac' => 'audio/aac',
    'flac' => 'audio/flac',
    _ => 'application/octet-stream',
  };
}
