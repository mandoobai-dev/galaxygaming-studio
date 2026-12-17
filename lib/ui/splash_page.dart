import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../main.dart';

/// شاشة البداية الجديدة (اعتمدها إبراهيم 2026-12-17): لوغو GG المتشابك
/// يُرسم بخط ذهبي متوهج، ثم يظهر الاسم الكامل، ثم السلوغان، وتوهج
/// أخير هادئ. المدة كلها نحو ٢.٦ ثانية، واللمس يتخطاها فوراً.
/// الشاشة القديمة محفوظة كاملة في splash_legacy.dart للاسترجاع بسطر واحد.
class SplashPage extends StatefulWidget {
  final Widget next;
  const SplashPage({super.key, this.next = const Shell()});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400));
  Timer? _timer;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _timer = Timer(const Duration(milliseconds: 2600), _go);
  }

  void _go() {
    if (!mounted || _gone) return;
    _gone = true;
    _timer?.cancel();
    Navigator.of(context).pushReplacement(PageRouteBuilder(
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
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _go,
        child: Center(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              final nameT =
                  Curves.easeOut.transform(((t - 0.55) / 0.25).clamp(0.0, 1.0));
              final sloganT =
                  Curves.easeOut.transform(((t - 0.75) / 0.25).clamp(0.0, 1.0));
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 260,
                    height: 150,
                    child: CustomPaint(painter: _GgPainter(t)),
                  ),
                  const SizedBox(height: 18),
                  Opacity(
                    opacity: nameT,
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1 - nameT)),
                      child: const Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          'Galaxy Gaming Studio',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFFF2F5F7),
                            fontSize: 27,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Opacity(
                    opacity: sloganT,
                    child: Transform.translate(
                      offset: Offset(0, 10 * (1 - sloganT)),
                      child: const Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          'Infinite Cosmos. Instant GG.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF9AA7B4),
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// لوغو GG المتشابك مرسوم متجهياً بخط واحد انسيابي لكل حرف،
/// يُكشف تدريجياً كأنه يُرسم الآن، مع توهج ذهبي يهدأ في النهاية.
class _GgPainter extends CustomPainter {
  final double t; // 0..1
  _GgPainter(this.t);

  // مسارا الحرفين في فضاء تصميم 320×170، يتشابكان في الوسط.
  static Path _leftG() => Path()
    ..moveTo(150, 42)
    ..cubicTo(118, 10, 58, 14, 34, 52)
    ..cubicTo(12, 88, 26, 136, 66, 152)
    ..cubicTo(102, 166, 140, 148, 158, 116)
    ..lineTo(178, 80)
    ..cubicTo(186, 64, 168, 52, 154, 66)
    ..lineTo(112, 112);

  static Path _rightG() => Path()
    ..moveTo(170, 42)
    ..cubicTo(202, 10, 262, 14, 286, 52)
    ..cubicTo(308, 88, 294, 136, 254, 152)
    ..cubicTo(218, 166, 180, 148, 162, 116)
    ..lineTo(142, 80)
    ..cubicTo(134, 64, 152, 52, 166, 66)
    ..lineTo(208, 112);

  Path _partial(Path path, double fraction) {
    if (fraction >= 1) return path;
    final out = Path();
    for (final metric in path.computeMetrics()) {
      out.addPath(
          metric.extractPath(0, metric.length * fraction), Offset.zero);
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 320, size.height / 170);
    canvas.translate(
        (size.width - 320 * scale) / 2, (size.height - 170 * scale) / 2);
    canvas.scale(scale);

    // الرسم يكتمل عند 0.55، ثم توهج أخير يتنفس بهدوء حتى النهاية.
    final draw = Curves.easeInOut.transform((t / 0.55).clamp(0.0, 1.0));
    final glowPhase = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
    final glow = 0.35 + 0.65 * math.sin(glowPhase * math.pi);

    final rect = const Rect.fromLTWH(0, 0, 320, 170);
    final shader = const LinearGradient(
      colors: [Color(0xFFE3B341), Color(0xFFD29922), Color(0xFFF0C75E)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(rect);

    for (final path in [_leftG(), _rightG()]) {
      final partial = _partial(path, draw);
      // طبقة توهج خارجية
      canvas.drawPath(
        partial,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 15
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFD29922).withValues(alpha: 0.28 * glow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      // الخط الذهبي نفسه
      canvas.drawPath(
        partial,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 13
          ..strokeCap = StrokeCap.round
          ..shader = shader,
      );
    }
  }

  @override
  bool shouldRepaint(_GgPainter old) => old.t != t;
}
