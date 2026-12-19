/// All game art is drawn in code in the Ivory Museum identity: warm
/// ivory halls, deep emerald vault doors, coral alarms and apricot
/// light, with the arch-and-keyhole motif repeated through every room.
/// No image assets anywhere.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/level.dart';
import '../engine/world.dart';
import 'particles.dart';

class VaultColors {
  static const ivory = Color(0xFFF5EFE3);
  static const paper = Color(0xFFFFFBF2);
  static const ink = Color(0xFF123B36);
  static const emerald = Color(0xFF0B5B4C);
  static const emeraldSoft = Color(0xFFDCEEE6);
  static const coral = Color(0xFFFF6B57);
  static const apricot = Color(0xFFF4B860);
  static const lavender = Color(0xFFDCD6F2);
  static const sky = Color(0xFFD7EAF2);

  // Semantic aliases kept for existing call sites.
  static const bgDeep = ivory;
  static const bgMid = emeraldSoft;
  static const stone = emerald;
  static const stoneDark = ink;
  static const stoneLight = Color(0xFF3E7D6D);
  static const gold = coral;
  static const goldBright = apricot;
  static const goldDark = Color(0xFFC94F3D);
  static const teal = emerald;
  static const cloak = emerald;
  static const danger = coral;
  static const cream = ink;
}

/// Per-world museum palettes so the ten worlds never repeat one colour
/// story. The first three levels keep their hand-tuned shades.
class LevelPalette {
  const LevelPalette(this.top, this.bottom, this.arch, this.accent);
  final Color top;
  final Color bottom;
  final Color arch;
  final Color accent;

  static const List<LevelPalette> _worlds = [
    // 1 Golden Vaults
    LevelPalette(Color(0xFFF7F3E8), Color(0xFFDCEEE6), Color(0xFFBFDCD0),
        VaultColors.emerald),
    // 2 Crystal Caves
    LevelPalette(Color(0xFFEFF7FA), Color(0xFFD8EDF5), Color(0xFFB9DCEC),
        Color(0xFF2E7FA8)),
    // 3 Sky Fortress
    LevelPalette(Color(0xFFFFF6E8), Color(0xFFF3E2C8), Color(0xFFE8CBA4),
        Color(0xFFC47B3A)),
    // 4 Midnight Museum
    LevelPalette(Color(0xFFF1EEFA), Color(0xFFDDD8F0), Color(0xFFC9C2E6),
        Color(0xFF7A6FC0)),
    // 5 Desert Tombs
    LevelPalette(Color(0xFFFBF0DC), Color(0xFFF0DDB8), Color(0xFFE2C48F),
        Color(0xFFB06A2A)),
    // 6 Ocean Vaults
    LevelPalette(Color(0xFFEAF6F4), Color(0xFFCDE8E2), Color(0xFFA8D4CC),
        Color(0xFF1F7A72)),
    // 7 Forest Ruins
    LevelPalette(Color(0xFFF2F7E8), Color(0xFFDEEFDA), Color(0xFFBFDDB4),
        Color(0xFF4E8A4A)),
    // 8 Volcano Forge
    LevelPalette(Color(0xFFFDF0E9), Color(0xFFF7DCD4), Color(0xFFF0BBA8),
        Color(0xFFC24B3A)),
    // 9 Frost Gallery
    LevelPalette(Color(0xFFF4FAFD), Color(0xFFE2F0F8), Color(0xFFC4DFEF),
        Color(0xFF6FA8C8)),
    // 10 Royal Crown Vaults
    LevelPalette(Color(0xFFFAF2FB), Color(0xFFEADFF2), Color(0xFFD6BEE6),
        Color(0xFF8A5FA8)),
  ];

  static LevelPalette forLevel(int id) {
    if (id == 2) {
      return const LevelPalette(Color(0xFFFFF3DF), Color(0xFFF7DFC8),
          Color(0xFFF0C9A8), VaultColors.coral);
    }
    if (id == 3) return _worlds[3];
    return _worlds[((id - 1) ~/ 20).clamp(0, _worlds.length - 1)];
  }
}

class VaultPainter extends CustomPainter {
  VaultPainter(
      {required this.world, required this.particles, this.shake = Offset.zero});

  /// Small impact offset supplied by the game screen (juice).
  final Offset shake;

  final World world;
  final ParticleSystem particles;

  Rect _visible = const Rect.fromLTWH(0, 0, kWorldWidth, kWorldHeight);

  LevelDef get level => world.level;
  double get t => world.time;

