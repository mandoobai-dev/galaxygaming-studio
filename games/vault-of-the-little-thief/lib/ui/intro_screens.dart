/// Ivory Museum splash: an emerald vault arch and keyhole, drawn in
/// code. No story screen and no tutorial screen, by design.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'vault_painter.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1100))
      ..forward();
    _timer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) widget.onDone();
    });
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
      backgroundColor: VaultColors.ivory,
      body: MuseumBackdrop(
        child: SafeArea(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onDone,
            child: Center(
              child: FadeTransition(
                opacity: CurvedAnimation(parent: _c, curve: Curves.easeOut),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const VaultArchMark(size: 92),
                    const SizedBox(height: 14),
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Vault of the Little Thief',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: VaultColors.ink,
                          fontFamily: 'serif',
                          fontSize: 40,
                          height: 1.05,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '200 VAULTS · TEN WORLDS · ONE VERY SMALL THIEF',
                      style: TextStyle(
                        color: VaultColors.coral,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2.2,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < 3; i++)
                          Container(
                            width: i == 1 ? 22 : 8,
                            height: 8,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: i == 1
                                  ? VaultColors.coral
                                  : VaultColors.emerald.withOpacity(0.35),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Tap to continue',
                      style: TextStyle(
                        color: VaultColors.ink.withOpacity(0.62),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Warm ivory museum wall with soft arch silhouettes and a coral rule.
class MuseumBackdrop extends StatelessWidget {
  const MuseumBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: CustomPaint(painter: _BackdropPainter())),
        child,
      ],
    );
  }
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = VaultColors.ivory);
    canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, 5), Paint()..color = VaultColors.coral);
    final archColors = [
      VaultColors.emeraldSoft,
      const Color(0xFFF7DFC8),
      VaultColors.lavender,
    ];
    for (var i = 0; i < 3; i++) {
      final w = size.width * 0.34;
      final x = size.width * (0.02 + i * 0.31);
      final top = size.height * (0.30 + (i.isOdd ? 0.10 : 0));
      final path = Path()
        ..moveTo(x, size.height)
        ..lineTo(x, top + w * 0.34)
        ..quadraticBezierTo(x + w / 2, top - w * 0.22, x + w, top + w * 0.34)
        ..lineTo(x + w, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = archColors[i].withOpacity(0.62));
    }
    final dot = Paint()..color = VaultColors.ink.withOpacity(0.05);
    for (var x = 28.0; x < size.width; x += 54) {
      for (var y = 34.0; y < size.height; y += 54) {
        canvas.drawCircle(Offset(x, y), 1.6, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) => false;
}

/// The arch-and-keyhole identity mark, reused across screens.
class VaultArchMark extends StatelessWidget {
  const VaultArchMark({super.key, this.size = 64, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * 0.78,
      height: size,
      child:
          CustomPaint(painter: _ArchMarkPainter(color ?? VaultColors.emerald)),
    );
  }
}

class _ArchMarkPainter extends CustomPainter {
  const _ArchMarkPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(2, size.height)
      ..lineTo(2, size.height * 0.36)
      ..quadraticBezierTo(size.width / 2, -size.height * 0.08, size.width - 2,
          size.height * 0.36)
      ..lineTo(size.width - 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = VaultColors.apricot
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
    final key = Offset(size.width / 2, size.height * 0.48);
    canvas.drawCircle(
        key, size.height * 0.10, Paint()..color = VaultColors.apricot);
    final stem = Path()
      ..moveTo(key.dx - size.height * 0.055, key.dy + size.height * 0.07)
      ..lineTo(key.dx + size.height * 0.055, key.dy + size.height * 0.07)
      ..lineTo(key.dx + size.height * 0.10, key.dy + size.height * 0.30)
      ..lineTo(key.dx - size.height * 0.10, key.dy + size.height * 0.30)
      ..close();
    canvas.drawPath(stem, Paint()..color = VaultColors.apricot);
    for (final fy in [0.30, 0.62, 0.88]) {
      canvas.drawCircle(Offset(8, size.height * fy), 2.6,
          Paint()..color = VaultColors.apricot);
      canvas.drawCircle(Offset(size.width - 8, size.height * fy), 2.6,
          Paint()..color = VaultColors.apricot);
    }
  }

  @override
  bool shouldRepaint(_ArchMarkPainter oldDelegate) =>
      color != oldDelegate.color;
}
