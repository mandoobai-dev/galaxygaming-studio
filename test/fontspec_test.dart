// صورة مرجعية للخط: نفس النصوص اللي يشوفها المستخدم، بخط التطبيق نفسه.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:game_studio/theme.dart';

void main() {
  testWidgets('specimen cairo', (tester) async {
    // اختبارات Flutter ما بتحمّل خطوط pubspec تلقائياً — بنحمّله من الملف.
    final bytes = File('assets/fonts/Cairo.ttf').readAsBytesSync();
    final loader = FontLoader('Cairo')
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
    tester.view.physicalSize = const Size(390, 620);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: studioTheme(),
      debugShowCheckedModeBanner: false,
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: Color(0xFF0B0F14),
          body: Padding(
            padding: EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('استوديو الألعاب',
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
                SizedBox(height: 8),
                Text('خمسة أقسام، وأربعة مزوّدين، ومشروع واحد يسير بالترتيب.',
                    style: TextStyle(
                        fontSize: 13, height: 1.7, color: Color(0xFF8B98A5))),
                SizedBox(height: 14),
                Text('توجيهك لهذا القسم',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
                SizedBox(height: 6),
                Text('اكتب أو تحدّث — يُحفظ وينتقل مع كل إعادة بناء. الأرقام ١٢٣٤٥٦٧٨٩٠.',
                    style: TextStyle(
                        fontSize: 12.5, height: 1.8, color: Color(0xFFB8C2CC))),
                SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: Color(0xFFE3B341),
                        borderRadius: BorderRadius.all(Radius.circular(12))),
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('أعد بناء الكل من البداية',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0B0F14))),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await expectLater(
        find.byType(Scaffold), matchesGoldenFile('goldens/specimen-cairo.png'));
  });
}