  /// Visible world rect for a canvas of [size]: the whole 960x540 room
  /// always fits, and wider/taller screens simply reveal more museum
  /// hall around it. The picture is never stretched and never cropped,
  /// so physics, jumps and traps look identical on every phone while
  /// the game fills the full screen edge to edge.
  static Rect visibleRect(Size size) {
    final scale =
        math.min(size.width / kWorldWidth, size.height / kWorldHeight);
    final w = size.width / scale;
    final h = size.height / scale;
    return Rect.fromLTWH((kWorldWidth - w) / 2, (kWorldHeight - h) / 2, w, h);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale =
        math.min(size.width / kWorldWidth, size.height / kWorldHeight);
    final dx = (size.width - kWorldWidth * scale) / 2;
    final dy = (size.height - kWorldHeight * scale) / 2;
    canvas.save();
    canvas.translate(dx + shake.dx, dy + shake.dy);
    canvas.scale(scale);
    _visible = visibleRect(size);
    canvas.clipRect(_visible);

    _background(canvas);
    for (final secret in level.secrets) {
      _secretAlcove(canvas, secret);
    }
    _tracks(canvas);
    for (final p in level.platforms) {
      _platform(canvas, p.box);
    }
    for (var i = 0; i < level.movers.length; i++) {
      _mover(canvas, world.moverBox(i));
    }
    for (final c in world.crumbling) {
      _crumbling(canvas, c);
    }
    for (final s in level.spikes) {
      _spikes(canvas, s.box);
    }
    for (final f in world.fallers) {
      _faller(canvas, f);
    }
    for (final laser in level.lasers) {
      _laser(canvas, laser);
    }
    for (var i = 0; i < level.checkpoints.length; i++) {
      _checkpoint(
          canvas, level.checkpoints[i], world.activatedCheckpoints.contains(i));
    }
    _exit(canvas);
    for (var i = 0; i < level.gold.length; i++) {
      if (!world.collectedGold.contains(i)) {
        _coin(canvas, world.goldPositions[i][0], world.goldPositions[i][1], i);
      }
    }
    for (var i = 0; i < level.treasures.length; i++) {
      if (!world.collectedTreasures.contains(i)) {
        _treasure(canvas, level.treasures[i]);
      }
    }
    for (final saw in level.saws) {
      _saw(canvas, saw);
    }
    for (final pen in level.pendulums) {
      _pendulum(canvas, pen);
    }
    for (final pad in level.springs) {
      _spring(canvas, pad);
    }
    for (final door in level.doors) {
      _door(canvas, door);
    }
    for (var i = 0; i < level.keys.length; i++) {
      if (!world.collectedKeys.contains(i)) _key(canvas, level.keys[i]);
    }
    for (final g in world.guards) {
      _guard(canvas, g);
    }
    for (final l in world.lanterns) {
      _lanternGuard(canvas, l);
    }
    if (world.shieldActive && !world.completed) {
      canvas.drawCircle(
        Offset(world.centerX, world.centerY),
        34 + 3 * math.sin(t * 4),
        Paint()
          ..color = VaultColors.apricot.withOpacity(0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    if (!world.completed) _thief(canvas);
    _particles(canvas);
    _vignette(canvas);
    canvas.restore();
  }

  // ---- background ---------------------------------------------------------
  void _background(Canvas canvas) {
    final rect = _visible.inflate(4);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            LevelPalette.forLevel(level.id).top,
            LevelPalette.forLevel(level.id).bottom
          ],
        ).createShader(rect),
    );
    // Distant arches.
    final archPaint = Paint()
      ..color = LevelPalette.forLevel(level.id).arch.withOpacity(0.55);
    for (var i = -2; i < 6; i++) {
      final x = 70.0 + i * 240;
      final path = Path()
        ..moveTo(x, 540)
        ..lineTo(x, 210)
        ..quadraticBezierTo(x + 85, 90, x + 170, 210)
        ..lineTo(x + 170, 540)
        ..close();
      canvas.drawPath(path, archPaint);
    }
    // Brick seams.
    final seam = Paint()
      ..color = VaultColors.ink.withOpacity(0.045)
      ..strokeWidth = 1.4;
    for (var y = -44.0; y < _visible.bottom + 44; y += 44) {
      canvas.drawLine(
          Offset(_visible.left - 4, y), Offset(_visible.right + 4, y), seam);
    }
    for (var row = -2; row < 14; row++) {
      final y = 56.0 + row * 44;
      final offset = row.isEven ? 0.0 : 44.0;
      for (var x = offset - 176; x < _visible.right + 88; x += 88) {
        canvas.drawLine(Offset(x, y), Offset(x, y + 44), seam);
      }
    }
    // Glowing vault window.
    const windowCenter = Offset(480, 118);
    canvas.drawCircle(
      windowCenter,
      86,
      Paint()
        ..shader = RadialGradient(colors: [
          VaultColors.apricot.withOpacity(0.30),
          VaultColors.gold.withOpacity(0.0),
        ]).createShader(Rect.fromCircle(center: windowCenter, radius: 86)),
    );
    canvas.drawCircle(
        windowCenter,
        34,
        Paint()
          ..color = VaultColors.emerald.withOpacity(0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
    canvas.drawCircle(
        windowCenter,
        22,
        Paint()
          ..color = VaultColors.coral.withOpacity(0.30)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    // Torches.
    _torch(canvas, 92, 150);
    _torch(canvas, 868, 150);
    _torch(canvas, 480, 66);
  }

  void _torch(Canvas canvas, double x, double y) {
    final flicker = 0.85 + 0.15 * math.sin(t * 11 + x);
    canvas.drawCircle(
      Offset(x, y),
      74 * flicker,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFF9A3C).withOpacity(0.28),
          const Color(0xFFFF9A3C).withOpacity(0.0),
        ]).createShader(Rect.fromCircle(center: Offset(x, y), radius: 74)),
    );
    canvas.drawRect(Rect.fromLTWH(x - 3, y + 6, 6, 26),
        Paint()..color = const Color(0xFF5A4028));
    final flame = Path()
      ..moveTo(x - 8, y + 8)
      ..quadraticBezierTo(
          x - 9, y - 8, x + math.sin(t * 9 + x) * 3, y - 20 * flicker)
      ..quadraticBezierTo(x + 9, y - 8, x + 8, y + 8)
      ..close();
    canvas.drawPath(flame, Paint()..color = const Color(0xFFFF9A3C));
    canvas.drawCircle(
        Offset(x, y), 4.6, Paint()..color = VaultColors.goldBright);
  }

  // ---- geometry -----------------------------------------------------------
  void _tracks(Canvas canvas) {
    final track = Paint()
      ..color = VaultColors.gold.withOpacity(0.22)
      ..strokeWidth = 2.4;
    for (final m in level.movers) {
      _dashedLine(canvas, Offset(m.x + m.w / 2, m.y + m.h / 2),
          Offset(m.x + m.dx + m.w / 2, m.y + m.dy + m.h / 2), track);
    }
    for (final s in level.saws) {
      if (s.dx != 0 || s.dy != 0) {
        _dashedLine(canvas, Offset(s.cx, s.cy),
            Offset(s.cx + s.dx, s.cy + s.dy), track);
      }
    }
  }

