import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../main.dart';

/// شاشة البداية (تصحيح بطلب إبراهيم 2026-12-17): صورة اللوغو المعتمدة
/// نفسها تماماً كما هي — GG الذهبي المتشابك واسم Galaxy Gaming Studio
/// والسلوغان Infinite Cosmos. Instant GG. — محفوظة أصلاً داخل التطبيق
/// في assets/splash_logo.png، دون أي إعادة رسم أو تقريب متجهي.
/// الحركة راقية وبسيطة فقط: ظهور تدريجي، وتوهج ذهبي خفيف يتنفس حول
/// اللوغو، وتكبير طفيف جداً (0.98 ← 1.0). المدة نحو ٢.٦ ثانية،
/// واللمس يتخطاها فوراً.
/// الشاشة القديمة محفوظة كاملة في splash_legacy.dart للاسترجاع بسطر واحد
/// (استبدل SplashPage بـ SplashLegacyPage في lib/main.dart مع استيرادها).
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
    final size = MediaQuery.sizeOf(context);
    // عرض اللوغو: أغلب عرض الشاشة، بسقف معقول للشاشات الواسعة،
    // وألا يتجاوز ارتفاعه نحو ثلثي الشاشة.
    final logoWidth =
        math.min(size.width * 0.92, math.min(560.0, size.height * 0.84));
    return Scaffold(
      // أسود الصورة نفسه حتى تندمج حوافها بلا أي مستطيل ظاهر.
      backgroundColor: const Color(0xFF010101),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _go,
        child: Center(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              final t = _c.value;
              // ظهور تدريجي هادئ في النصف الأول تقريباً.
              final fade = Curves.easeOut.transform((t / 0.45).clamp(0.0, 1.0));
              // تكبير طفيف جداً يستقر بهدوء.
              final scale = 0.98 +
                  0.02 * Curves.easeOut.transform((t / 0.7).clamp(0.0, 1.0));
              // توهج ذهبي يتنفس: يصعد ويهبط مرة واحدة بنعومة طوال المدة.
              final breathe = math.sin(t * math.pi);
              return Stack(
                alignment: Alignment.center,
                children: [
                  // هالة التوهج خلف اللوغو، تتنفس بشفافيتها وحجمها.
                  Opacity(
                    opacity: fade * (0.35 + 0.65 * breathe),
                    child: Container(
                      width: logoWidth * (1.04 + 0.05 * breathe),
                      height: logoWidth * (0.86 + 0.04 * breathe),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            Color(0x40D29922),
                            Color(0x14D29922),
                            Color(0x00D29922),
                          ],
                          stops: [0.0, 0.55, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: fade,
                    child: Transform.scale(scale: scale, child: child),
                  ),
                ],
              );
            },
            child: Image.asset(
              'assets/splash_logo.png',
              width: logoWidth,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              semanticLabel: 'Galaxy Gaming Studio',
            ),
          ),
        ),
      ),
    );
  }
}
