import 'dart:ui';

import 'package:flagship_template/main.dart';
import 'package:flutter_test/flutter_test.dart';

/// بوت لعب بسيط: يقفز عند حافة أو شوك أو حارس أمامه.
/// دليل قابل للقياس أن المراحل قابلة للإنهاء بفيزياء القالب نفسها،
/// لا مجرد تصميم على الورق. ليس بديلاً عن تجربة بشرية على جهاز.
void main() {
  const double dt = 1 / 120;

  bool groundAhead(GameWorld w, double ahead) {
    final double x = w.pos.dx + w.dir * ahead;
    final double feet = w.pos.dy + GameWorld.heroH / 2;
    for (final Plat p in w.level.platforms) {
      final Rect r = p.rectAt(w.time);
      if (x >= r.left && x <= r.right && (r.top - feet).abs() < 14) {
        return true;
      }
    }
    return false;
  }

  bool hazardAhead(GameWorld w) {
    final double feet = w.pos.dy + GameWorld.heroH / 2;
    for (final Rect s in w.level.spikes) {
      final double d = w.dir > 0 ? s.left - w.pos.dx : w.pos.dx - s.right;
      if (d > 0 && d < 95 && (s.bottom - feet).abs() < 60) return true;
    }
    for (final Enemy e in w.enemies) {
      if (!e.alive) continue;
      final double d = (e.x - w.pos.dx) * w.dir;
      if (d > 0 && d < 105 && (e.rect.bottom - feet).abs() < 60) return true;
    }
    for (final Saw saw in w.level.saws) {
      final Offset c = saw.centerAt(w.time);
      final double d = (c.dx - w.pos.dx) * w.dir;
      if (d > 0 && d < 110 && (c.dy - w.pos.dy).abs() < 70) return true;
    }
    return false;
  }

  test('البوت ينهي المرحلة الأولى', () {
    final GameWorld w = GameWorld(kLevels[0]);
    int holdUntil = -1;
    for (int i = 0; i < 120 * 40 && !w.won; i++) {
      if (w.grounded && (!groundAhead(w, 64) || hazardAhead(w))) {
        w.pressJump();
        holdUntil = i + 54; // إمساك 0.45 ثانية = قفزة كاملة
      }
      if (i == holdUntil) w.releaseJump();
      w.step(dt);
    }
    expect(w.won, isTrue,
        reason: 'موتات=${w.deaths} عملات=${w.coinsCollected}');
  });
}
