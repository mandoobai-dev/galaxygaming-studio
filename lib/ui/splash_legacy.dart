// شاشة البداية القديمة محفوظة كاملة بطلب إبراهيم 2026-12-17
// («احفظ الشاشة القديمة ممكن نرجعلها»).
// الاسترجاع بسطر واحد في lib/main.dart: استبدل SplashPage بـ SplashLegacyPage
// (مع استيراد 'ui/splash_legacy.dart' بدل 'ui/splash_page.dart').
// هذا الملف يبقى قابلاً للبناء دائماً حتى يكون الاسترجاع فورياً وآمناً.

import 'dart:async';

import 'package:flutter/material.dart';

import '../main.dart';

/// شاشة البداية: الخمس بلاطات بتطلع وحدة ورا الثانية، والمثلث آخر شي،
/// وكلها بتخلص تحت ١.٥ ثانية.
class SplashLegacyPage extends StatefulWidget {
  final Widget next;
  const SplashLegacyPage({super.key, this.next = const Shell()});

  @override
  State<SplashLegacyPage> createState() => _SplashLegacyPageState();
}

class _SplashLegacyPageState extends State<SplashLegacyPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1150));
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _timer = Timer(const Duration(milliseconds: 1300), _go);
  }

  void _go() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
        PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => widget.next,
      transitionsBuilder: (_, a, __, child) =>
          FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E141B),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                'Galaxy Gaming Studio',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFFF2F5F7),
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: 220,
              height: 220,
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => CustomPaint(
                  painter: _LegacyMarkPainter(_c.value),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// نفس هندسة أيقونة التطبيق: خمس بلاطات أخضر ← ذهبي، ومثلث صغير تحت.
class _LegacyMarkPainter extends CustomPainter {
  final double t; // 0..1
  _LegacyMarkPainter(this.t);

  static const _colors = [
    Color(0xFF2EA043),
    Color(0xFF2EA043),
    Color(0xFFD29922),
    Color(0xFFD29922),
    Color(0xFFE3B341),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final blockW = s * 0.88;
    final tile = blockW * (29 / 173);
    final gap = blockW * (7 / 173);
    final total = tile * 5 + gap * 4;
    final x0 = (s - total) / 2;
    final y0 = s / 2 - tile / 2 - s * 0.02;

    for (var i = 0; i < 5; i++) {
      final start = i * 0.13;
      final local = ((t - start) / 0.30).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final scale = Curves.easeOutBack.transform(local);
      final x = x0 + i * (tile + gap);
      final cx = x + tile / 2;
      final cy = y0 + tile / 2;
      final r = tile / 2 * scale;
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: r * 2, height: r * 2),
        Radius.circular(r * 0.56),
      );
      canvas.drawRRect(rect, Paint()..color = _colors[i]);
    }

    // المثلث آخر شي
    final triStart = 0.68;
    final local = ((t - triStart) / 0.32).clamp(0.0, 1.0);
    if (local > 0) {
      final tw = tile * 0.46 * local;
      final cx = x0 + 4 * tile + 3.5 * gap;
      final ty = y0 + tile + tile * 0.42;
      final path = Path()
        ..moveTo(cx - tw / 2, ty)
        ..lineTo(cx + tw / 2, ty)
        ..lineTo(cx, ty + tw * 0.9)
        ..close();
      canvas.drawPath(path, Paint()..color = const Color(0xFF96A5B4));
    }
  }

  @override
  bool shouldRepaint(_LegacyMarkPainter old) => old.t != t;
}
