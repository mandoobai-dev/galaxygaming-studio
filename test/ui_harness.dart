// أدوات مشتركة لرسم الشاشات كصور: خط عربي، ثيم التطبيق، وغلاف واحد.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/l10n.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/theme.dart';

// نستخدم خط التطبيق نفسه (Cairo) في الصور المرجعية، وإلا اختلفت أشكال الحروف
// عن الشاشة الحقيقية وظهرت كلمات بمظهر خاطئ.
const String kFontPath = 'assets/fonts/Cairo.ttf';
const String kBoldPath = 'assets/fonts/Cairo.ttf';

String get kIconPath {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && root.isNotEmpty) {
    return '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  }
  return '/tmp/feas/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
}

bool get canRenderGoldens =>
    File(kFontPath).existsSync() && File(kIconPath).existsSync();

Future<void> loadRenderFonts() async {
  final loader = FontLoader('UIFont');
  for (final path in [kFontPath, kBoldPath]) {
    final f = File(path);
    if (!f.existsSync()) continue;
    final bytes = await f.readAsBytes();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
  final icons = FontLoader('MaterialIcons');
  final iconFile = File(kIconPath);
  if (iconFile.existsSync()) {
    final bytes = await iconFile.readAsBytes();
    icons.addFont(Future.value(ByteData.view(bytes.buffer)));
    await icons.load();
  }
}

ThemeData renderTheme() {
  final t = studioTheme();
  const style = TextStyle(fontFamily: 'UIFont');
  return t.copyWith(
    textTheme: t.textTheme.apply(fontFamily: 'UIFont'),
    primaryTextTheme: t.primaryTextTheme.apply(fontFamily: 'UIFont'),
    appBarTheme: t.appBarTheme.copyWith(
        titleTextStyle:
            t.appBarTheme.titleTextStyle?.copyWith(fontFamily: 'UIFont')),
    filledButtonTheme: FilledButtonThemeData(
        style: t.filledButtonTheme.style?.copyWith(
            textStyle: const WidgetStatePropertyAll(TextStyle(
                fontFamily: 'UIFont', fontSize: 16, fontWeight: FontWeight.w700)))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: t.outlinedButtonTheme.style
            ?.copyWith(textStyle: const WidgetStatePropertyAll(style))),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
            textStyle: const TextStyle(fontFamily: 'UIFont'))),
    snackBarTheme: t.snackBarTheme.copyWith(
        contentTextStyle: const TextStyle(fontFamily: 'UIFont', color: kText)),
    inputDecorationTheme: t.inputDecorationTheme.copyWith(
      labelStyle: const TextStyle(color: kDim, fontFamily: 'UIFont'),
      hintStyle: const TextStyle(color: kDim, fontFamily: 'UIFont'),
    ),
  );
}

Widget renderWrap(AppState state, Widget child) => AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        theme: renderTheme(),
        // الاتجاه يتبع اللغة مثل التطبيق نفسه: عربي RTL، إنجليزي LTR.
        home: Directionality(
          textDirection:
              appLanguage == 'en' ? TextDirection.ltr : TextDirection.rtl,
          child: Scaffold(body: SafeArea(child: child)),
        ),
      ),
    );

/// يثبّت حجم الشاشة ويضمن إعادة الضبط بعد الاختبار.
Future<void> setPhone(WidgetTester tester, {double w = 360, double h = 1400}) async {
  // بكسل منطقي = بكسل فعلي، حتى تكون كل صورة ٣٦٠ بكسل عرضًا كما طلب الفيديو.
  tester.view.devicePixelRatio = 1.0;
  await tester.binding.setSurfaceSize(Size(w, h));
  addTearDown(() {
    tester.view.reset();
    tester.binding.setSurfaceSize(null);
  });
}
