/// Tiny particle system for gold sparkles, death poofs and landing dust.
/// Purely cosmetic; lives in the UI layer, never affects the simulation.
library;

import 'dart:math' as math;
import 'dart:ui';

class Particle {
  Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.color,
    required this.size,
    this.gravity = 320,
  }) : maxLife = life;

  double x;
  double y;
  double vx;
  double vy;
  double life;
  final double maxLife;
  final Color color;
  final double size;
  final double gravity;

  double get alpha => (life / maxLife).clamp(0.0, 1.0);
}

class ParticleSystem {
  final List<Particle> particles = [];
  final math.Random _rng = math.Random(42);

  void burst(
    double x,
    double y, {
    int count = 14,
    required Color color,
    double speed = 150,
    double size = 3.4,
    double life = 0.55,
    double gravity = 320,
    double upBias = 60,
  }) {
    for (var i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * math.pi * 2;
      final sp = speed * (0.35 + _rng.nextDouble() * 0.85);
      particles.add(Particle(
        x: x,
        y: y,
        vx: math.cos(angle) * sp,
        vy: math.sin(angle) * sp - upBias,
        life: life * (0.6 + _rng.nextDouble() * 0.7),
        color: color,
        size: size * (0.6 + _rng.nextDouble() * 0.8),
        gravity: gravity,
      ));
    }
  }

  void update(double dt) {
    for (final p in particles) {
      p.life -= dt;
      p.vy += p.gravity * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vx *= 0.985;
    }
    particles.removeWhere((p) => p.life <= 0);
  }

  void clear() => particles.clear();
}
