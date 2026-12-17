import 'dart:ui';

import 'package:flagship_template/main.dart';
import 'package:flutter_test/flutter_test.dart';

/// اختبارات منطق نقي: تثبت أن القالب قابل للعب فعلاً لا مجرد رسم.
/// تعمل بـ `flutter test` وبلا أي جهاز.
void main() {
  const double dt = 1 / 120;

  GameWorld worldOf(int level) => GameWorld(kLevels[level]);

  void run(GameWorld w, double seconds) {
    final int steps = (seconds / dt).round();
    for (int i = 0; i < steps; i++) {
      w.step(dt);
    }
  }

  test('البطل يجري وحده ويبقى على الأرض', () {
    final GameWorld w = worldOf(0);
    run(w, 1.0);
    expect(w.pos.dx, greaterThan(kLevels[0].start.dx + 150));
    expect(w.grounded, isTrue);
    expect(w.dead, isFalse);
  });

  test('القفزة تصل لارتفاع معقول ثم تهبط', () {
    final GameWorld w = worldOf(0);
    run(w, 0.3); // استقرار على الأرض
    final double groundY = w.pos.dy;
    w.pressJump();
    double minY = groundY;
    for (int i = 0; i < 120; i++) {
      w.step(dt);
      if (w.pos.dy < minY) minY = w.pos.dy;
    }
    final double apex = groundY - minY;
    expect(apex, greaterThan(130)); // تكفي لدرجة 110
    expect(apex, lessThan(200)); // ولا تطير فوق تصميم المراحل
    // يجب أن يهبط خلال نصف ثانية (قد يعبر فجوة بعدها، فلا ننتظر أكثر)
    bool landed = false;
    for (int i = 0; i < 60 && !landed; i++) {
      w.step(dt);
      landed = w.grounded;
    }
    expect(landed, isTrue);
  });

  test('إفلات الإصبع مبكراً يقصّر القفزة', () {
    double apexOf({required bool hold}) {
      final GameWorld w = worldOf(0);
      run(w, 0.3);
      final double groundY = w.pos.dy;
      w.pressJump();
      w.step(dt);
      if (!hold) w.releaseJump();
      double minY = groundY;
      for (int i = 0; i < 120; i++) {
        w.step(dt);
        if (w.pos.dy < minY) minY = w.pos.dy;
      }
      return groundY - minY;
    }

    expect(apexOf(hold: false), lessThan(apexOf(hold: true) * 0.75));
  });

  test('الارتداد عن الجدار يعكس الاتجاه', () {
    final LevelDef box = LevelDef(
      name: 'اختبار',
      hint: '',
      width: 600,
      start: const Offset(100, 430),
      goal: const Rect.fromLTWH(520, 368, 40, 92),
      platforms: const <Plat>[
        Plat(0, 460, 600, 80),
        Plat(400, 300, 30, 160), // جدار في الطريق
      ],
      coins: const <Offset>[],
    );
    final GameWorld w = GameWorld(box);
    run(w, 2.0);
    expect(w.dir, -1);
    expect(w.pos.dx, lessThan(400));
  });

  test('الأشواك تقتل وإعادة الإحياء تعيد للبداية', () {
    final GameWorld w = worldOf(0);
    // نضع البطل فوق أشواك المرحلة الأولى مباشرة
    w.pos = const Offset(925, 430);
    w.vy = 0;
    run(w, 0.2);
    expect(w.deaths, 1);
    run(w, 0.8); // مهلة الموت ثم إحياء
    expect(w.dead, isFalse);
    expect(w.pos.dx, lessThan(kLevels[0].start.dx + 260));
  });

  test('جمع عملة يزيد العداد', () {
    final GameWorld w = worldOf(0);
    w.pos = kLevels[0].coins.first;
    w.step(dt);
    expect(w.coinsCollected, 1);
  });

  test('الوصول لبوابة النجم فوز والنجوم تُحسب', () {
    final GameWorld w = worldOf(0);
    w.pos = kLevels[0].goal.center;
    w.step(dt);
    expect(w.won, isTrue);
    // إنهاء + بلا موت = نجمتان على الأقل (العملات لم تُجمع)
    expect(w.stars, 2);
  });

  test('دعس الحارس من فوق يقتله ويرتد بالبطل', () {
    final GameWorld w = worldOf(3);
    final Enemy e = w.enemies.first;
    e.x = 1050; // بعيداً عن المنصة العائمة فوق مسار الدورية
    w.pos = Offset(e.x, e.rect.top - 30);
    w.vy = 500;
    run(w, 0.15);
    expect(e.alive, isFalse);
    expect(w.dead, isFalse);
    expect(w.vy, lessThan(0));
  });

  test('كل المراحل معرّفة بعملات وبوابة داخل حدودها', () {
    for (final LevelDef level in kLevels) {
      expect(level.coins.length, greaterThanOrEqualTo(8), reason: level.name);
      expect(level.goal.right, lessThanOrEqualTo(level.width),
          reason: level.name);
      expect(level.platforms, isNotEmpty, reason: level.name);
    }
    expect(kLevels.length, greaterThanOrEqualTo(6));
  });

  test('حفظ التقدم يذهب ويعود كما هو', () {
    final Progress p = Progress()
      ..unlocked = 4
      ..stars[0] = 3
      ..stars[1] = 2
      ..bestCoins[0] = 9
      ..muted = true;
    final Progress q = Progress.fromJson(p.toJson());
    expect(q.unlocked, 4);
    expect(q.totalStars, 5);
    expect(q.totalCoins, 9);
    expect(q.muted, isTrue);
  });
}
