// المخطط (Blueprint): بطاقة صغيرة ثابتة الشكل تُعتمد قبل أي كود.
// الفكرة من دراسة Dyad: بدل أن يخترع كل قسم شكله، يُثبَّت الشكل مرة واحدة
// في ملف سمة واحد، وكل شاشة تأخذ المخطط وسطرها فقط.

import 'dart:convert';

/// اتجاهات التصميم المسموحة — قائمة مغلقة، لا نص حر.
const List<String> blueprintDirections = [
  'داكن هادئ', // l10n:data
  'فاتح نظيف', // l10n:data
  'ملوّن مرح', // l10n:data
  'رصين مهني', // l10n:data
];

/// أنواع القوالب — قائمة مغلقة.
const List<String> blueprintTemplates = [
  'لعبة', // l10n:data
  'تطبيق', // l10n:data
  'أداة', // l10n:data
];

class BlueprintScreen {
  final String name;
  final String purpose;
  const BlueprintScreen({required this.name, required this.purpose});

  Map<String, dynamic> toJson() => {'name': name, 'purpose': purpose};
  factory BlueprintScreen.fromJson(Map<String, dynamic> j) => BlueprintScreen(
        name: (j['name'] ?? '') as String,
        purpose: (j['purpose'] ?? '') as String,
      );
}

class Blueprint {
  final String appName;
  final String template;
  final String direction;

  /// اللون الأساسي وثلاثة ألوان، بصيغة #RRGGBB.
  final String primary;
  final List<String> palette;

  /// نصف قطر الزوايا ومقياس التباعد بالبكسل.
  final int radius;
  final int spacing;

  /// الشاشات بالترتيب، ولكل واحدة سطر غرض واحد.
  final List<BlueprintScreen> screens;

  /// بديل مضمون لم يُنتجه الموديل — لا يُعتمد كما لو كان مخططًا حقيقيًّا.
  final bool fallback;

  const Blueprint({
    required this.appName,
    required this.template,
    required this.direction,
    required this.primary,
    required this.palette,
    required this.radius,
    required this.spacing,
    required this.screens,
    this.fallback = false,
  });

  Map<String, dynamic> toJson() => {
        'appName': appName,
        'template': template,
        'direction': direction,
        'primary': primary,
        'palette': palette,
        'radius': radius,
        'spacing': spacing,
        'screens': [for (final s in screens) s.toJson()],
        'fallback': fallback,
      };

  factory Blueprint.fromJson(Map<String, dynamic> j) => Blueprint(
        appName: (j['appName'] ?? '') as String,
        template: (j['template'] ?? '') as String,
        direction: (j['direction'] ?? '') as String,
        primary: (j['primary'] ?? '') as String,
        palette: [
          for (final c in (j['palette'] as List? ?? const [])) c.toString()
        ],
        radius: (j['radius'] as num?)?.toInt() ?? 16,
        spacing: (j['spacing'] as num?)?.toInt() ?? 8,
        screens: [
          for (final s in (j['screens'] as List? ?? const []))
            if (s is Map) BlueprintScreen.fromJson(Map<String, dynamic>.from(s)),
        ],
        // ترحيل السجلات القديمة: غرض شاشة أطول من الحد يعني بديلًا مخزَّنًا
        // قبل أن نعرف أن نميّزه — يُعامل بديلًا، ولا يُعتمد كما هو.
        fallback: (j['fallback'] ?? false) as bool ||
            ((j['screens'] as List? ?? const []).any((s) =>
                s is Map &&
                (s['purpose']?.toString().length ?? 0) > maxPurposeLength)),
      );

  Blueprint copyWith({
    String? appName,
    String? template,
    String? direction,
    String? primary,
    List<String>? palette,
    int? radius,
    int? spacing,
    List<BlueprintScreen>? screens,
  }) =>
      Blueprint(
        appName: appName ?? this.appName,
        template: template ?? this.template,
        direction: direction ?? this.direction,
        primary: primary ?? this.primary,
        palette: palette ?? this.palette,
        radius: radius ?? this.radius,
        spacing: spacing ?? this.spacing,
        screens: screens ?? this.screens,
        fallback: fallback,
      );

  /// مخطط بديل حين لا يرجع الموديل JSON صالحًا — موسوم بأنه بديل، ولا يُعتمد.
  /// غرض الشاشة سطر واحد دائمًا: لا يجوز أن يحمل نصّ الطلب كله.
  static Blueprint fallbackFor(String title, String type, String idea) => Blueprint(
        appName: title.isEmpty ? 'بلا اسم' : title, // l10n:data
        template: blueprintTemplates.contains(type) ? type : blueprintTemplates[1],
        direction: blueprintDirections[0],
        primary: '#1E90FF',
        palette: const ['#0A1F44', '#1E90FF', '#00BFA5'],
        radius: 16,
        spacing: 8,
        screens: [
          BlueprintScreen(
              // l10n:data
              name: 'الشاشة الرئيسية',
              // l10n:data
              purpose: oneLine(idea)),
        ],
        fallback: true,
      );

