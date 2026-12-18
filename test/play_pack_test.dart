import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/playpack.dart';

void main() {
  test('الحزمة تنزّل ملفات الإصدار وتكتب النصوص وتضغط الكل', () async {
    final dir = await Directory.systemTemp.createTemp('playpack');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    final asked = <String>[];
    final pack = await assemblePlayPack(
      outDir: dir,
      zipName: 'demo-play.zip',
      textFiles: {'listing.md': '# نص الصفحة', 'README.md': 'خطوات الرفع'},
      assetUrls: {
        'app-release.aab': 'https://example.invalid/aab',
        'phone-1.png': 'https://example.invalid/p1',
        'phone-2.png': 'https://example.invalid/broken',
      },
      download: (url, dest) async {
        asked.add(url);
        if (url.endsWith('broken')) return false;
        await dest.writeAsBytes([1, 2, 3, 4], flush: true);
        return true;
      },
    );

    expect(asked.length, 3);
    expect(pack.files, containsAll(['app-release.aab', 'phone-1.png', 'listing.md', 'README.md']));
    // ملف فشل تنزيله لا يدخل الزيب، ويُذكر بالاسم حتى يعرف المستخدم ما نقص.
    expect(pack.failed, ['phone-2.png']);
    expect(pack.files, isNot(contains('phone-2.png')));

    final zipFile = File(pack.zipPath);
    expect(zipFile.existsSync(), isTrue);
    final decoded = ZipDecoder().decodeBytes(zipFile.readAsBytesSync());
    final names = decoded.files.map((f) => f.name).toList();
    expect(names, containsAll(['app-release.aab', 'phone-1.png', 'listing.md']));
    expect(names, isNot(contains('phone-2.png')));
    expect(decoded.files.length, pack.files.length);
  });

  test('أسماء الملفات تُنقّى من المسارات', () {
    expect(safeFileName('games/demo/app.aab'), 'app.aab');
    expect(safeFileName('../../etc/passwd'), 'passwd');
    expect(safeFileName('  '), '');
    expect(safeFileName('phone-1.png'), 'phone-1.png');
  });
}
