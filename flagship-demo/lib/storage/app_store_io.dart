import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// الحفظ الدائم بلا حزم خارجية — الملف الوحيد المسموح له بلمس dart:io.
/// النمط المعتمد في quality-lab/runs/persistence-round-2/DESIGN.md:
/// مجلد خاص بالتطبيق مشتق من تخطيط صندوق الرمل، كتابة ذرّية عبر ملف وسيط،
/// ونسخة الويب (stub) ذاكرة فقط حتى يبقى بناء الويب/اللقطات سليماً.
class AppStore {
  static Future<void> _queue = Future<void>.value();

  static Future<Directory> _dir() async {
    final Directory temp = Directory.systemTemp;
    Directory base;
    if (Platform.isAndroid) {
      base = Directory('${temp.parent.path}/files/studio_store');
    } else if (Platform.isIOS || Platform.isMacOS) {
      base = Directory(
          '${temp.parent.path}/Library/Application Support/studio_store');
    } else if (Platform.isWindows &&
        (Platform.environment['APPDATA'] ?? '').isNotEmpty) {
      base = Directory('${Platform.environment['APPDATA']}/studio_store');
    } else if ((Platform.environment['HOME'] ?? '').isNotEmpty) {
      base = Directory('${Platform.environment['HOME']}/.local/share/studio_store');
    } else {
      base = Directory('${temp.path}/studio_store');
    }
    try {
      await base.create(recursive: true);
      return base;
    } catch (_) {
      // ملاذ أخير متدهور (قد يمسحه النظام) — أفضل من الانهيار.
      final Directory fallback = Directory('${temp.path}/studio_store');
      await fallback.create(recursive: true);
      return fallback;
    }
  }

  static Future<Map<String, dynamic>> load() async {
    try {
      final Directory dir = await _dir();
      final File file = File('${dir.path}/app_data.json');
      if (!await file.exists()) return <String, dynamic>{};
      final String text = await file.readAsString();
      final Object? decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic> && decoded['data'] is Map) {
        return Map<String, dynamic>.from(decoded['data'] as Map);
      }
      return <String, dynamic>{};
    } catch (_) {
      // JSON تالف: نبعده جانباً بدل تدميره بصمت عند أول حفظ.
      try {
        final Directory dir = await _dir();
        final File file = File('${dir.path}/app_data.json');
        if (await file.exists()) {
          await file.rename(
              '${dir.path}/app_data.corrupt-${DateTime.now().millisecondsSinceEpoch}.json');
        }
      } catch (_) {
        // تجاهل: إرجاع خريطة فارغة يكفي لتشغيل اللعبة.
      }
      return <String, dynamic>{};
    }
  }

  static Future<void> save(Map<String, dynamic> data) {
    _queue = _queue.then((_) async {
      try {
        final Directory dir = await _dir();
        final File tmp = File('${dir.path}/app_data.json.tmp');
        final File file = File('${dir.path}/app_data.json');
        await tmp.writeAsString(
          jsonEncode(<String, dynamic>{'version': 1, 'data': data}),
          flush: true,
        );
        try {
          await tmp.rename(file.path);
        } catch (_) {
          if (await file.exists()) await file.delete();
          await tmp.rename(file.path);
        }
      } catch (_) {
        // الحفظ الفاشل لا يجب أن يكسر اللعب أبداً.
      }
    });
    return _queue;
  }
}
