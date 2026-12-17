import 'package:flutter/material.dart';

const Color kBg = Color(0xFF0B0F14);
const Color kCard = Color(0xFF141A21);
const Color kLine = Color(0xFF26313D);
const Color kText = Color(0xFFF2F5F7);
const Color kDim = Color(0xFF9AA7B4);
const Color kGreen = Color(0xFF35B558);
const Color kAmber = Color(0xFFD29922);
const Color kRed = Color(0xFFDA3633);
const Color kAccent = Color(0xFFE3B341);

ThemeData studioTheme() {
  final base = ThemeData(
    fontFamily: 'Cairo',
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: kBg,
    colorScheme: const ColorScheme.dark(
      primary: kAccent,
      onPrimary: Color(0xFF1A1205),
      secondary: kGreen,
      surface: kCard,
      onSurface: kText,
      error: kRed,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: kText, displayColor: kText),
    appBarTheme: const AppBarTheme(
      backgroundColor: kBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          color: kText, fontSize: 20, fontWeight: FontWeight.w700),
      iconTheme: IconThemeData(color: kText),
    ),
    cardTheme: CardThemeData(
      color: kCard,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: kLine),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: kCard,
      selectedColor: kAccent.withValues(alpha: 0.2),
      side: const BorderSide(color: kLine),
      labelStyle: const TextStyle(color: kText, fontSize: 12.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      iconColor: kDim,
      collapsedIconColor: kDim,
      textColor: kText,
      collapsedTextColor: kText,
    ),
    dividerColor: kLine,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF0F151C),
      hintStyle: const TextStyle(color: kDim),
      labelStyle: const TextStyle(color: kDim),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kLine),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kLine),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kAccent),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: kAccent,
        foregroundColor: const Color(0xFF1A1205),
        minimumSize: const Size.fromHeight(52),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: kText,
        side: const BorderSide(color: kLine),
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Color(0xFF1C242E),
      contentTextStyle: TextStyle(color: kText),
      behavior: SnackBarBehavior.floating,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF0E141B),
      indicatorColor: kAccent.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 12, color: kText)),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? kAccent : kDim)),
    ),
  );
}
