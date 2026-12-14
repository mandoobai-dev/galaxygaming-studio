import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:game_studio/theme.dart';

Future<void> _load(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  for (final e in const {
    'Cairo': 'test/fonts/Cairo.ttf',
    'Tajawal': 'test/fonts/Tajawal-Regular.ttf',
    'IBM Plex Sans Arabic': 'test/fonts/IBMPlexSansArabic-Regular.ttf',
    'Almarai': 'test/fonts/Almarai-Regular.ttf',
  }.entries) {
    testWidgets('specimen ${e.key}', (tester) async {
      await _load(e.key, e.value);
      tester.view.physicalSize = const Size(390, 620);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: studioTheme(),
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: const Color(0xFF0B0F14),
            body: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  Text('استوديو الألعاب',
                      style: TextStyle(
                          fontFamily: e.key,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                  const SizedBox(height: 8),
                  Text('خمسة أقسام، وأربعة مزوّدين، ومشروع واحد يسير بالترتيب.',
                      style: TextStyle(
                          fontFamily: e.key,
                          fontSize: 13,
                          height: 1.7,
                          color: const Color(0xFF8B98A5))),
                  const SizedBox(height: 14),
                  Text('توجيهك لهذا القسم',
                      style: TextStyle(
                          fontFamily: e.key,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  const SizedBox(height: 6),
                  Text('اكتب أو تحدّث — يُحفظ وينتقل مع كل إعادة بناء. الأرقام ١٢٣٤٥٦٧٨٩٠.',
                      style: TextStyle(
                          fontFamily: e.key,
                          fontSize: 12.5,
                          height: 1.8,
                          color: const Color(0xFFB8C2CC))),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE3B341),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('أعد بناء الكل من البداية',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontFamily: e.key,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0B0F14))),
                  ),
                ],
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 50));
      final slug = e.key.toLowerCase().replaceAll(' ', '-');
      await expectLater(find.byType(Scaffold),
          matchesGoldenFile('goldens/specimen-$slug.png'));
    });
  }
}