  void _dashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
    final total = (b - a).distance;
    if (total < 1) return;
    final dir = (b - a) / total;
    for (var d = 0.0; d < total; d += 14) {
      canvas.drawLine(a + dir * d, a + dir * math.min(d + 7, total), paint);
    }
  }

  void _platform(Canvas canvas, Aabb box) {
    final rect = Rect.fromLTWH(box.x, box.y, box.w, box.h);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            VaultColors.stoneLight,
            VaultColors.stone,
            VaultColors.stoneDark
          ],
        ).createShader(rect),
    );
    // Stone block seams.
    final seam = Paint()
      ..color = Colors.white.withOpacity(0.20)
      ..strokeWidth = 1.2;
    for (var x = box.x + 42; x < box.right - 4; x += 42) {
      canvas.drawLine(Offset(x, box.y + 3), Offset(x, box.bottom - 2), seam);
    }
    if (box.h > 34) {
      canvas.drawLine(Offset(box.x + 2, box.y + 30),
          Offset(box.right - 2, box.y + 30), seam);
    }
    // Golden top edge (the walkable surface reads instantly).
    canvas.drawRect(Rect.fromLTWH(box.x, box.y, box.w, 4),
        Paint()..color = VaultColors.coral);
    canvas.drawRect(Rect.fromLTWH(box.x, box.y + 4, box.w, 2),
        Paint()..color = VaultColors.apricot.withOpacity(0.9));
    canvas.drawRect(
      rect,
      Paint()
        ..color = Colors.black.withOpacity(0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  void _mover(Canvas canvas, Aabb box) {
    final rect = Rect.fromLTWH(box.x, box.y, box.w, box.h);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(5)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [VaultColors.apricot, Color(0xFFD98E3B)],
        ).createShader(rect),
    );
    canvas.drawRect(Rect.fromLTWH(box.x, box.y, box.w, 4),
        Paint()..color = VaultColors.emerald);
    final rivet = Paint()..color = VaultColors.goldBright;
    for (final fx in [0.12, 0.5, 0.88]) {
      canvas.drawCircle(
          Offset(box.x + box.w * fx, box.y + box.h - 5), 2.4, rivet);
    }
    // Hanging chains.
    final chain = Paint()
      ..color = const Color(0xFF9AA3B8).withOpacity(0.55)
      ..strokeWidth = 2;
    _dashedLine(
        canvas, Offset(box.x + 8, box.y), Offset(box.x + 8, box.y - 30), chain);
    _dashedLine(canvas, Offset(box.right - 8, box.y),
        Offset(box.right - 8, box.y - 30), chain);
  }

  void _spikes(Canvas canvas, Aabb box) {
    final paint = Paint()..color = const Color(0xFFC7CEDD);
    final shade = Paint()..color = const Color(0xFF7E879C);
    const spikeW = 16.0;
    final count = (box.w / spikeW).ceil();
    for (var i = 0; i < count; i++) {
      final x = box.x + i * spikeW;
      final path = Path()
        ..moveTo(x, box.bottom)
        ..lineTo(x + spikeW / 2, box.y)
        ..lineTo(x + spikeW, box.bottom)
        ..close();
      canvas.drawPath(path, paint);
      final half = Path()
        ..moveTo(x + spikeW / 2, box.y)
        ..lineTo(x + spikeW, box.bottom)
        ..lineTo(x + spikeW / 2, box.bottom)
        ..close();
      canvas.drawPath(half, shade);
    }
    canvas.drawRect(Rect.fromLTWH(box.x, box.bottom - 3, box.w, 3),
        Paint()..color = VaultColors.goldDark);
  }

  void _saw(Canvas canvas, SawDef saw) {
    // Travel track: the whole range is visible before you commit.
    if (saw.dx != 0 || saw.dy != 0) {
      canvas.drawLine(
        Offset(saw.cx, saw.cy),
        Offset(saw.cx + saw.dx, saw.cy + saw.dy),
        Paint()
          ..color = VaultColors.danger.withOpacity(0.35)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
      for (final end in [
        Offset(saw.cx, saw.cy),
        Offset(saw.cx + saw.dx, saw.cy + saw.dy),
      ]) {
        canvas.drawCircle(
            end, 4, Paint()..color = VaultColors.danger.withOpacity(0.55));
      }
    }
    final c = saw.centerAt(t);
    final center = Offset(c.x, c.y);
    canvas.drawCircle(
      center,
      saw.r + 12,
      Paint()
        ..shader = RadialGradient(colors: [
          VaultColors.danger.withOpacity(0.20),
          VaultColors.danger.withOpacity(0.0),
        ]).createShader(Rect.fromCircle(center: center, radius: saw.r + 12)),
    );
    const teeth = 12;
    final rot = t * 9;
    final path = Path();
    for (var i = 0; i < teeth * 2; i++) {
      final angle = rot + i * math.pi / teeth;
      final r = i.isEven ? saw.r : saw.r * 0.78;
      final p = center + Offset(math.cos(angle) * r, math.sin(angle) * r);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFD5DBE8));
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF6E778C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawCircle(
        center, saw.r * 0.34, Paint()..color = VaultColors.stoneDark);
    canvas.drawCircle(
        center, saw.r * 0.16, Paint()..color = VaultColors.danger);
  }

  void _laser(Canvas canvas, LaserDef laser) {
    final a = Offset(laser.x1, laser.y1);
    final b = Offset(laser.x2, laser.y2);
    // Emitters.
    for (final p in [a, b]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: p, width: 16, height: 16),
            const Radius.circular(4)),
        Paint()..color = VaultColors.stoneDark,
      );
      canvas.drawCircle(p, 4.5, Paint()..color = VaultColors.gold);
    }
    if (laser.isOn(t)) {
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = VaultColors.danger.withOpacity(0.30)
          ..strokeWidth = 11
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = VaultColors.danger
          ..strokeWidth = 4.4
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = Colors.white
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    } else if (laser.isWarning(t) && (t * 9).floor().isEven) {
      _dashedLine(
        canvas,
        a,
        b,
        Paint()
          ..color = VaultColors.danger.withOpacity(0.65)
          ..strokeWidth = 2,
      );
    }
  }

  void _faller(Canvas canvas, FallerRuntime f) {
    var shakeX = 0.0;
    if (f.state == FallerState.shaking) {
      shakeX = math.sin(t * 72) * 2.4;
    }
    final box = f.box.translate(shakeX, 0);
    final rect = Rect.fromLTWH(box.x, box.y, box.w, box.h);
    // Chain to the ceiling while hanging.
    if (f.state == FallerState.idle || f.state == FallerState.shaking) {
      _dashedLine(
        canvas,
        Offset(box.centerX, 16),
        Offset(box.centerX, box.y),
        Paint()
          ..color = const Color(0xFF9AA3B8).withOpacity(0.6)
          ..strokeWidth = 2.4,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4A5168), Color(0xFF2A3044)],
        ).createShader(rect),
    );
    // Cracks.
    final crack = Paint()
      ..color = Colors.black.withOpacity(0.4)
      ..strokeWidth = 1.4;
    canvas.drawLine(
        Offset(box.x + 8, box.y + 6), Offset(box.x + 18, box.y + 20), crack);
    canvas.drawLine(
        Offset(box.x + 18, box.y + 20), Offset(box.x + 12, box.y + 32), crack);
    canvas.drawLine(Offset(box.right - 9, box.y + 8),
        Offset(box.right - 18, box.y + 24), crack);
    // Warning stripes on the crushing face.
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(box.x, box.bottom - 9, box.w, 9));
    for (var x = box.x - 10; x < box.right + 10; x += 14) {
      final stripe = Path()
        ..moveTo(x, box.bottom)
        ..lineTo(x + 7, box.bottom - 9)
        ..lineTo(x + 14, box.bottom - 9)
        ..lineTo(x + 7, box.bottom)
        ..close();
      canvas.drawPath(stripe, Paint()..color = VaultColors.gold);
    }
    canvas.restore();
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      Paint()
        ..color = Colors.black.withOpacity(0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  void _secretAlcove(Canvas canvas, SecretAlcoveDef secret) {
    final box = secret.box;
    final path = Path()
      ..moveTo(box.x, box.bottom)
      ..lineTo(box.x, box.y + box.h * 0.34)
      ..quadraticBezierTo(
          box.centerX, box.y - box.h * 0.18, box.right, box.y + box.h * 0.34)
      ..lineTo(box.right, box.bottom)
      ..close();
    if (world.upgrades.secretLens > 0) {
      final pulse = 0.20 + 0.10 * math.sin(t * 3.2);
      canvas.drawPath(
        path,
        Paint()
          ..color = VaultColors.apricot.withOpacity(pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14,
      );
    }
    canvas.drawPath(path, Paint()..color = VaultColors.paper.withOpacity(0.55));
    canvas.drawPath(
      path,
      Paint()
        ..color = VaultColors.emerald.withOpacity(0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
    // Keyhole mark: the museum identity in miniature.
    final key = Offset(box.centerX, box.y + 24);
    canvas.drawCircle(
        key, 6, Paint()..color = VaultColors.apricot.withOpacity(0.9));
    final stem = Path()
      ..moveTo(key.dx - 4, key.dy + 4)
      ..lineTo(key.dx + 4, key.dy + 4)
      ..lineTo(key.dx + 7, key.dy + 20)
      ..lineTo(key.dx - 7, key.dy + 20)
      ..close();
    canvas.drawPath(
        stem, Paint()..color = VaultColors.apricot.withOpacity(0.9));
  }

  void _crumbling(Canvas canvas, CrumbleRuntime c) {
    if (c.state == CrumbleState.gone) {
      // Faint dotted outline telegraphs where it will reset.
      final box = c.box;
      _dashedLine(
          canvas,
          Offset(box.x, box.centerY),
          Offset(box.right, box.centerY),
          Paint()
            ..color = VaultColors.coral.withOpacity(0.35)
            ..strokeWidth = 2);
      return;
    }
    var shakeX = 0.0;
    if (c.state == CrumbleState.shaking) {
      shakeX = math.sin(t * 80) * 2.2;
    }
    final box = c.box.translate(shakeX, 0);
    final rect = Rect.fromLTWH(box.x, box.y, box.w, box.h);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(5)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF2C894), Color(0xFFD98E3B)],
        ).createShader(rect),
    );
    canvas.drawRect(Rect.fromLTWH(box.x, box.y, box.w, 4),
        Paint()..color = VaultColors.coral);
    final crack = Paint()
      ..color = VaultColors.ink.withOpacity(0.45)
      ..strokeWidth = 1.5;
    for (final fx in [0.22, 0.5, 0.78]) {
      final x = box.x + box.w * fx;
      canvas.drawLine(
          Offset(x, box.y + 4), Offset(x - 5, box.bottom - 2), crack);
      canvas.drawLine(
          Offset(x - 5, box.y + 9), Offset(x + 4, box.bottom - 3), crack);
    }
  }

  // ---- pickups & exit -----------------------------------------------------
  void _coin(Canvas canvas, double cx, double cy, int index) {
    final bob = math.sin(t * 3 + index * 1.3) * 3;
    final squish = 0.35 + 0.65 * math.cos(t * 4.2 + index).abs();
    final center = Offset(cx, cy + bob);
    canvas.drawCircle(
      center,
      17,
      Paint()
        ..shader = RadialGradient(colors: [
          VaultColors.apricot.withOpacity(0.45),
          VaultColors.gold.withOpacity(0.0),
        ]).createShader(Rect.fromCircle(center: center, radius: 17)),
    );
    canvas.drawOval(
      Rect.fromCenter(center: center, width: 19 * squish, height: 19),
      Paint()..color = const Color(0xFFE8A93D),
    );
    canvas.drawOval(
      Rect.fromCenter(center: center, width: 12.5 * squish, height: 12.5),
      Paint()..color = const Color(0xFFFFD977),
    );
    if (squish > 0.75) {
      canvas.drawCircle(center, 2.6, Paint()..color = const Color(0xFF9A7422));
    }
  }

  void _treasure(Canvas canvas, TreasureDef treasure) {
    final bob = math.sin(t * 2.4) * 4;
    final center = Offset(treasure.cx, treasure.cy + bob);
    final colors = [
      const Color(0xFF2EE6A8),
      const Color(0xFFFF5A76),
      const Color(0xFFB78CFF)
    ];
    final color = colors[(level.id - 1) % colors.length];
    canvas.drawCircle(
      center,
      34,
      Paint()
        ..shader = RadialGradient(colors: [
          color.withOpacity(0.45),
          color.withOpacity(0.0),
        ]).createShader(Rect.fromCircle(center: center, radius: 34)),
    );
    final gem = Path()
      ..moveTo(center.dx, center.dy - 17)
      ..lineTo(center.dx + 13, center.dy - 4)
      ..lineTo(center.dx, center.dy + 18)
      ..lineTo(center.dx - 13, center.dy - 4)
      ..close();
    canvas.drawPath(gem, Paint()..color = color);
    final facet = Path()
      ..moveTo(center.dx, center.dy - 17)
      ..lineTo(center.dx + 13, center.dy - 4)
      ..lineTo(center.dx - 13, center.dy - 4)
      ..close();
    canvas.drawPath(facet, Paint()..color = Colors.white.withOpacity(0.45));
    canvas.drawPath(
      gem,
      Paint()
        ..color = Colors.white.withOpacity(0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    // Sparkles.
    for (var i = 0; i < 3; i++) {
      final a = t * 2 + i * 2.1;
      final p = center + Offset(math.cos(a) * 22, math.sin(a) * 14);
      canvas.drawCircle(p, 2, Paint()..color = Colors.white.withOpacity(0.9));
    }
  }

  void _checkpoint(Canvas canvas, CheckpointDef c, bool active) {
    final base = Offset(c.x, c.feetY);
    canvas.drawLine(
      base,
      Offset(c.x, c.feetY - 52),
      Paint()
        ..color = const Color(0xFF9AA3B8)
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
        Offset(c.x, c.feetY - 54),
        4,
        Paint()
          ..color = active ? VaultColors.goldBright : VaultColors.goldDark);
    final wave = math.sin(t * 6) * 3;
    final flag = Path()
      ..moveTo(c.x, c.feetY - 52)
      ..quadraticBezierTo(
          c.x + 14, c.feetY - 50 + wave, c.x + 27, c.feetY - 44 + wave)
      ..quadraticBezierTo(c.x + 14, c.feetY - 38 + wave, c.x, c.feetY - 34)
      ..close();
    canvas.drawPath(
        flag,
        Paint()
          ..color = active ? const Color(0xFF2EE6A8) : const Color(0xFF5A6478));
    canvas.drawOval(
      Rect.fromCenter(center: base, width: 26, height: 7),
      Paint()..color = Colors.black.withOpacity(0.3),
    );
  }

  void _exit(Canvas canvas) {
    final box = level.exit.box;
    final rect = Rect.fromLTWH(box.x, box.y, box.w, box.h);
    // Glow + arch behind the chest.
    canvas.drawCircle(
      rect.center,
      62,
      Paint()
        ..shader = RadialGradient(colors: [
          VaultColors.apricot.withOpacity(0.42),
          VaultColors.gold.withOpacity(0.0),
        ]).createShader(Rect.fromCircle(center: rect.center, radius: 62)),
    );
    final arch = Path()
      ..moveTo(box.x - 12, box.bottom)
      ..lineTo(box.x - 12, box.y + 16)
      ..quadraticBezierTo(box.centerX, box.y - 30, box.right + 12, box.y + 16)
      ..lineTo(box.right + 12, box.bottom);
    canvas.drawPath(
      arch,
      Paint()
        ..color = VaultColors.emerald.withOpacity(0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    // Chest body.
    final body = Rect.fromLTWH(box.x + 3, box.y + 20, box.w - 6, box.h - 20);
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(5)),
      Paint()..color = VaultColors.emerald,
    );
    // Lid (opens on completion).
    canvas.save();
    canvas.translate(box.x + 3, box.y + 22);
    if (world.completed) canvas.rotate(-0.7);
    final lid = Rect.fromLTWH(0, -18, box.w - 6, 20);
    canvas.drawRRect(
      RRect.fromRectAndCorners(lid,
          topLeft: const Radius.circular(12),
          topRight: const Radius.circular(12)),
      Paint()..color = const Color(0xFF0E6B58),
    );
    canvas.drawRect(Rect.fromLTWH(0, -4, box.w - 6, 5),
        Paint()..color = VaultColors.goldDark);
    canvas.restore();
    // Gold inside when open / spilling coins.
    if (world.completed) {
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(box.centerX, box.y + 20),
            width: box.w - 12,
            height: 14),
        Paint()..color = const Color(0xFFFFD977),
      );
    }
    // Bands + lock.
    canvas.drawRect(Rect.fromLTWH(box.centerX - 4, box.y + 4, 8, box.h - 6),
        Paint()..color = VaultColors.goldDark);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(box.centerX, box.y + 30), width: 15, height: 17),
          const Radius.circular(3)),
      Paint()..color = VaultColors.apricot,
    );
    canvas.drawCircle(Offset(box.centerX, box.y + 28), 3.2,
        Paint()..color = VaultColors.stoneDark);
    canvas.drawRect(Rect.fromLTWH(box.centerX - 1.6, box.y + 28, 3.2, 6),
        Paint()..color = VaultColors.stoneDark);
  }

  // ---- characters ---------------------------------------------------------
  void _guard(Canvas canvas, GuardRuntime g) {
    final feet = g.def.feetY;
    final cx = g.x;
    final dir = g.dir.toDouble();
    final walk = math.sin(cx * 0.09);
    // Lantern glow ahead.
    final lantern = Offset(cx + dir * 21, feet - 30);
    canvas.drawCircle(
      lantern,
      46,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFC46B).withOpacity(0.30),
          const Color(0xFFFFC46B).withOpacity(0.0),
        ]).createShader(Rect.fromCircle(center: lantern, radius: 46)),
    );
    // Shadow.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, feet + 2), width: 34, height: 8),
      Paint()..color = Colors.black.withOpacity(0.35),
    );
    // Legs.
    final legPaint = Paint()
      ..color = VaultColors.ink
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
        Offset(cx, feet - 16), Offset(cx + walk * 8, feet - 1), legPaint);
    canvas.drawLine(
        Offset(cx, feet - 16), Offset(cx - walk * 8, feet - 1), legPaint);
    // Body armour.
    final body = RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - 12, feet - 38, 24, 25), const Radius.circular(7));
    canvas.drawRRect(body, Paint()..color = VaultColors.apricot);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - 12, feet - 38, 24, 10), const Radius.circular(7)),
      Paint()..color = VaultColors.paper,
    );
    canvas.drawRect(Rect.fromLTWH(cx - 12, feet - 20, 24, 4),
        Paint()..color = VaultColors.goldDark);
    // Head + helmet.
    canvas.drawCircle(
        Offset(cx, feet - 45), 9.5, Paint()..color = const Color(0xFFF0C8A0));
    final helmet = Path()
      ..moveTo(cx - 11, feet - 46)
      ..quadraticBezierTo(cx, feet - 62, cx + 11, feet - 46)
      ..close();
    canvas.drawPath(helmet, Paint()..color = VaultColors.paper);
    canvas.drawRect(Rect.fromLTWH(cx - 12, feet - 48, 24, 4),
        Paint()..color = const Color(0xFF8E97AC));
    // Plume.
    canvas.drawCircle(Offset(cx - dir * 3, feet - 58), 4.6,
        Paint()..color = VaultColors.danger);
    // Eyes (stern).
    final eye = Paint()..color = const Color(0xFF22222E);
    canvas.drawCircle(Offset(cx + dir * 4, feet - 44), 1.7, eye);
    // Spear.
    final spearTop = Offset(cx + dir * 17, feet - 66);
    canvas.drawLine(
      Offset(cx + dir * 17, feet - 4),
      spearTop,
      Paint()
        ..color = const Color(0xFF7A5A36)
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round,
    );
    final tip = Path()
      ..moveTo(spearTop.dx - 4, spearTop.dy + 2)
      ..lineTo(spearTop.dx, spearTop.dy - 10)
      ..lineTo(spearTop.dx + 4, spearTop.dy + 2)
      ..close();
    canvas.drawPath(tip, Paint()..color = const Color(0xFFD5DBE8));
    // Lantern.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(center: lantern, width: 11, height: 14),
          const Radius.circular(3)),
      Paint()..color = VaultColors.goldDark,
    );
    canvas.drawCircle(lantern, 3.6, Paint()..color = VaultColors.goldBright);
  }

  void _spring(Canvas canvas, SpringPadDef pad) {
    final box = pad.box;
    final squash = 1 + 0.12 * math.sin(t * 5);
    // Base + coil + coral top pad with chevrons (reads as "bounce").
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(box.left, box.bottom - 5, box.w, 5),
          const Radius.circular(2)),
      Paint()..color = VaultColors.ink,
    );
    final coil = Paint()
      ..color = VaultColors.emerald
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(box.left + 8, box.bottom - 5);
    for (var i = 1; i <= 4; i++) {
      path.lineTo(box.left + 8 + (box.w - 16) * i / 4,
          box.bottom - 5 - (i.isOdd ? 7 * squash : 2));
    }
    canvas.drawPath(path, coil);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(box.left, box.top, box.w, 8),
          const Radius.circular(4)),
      Paint()..color = VaultColors.coral,
    );
    final chev = Paint()
      ..color = VaultColors.paper
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (final dx in [-10.0, 10.0]) {
      canvas.drawLine(Offset(box.centerX + dx - 5, box.top + 5),
          Offset(box.centerX + dx, box.top + 1.5), chev);
      canvas.drawLine(Offset(box.centerX + dx, box.top + 1.5),
          Offset(box.centerX + dx + 5, box.top + 5), chev);
    }
  }

  void _pendulum(Canvas canvas, PendulumDef pen) {
    final c = pen.centerAt(t);
    final center = Offset(c.x, c.y);
    final pivot = Offset(pen.pivotX, pen.pivotY);
    // Warning arc: the full sweep, dashed danger.
    final arcRect = Rect.fromCircle(center: pivot, radius: pen.length);
    canvas.drawArc(
      arcRect,
      math.pi / 2 - pen.swing,
      pen.swing * 2,
      false,
      Paint()
        ..color = VaultColors.danger.withOpacity(0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
    // Chain + pivot mount.
    canvas.drawLine(pivot, center,
        Paint()..color = VaultColors.ink..strokeWidth = 3);
    canvas.drawCircle(pivot, 7, Paint()..color = VaultColors.stoneDark);
    canvas.drawCircle(pivot, 3, Paint()..color = VaultColors.goldBright);
    // Blade: crescent with danger edge.
    canvas.drawCircle(
      center,
      pen.r + 10,
      Paint()
        ..shader = RadialGradient(colors: [
          VaultColors.danger.withOpacity(0.22),
          VaultColors.danger.withOpacity(0.0),
        ]).createShader(Rect.fromCircle(center: center, radius: pen.r + 10)),
    );
    final blade = Path()
      ..moveTo(center.dx - pen.r, center.dy - pen.r * 0.4)
      ..quadraticBezierTo(center.dx, center.dy + pen.r * 1.25,
          center.dx + pen.r, center.dy - pen.r * 0.4)
      ..quadraticBezierTo(center.dx, center.dy + pen.r * 0.35,
          center.dx - pen.r, center.dy - pen.r * 0.4)
      ..close();
    canvas.drawPath(blade, Paint()..color = const Color(0xFFD5DBE8));
    canvas.drawPath(
      blade,
      Paint()
        ..color = VaultColors.danger
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    canvas.drawCircle(center, 4, Paint()..color = VaultColors.stoneDark);
  }

  void _door(Canvas canvas, DoorDef door) {
    final box = door.box;
    final open = world.doorsOpen;
    final slide = open ? box.h * 0.92 : 0.0;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(box.left, box.top, box.w, box.h));
    final rect = Rect.fromLTWH(box.left, box.top - slide, box.w, box.h);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      Paint()..color = open ? VaultColors.emeraldSoft : VaultColors.emerald,
    );
    // Bars + keyhole.
    final bar = Paint()..color = VaultColors.ink.withOpacity(0.55)..strokeWidth = 3;
    for (var i = 1; i < 3; i++) {
      final x = box.left + box.w * i / 3;
      canvas.drawLine(Offset(x, rect.top + 6), Offset(x, rect.bottom - 6), bar);
    }
    if (!open) {
      final kh = Offset(box.centerX, box.centerY - 6);
      canvas.drawCircle(kh, 5, Paint()..color = VaultColors.goldBright);
      canvas.drawRect(Rect.fromCenter(center: kh + const Offset(0, 8), width: 5, height: 12),
          Paint()..color = VaultColors.goldBright);
    }
    canvas.restore();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(box.left, box.top, box.w, box.h),
          const Radius.circular(6)),
      Paint()
        ..color = VaultColors.ink.withOpacity(0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _key(Canvas canvas, KeyDef key) {
    final bob = 3 * math.sin(t * 3.2);
    final c = Offset(key.cx, key.cy + bob);
    canvas.drawCircle(
      c,
      26,
      Paint()
        ..shader = RadialGradient(colors: [
          VaultColors.apricot.withOpacity(0.4),
          VaultColors.apricot.withOpacity(0.0),
        ]).createShader(Rect.fromCircle(center: c, radius: 26)),
    );
    final goldPaint = Paint()
      ..color = const Color(0xFFE8A33D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c + const Offset(-9, 0), 8, goldPaint);
    canvas.drawLine(c + const Offset(-2, 0), c + const Offset(16, 0), goldPaint);
    canvas.drawLine(c + const Offset(10, 0), c + const Offset(10, 8), goldPaint);
    canvas.drawLine(c + const Offset(16, 0), c + const Offset(16, 10), goldPaint);
  }

  void _lanternGuard(Canvas canvas, LanternRuntime l) {
    final feet = l.def.feetY;
    final cx = l.x;
    final dir = l.dir.toDouble();
    final warden = l.def.isWarden;
    final scale = warden ? 1.22 : 1.0;
    // Vision cone: calm apricot, filling coral as alert rises, red chase.
    final coneColor = l.chasing
        ? VaultColors.danger
        : Color.lerp(VaultColors.apricot, VaultColors.coral, l.alert)!;
    final eye = Offset(cx + dir * 8, feet - 44 * scale);
    final reach = l.def.vision;
    final cone = Path()
      ..moveTo(eye.dx, eye.dy)
      ..lineTo(eye.dx + dir * reach, feet - 64)
      ..lineTo(eye.dx + dir * reach, feet - 2)
      ..close();
    canvas.drawPath(
        cone, Paint()..color = coneColor.withOpacity(l.chasing ? 0.30 : 0.16 + l.alert * 0.14));
    // Alert meter / exclamation.
    if (l.alert > 0.03 && !l.chasing) {
      final bg = Rect.fromCenter(
          center: Offset(cx, feet - 74 * scale), width: 34, height: 6);
      canvas.drawRRect(RRect.fromRectAndRadius(bg, const Radius.circular(3)),
          Paint()..color = VaultColors.ink.withOpacity(0.35));
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(bg.left, bg.top, bg.width * l.alert, bg.height),
              const Radius.circular(3)),
          Paint()..color = VaultColors.coral);
    }
    if (l.chasing) {
      final tp = TextPainter(
        text: const TextSpan(
            text: '!',
            style: TextStyle(
                color: VaultColors.danger,
                fontSize: 26,
                fontWeight: FontWeight.w900)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(cx - tp.width / 2, feet - 92 * scale));
    }
    // Body: reuse guard language, emerald coat; Warden taller + crown plume.
    final walk = math.sin(cx * (l.chasing ? 0.16 : 0.09));
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, feet + 2), width: 36 * scale, height: 8),
      Paint()..color = Colors.black.withOpacity(0.35),
    );
    final legPaint = Paint()
      ..color = VaultColors.ink
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(cx, feet - 16 * scale),
        Offset(cx + walk * 8, feet - 1), legPaint);
    canvas.drawLine(Offset(cx, feet - 16 * scale),
        Offset(cx - walk * 8, feet - 1), legPaint);
    final body = RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - 12 * scale, feet - 40 * scale, 24 * scale, 27 * scale),
        const Radius.circular(7));
    canvas.drawRRect(body, Paint()..color = VaultColors.emerald);
    canvas.drawRect(
        Rect.fromLTWH(cx - 12 * scale, feet - 21 * scale, 24 * scale, 4),
        Paint()..color = VaultColors.goldBright);
    canvas.drawCircle(Offset(cx, feet - 47 * scale), 9.5 * scale,
        Paint()..color = const Color(0xFFF0C8A0));
    final helmet = Path()
      ..moveTo(cx - 11 * scale, feet - 48 * scale)
      ..quadraticBezierTo(cx, feet - 66 * scale, cx + 11 * scale, feet - 48 * scale)
      ..close();
    canvas.drawPath(helmet, Paint()..color = VaultColors.ink);
    if (warden) {
      // Crown points: this is the Warden of Keys.
      for (final dx in [-8.0, 0.0, 8.0]) {
        final spike = Path()
          ..moveTo(cx + dx - 3.5, feet - 62)
          ..lineTo(cx + dx, feet - 74)
          ..lineTo(cx + dx + 3.5, feet - 62)
          ..close();
        canvas.drawPath(spike, Paint()..color = VaultColors.goldBright);
      }
    }
    final eyePaint = Paint()..color = const Color(0xFF22222E);
    canvas.drawCircle(Offset(cx + dir * 4, feet - 46 * scale), 1.8, eyePaint);
    // Lantern in front hand.
    final lantern = Offset(cx + dir * 20 * scale, feet - 30 * scale);
    canvas.drawCircle(
      lantern,
      40,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFC46B).withOpacity(0.32),
          const Color(0xFFFFC46B).withOpacity(0.0),
        ]).createShader(Rect.fromCircle(center: lantern, radius: 40)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(center: lantern, width: 12, height: 15),
          const Radius.circular(3)),
      Paint()..color = VaultColors.goldDark,
    );
    canvas.drawCircle(lantern, 3.8, Paint()..color = VaultColors.goldBright);
  }

  void _thief(Canvas canvas) {
    final cx = world.centerX;
    final feet = world.feetY;
    final dir = world.facing.toDouble();
    final speed = world.vx.abs();
    final running = world.grounded && speed > 30;
    final runPhase = t * 16;
    // Squash & stretch.
    var squash = 1.0;
    if (!world.grounded) {
      squash = 1 +
          (world.vy.abs() / 3200).clamp(0.0, 0.16) +
          world.jumpStretch * 0.10;
    } else if (world.landSquash > 0) {
      squash = 1 - world.landSquash * 0.22;
    }
    canvas.save();
    canvas.translate(cx, feet);
    if (world.dead) {
      canvas.rotate(dir * 0.5);
    }
    canvas.scale(dir / squash, squash);
    canvas.translate(-cx, -feet);

    final alpha = world.dead ? 0.45 : 1.0;
    Color c(Color color) => color.withOpacity(alpha);

    // Shadow (only when near ground level of the room).
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, feet + 3), width: 30, height: 7),
      Paint()..color = Colors.black.withOpacity(0.32 * alpha),
    );
    // Scarf flowing behind.
    final scarfWave = math.sin(t * 10) * 4;
    final scarf = Path()
      ..moveTo(cx - 4, feet - 27)
      ..quadraticBezierTo(cx - 22 - speed * 0.05, feet - 30 + scarfWave,
          cx - 30 - speed * 0.07, feet - 22 + scarfWave)
      ..quadraticBezierTo(cx - 20, feet - 20, cx - 5, feet - 21)
      ..close();
    canvas.drawPath(scarf, Paint()..color = c(VaultColors.danger));
    // Legs.
    final legPaint = Paint()
      ..color = c(VaultColors.ink)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    if (running) {
      final s = math.sin(runPhase);
      canvas.drawLine(
          Offset(cx, feet - 13), Offset(cx + s * 9, feet - 1), legPaint);
      canvas.drawLine(
          Offset(cx, feet - 13), Offset(cx - s * 9, feet - 1), legPaint);
    } else if (!world.grounded) {
      canvas.drawLine(
          Offset(cx, feet - 13), Offset(cx + 7, feet - 4), legPaint);
      canvas.drawLine(
          Offset(cx, feet - 13), Offset(cx - 6, feet - 7), legPaint);
    } else {
      canvas.drawLine(
          Offset(cx - 2, feet - 13), Offset(cx - 5, feet - 1), legPaint);
      canvas.drawLine(
          Offset(cx + 3, feet - 13), Offset(cx + 6, feet - 1), legPaint);
    }
    // Cloak body.
    final cloak = Path()
      ..moveTo(cx - 11, feet - 8)
      ..quadraticBezierTo(cx - 13, feet - 26, cx - 6, feet - 33)
      ..lineTo(cx + 8, feet - 33)
      ..quadraticBezierTo(cx + 13, feet - 22, cx + 11, feet - 8)
      ..quadraticBezierTo(cx, feet - 4, cx - 11, feet - 8)
      ..close();
    canvas.drawPath(cloak, Paint()..color = c(VaultColors.cloak));
    // Belt + pouch of loot.
    canvas.drawRect(Rect.fromLTWH(cx - 10, feet - 17, 21, 4),
        Paint()..color = c(VaultColors.goldDark));
    canvas.drawCircle(Offset(cx - 9, feet - 11), 5.4,
        Paint()..color = c(VaultColors.apricot));
    canvas.drawCircle(Offset(cx - 9, feet - 13), 2.2,
        Paint()..color = c(VaultColors.goldBright));
    // Arm.
    final armSwing = running ? math.sin(runPhase) * 6 : 2.0;
    canvas.drawLine(
      Offset(cx + 4, feet - 27),
      Offset(cx + 11 + armSwing * 0.4, feet - 17),
      Paint()
        ..color = c(VaultColors.cloak)
        ..strokeWidth = 5.6
        ..strokeCap = StrokeCap.round,
    );
    // Hood + masked face.
    canvas.drawCircle(Offset(cx + 1, feet - 36), 11.5,
        Paint()..color = c(VaultColors.emerald));
    canvas.drawCircle(Offset(cx + 3.5, feet - 35), 8.2,
        Paint()..color = c(const Color(0xFFF0C8A0)));
    // Mask band.
    canvas.save();
    canvas.clipPath(Path()
      ..addOval(
          Rect.fromCircle(center: Offset(cx + 3.5, feet - 35), radius: 8.2)));
    canvas.drawRect(Rect.fromLTWH(cx - 6, feet - 40, 20, 7),
        Paint()..color = c(VaultColors.ink));
    canvas.restore();
    // Eyes.
    final eyePaint = Paint()..color = c(Colors.white);
    if (world.dead) {
      final xPaint = Paint()
        ..color = c(Colors.white)
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      for (final ex in [cx + 1.5, cx + 7]) {
        canvas.drawLine(
            Offset(ex - 2, feet - 38.5), Offset(ex + 2, feet - 34.5), xPaint);
        canvas.drawLine(
            Offset(ex - 2, feet - 34.5), Offset(ex + 2, feet - 38.5), xPaint);
      }
    } else {
      canvas.drawCircle(Offset(cx + 2, feet - 36.5), 1.9, eyePaint);
      canvas.drawCircle(Offset(cx + 7.5, feet - 36.5), 1.9, eyePaint);
    }
    // Hood point.
    final hoodPoint = Path()
      ..moveTo(cx - 8, feet - 43)
      ..quadraticBezierTo(cx - 14, feet - 52, cx - 4, feet - 47)
      ..close();
    canvas.drawPath(hoodPoint, Paint()..color = c(VaultColors.emerald));
    canvas.restore();
  }

  void _particles(Canvas canvas) {
    for (final p in particles.particles) {
      canvas.drawCircle(
        Offset(p.x, p.y),
        p.size * p.alpha + 0.6,
        Paint()..color = p.color.withOpacity(p.alpha * 0.95),
      );
    }
  }

  void _vignette(Canvas canvas) {
    final rect = _visible.inflate(4);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          radius: 0.95,
          colors: [Colors.transparent, VaultColors.ink.withOpacity(0.16)],
          stops: const [0.62, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(VaultPainter oldDelegate) => true;
}