  /// أقصى طول لغرض شاشة: سطر واحد. ما زاد يُقصّ.
  static const int maxPurposeLength = 120;

  /// سطر واحد قصير من نصّ طويل: أول جملة، وبحد أقصى ٩٠ محرفًا.
  static String oneLine(String text) {
    final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (flat.isEmpty) return 'ما يفعله المستخدم أولًا'; // l10n:data
    final cut = flat.split(RegExp('[.!?\\u061F]')).first.trim();
    final base = cut.isEmpty ? flat : cut;
    return base.length <= 90 ? base : '${base.substring(0, 90)}…';
  }

  /// نص قصير يُعطى لكل قسم: الشكل المتفق عليه، بلا حرية اختراع.
  String get summary => [
        // l10n:content — مطالبة مزوّد
        'المخطط المعتمد: «$appName» — قالب $template — اتجاه $direction.',
        // l10n:content
        'اللون الأساسي $primary، والألوان $palette، وزوايا $radius، وتباعد $spacing.',
        // l10n:content
        'الشاشات بالترتيب: ${screens.map((s) => '${s.name} (${s.purpose})').join(' ← ')}.',
        // l10n:content
        'ابنِ هذه الشاشات وحدها، ولكل شاشة وظيفة ظاهرة تحقق غرضها المكتوب؛ لا شاشة زائدة ولا غرض بلا تنفيذ.',
      ].join(' ');

  /// واجهة ملف السمة بالحرف — تُعطى لكل قسم يكتب كودًا، فلا يخترع عضوًا
  /// غير موجود (AppTheme.light/dark كانت اختراعًا). مشتقّة من نفس القيم.
  String themeInterface() {
    final colors = [primary, ...palette];
    final b = StringBuffer();
    b.writeln('class AppTheme {');
    b.writeln('  static const Color primary; // ${colors.first}');
    for (var i = 0; i < colors.length && i < 4; i++) {
      b.writeln('  static const Color color$i; // ${colors[i]}');
    }
    b.writeln('  static const double radius; // $radius');
    b.writeln('  static const double gap; // $spacing');
    b.writeln('  static const String direction; // \"$direction\"');
    // l10n:content — واجهة كود مولَّد
    b.writeln('  static ThemeData theme(); // السمة الوحيدة الجاهزة');
    b.writeln('}');
    return b.toString().trimRight();
  }

  /// ملف السمة الواحد الذي تستورده كل الشاشات.
  String themeFile() {
    final colors = [primary, ...palette];
    final b = StringBuffer();
    // l10n:content — كود مولّد
    b.writeln('// ملف السمة المولَّد من المخطط المعتمد. لا تُعدّله يدويًّا.');
    b.writeln("import 'package:flutter/material.dart';");
    b.writeln();
    b.writeln('class AppTheme {');
    b.writeln('  static const Color primary = Color(0xFF${_hex(colors.first)});');
    for (var i = 0; i < colors.length && i < 4; i++) {
      b.writeln('  static const Color color$i = Color(0xFF${_hex(colors[i])});');
    }
    b.writeln('  static const double radius = ${radius.toDouble()};');
    b.writeln('  static const double gap = ${spacing.toDouble()};');
    b.writeln('  static const String direction = ${jsonEncode(direction).replaceAll(r'$', r'\$')};');
    b.writeln();
    b.writeln('  static ThemeData theme() => ThemeData(');
    b.writeln('        colorScheme: ColorScheme.fromSeed(seedColor: primary),');
    b.writeln('        cardTheme: CardThemeData(');
    b.writeln('          shape: RoundedRectangleBorder(');
    b.writeln('            borderRadius: BorderRadius.circular(radius),');
    b.writeln('          ),');
    b.writeln('        ),');
    b.writeln('        listTileTheme: ListTileThemeData(');
    b.writeln('          contentPadding: EdgeInsets.symmetric(horizontal: gap * 2),');
    b.writeln('        ),');
    b.writeln('      );');
    b.writeln('}');
    return b.toString();
  }

  String _hex(String c) {
    final v = c.replaceAll('#', '').trim().toUpperCase();
    if (v.length == 6 && RegExp(r'^[0-9A-F]{6}$').hasMatch(v)) return v;
    return '1E90FF';
  }
}
