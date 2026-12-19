import 'package:flagship_template/main.dart';
import 'package:flagship_template/storage/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// فحص القالب الآلي الذي ينزل معه: عقد محتوى، أبعاد، فيزياء ثابتة،
/// إثبات إنهاء كل مرحلة ببوت، وحفظ يعمل. بلا جهاز وبلا شبكة.
void main() {
  group('عقد المحتوى', () {
    test('المحتوى الافتراضي يمر بلا أي ملاحظة', () {
      expect(ContentValidator.validate(kDefaultContent), isEmpty);
    });

    test('فجوة مستحيلة تُرفض قبل البناء', () {
      final LevelDef impossible = LevelDef(
        name: 'مستحيلة',
        hint: '',
        width: 1500,
        start: const Offset(90, 430),
        goal: const Rect.fromLTWH(1360, 368, 64, 92),
        platforms: const <Plat>[
          Plat(0, 460, 400, 80),
          Plat(1100, 460, 400, 80), // فجوة ٧٠٠ > قدرة القفزة
        ],
        coins: const <Offset>[],
      );
      final List<ContentIssue> issues =
          ContentValidator.validateLevel(impossible, 0);
      expect(
          issues.map((ContentIssue i) => i.code), contains('unreachable-goal'));
    });

    test('ارتفاع قفزة لا يصل للمنصة يُرفض', () {
      final LevelDef tooHigh = LevelDef(
        name: 'عالية',
        hint: '',
        width: 1200,
        start: const Offset(90, 470),
        goal: const Rect.fromLTWH(1020, 78, 64, 92),
        platforms: const <Plat>[
          Plat(0, 500, 1200, 40),
          Plat(920, 170, 244, 22), // صعود ٣٣٠ بلا نابض
        ],
        coins: const <Offset>[],
      );
      expect(
          ContentValidator.validateLevel(tooHigh, 0)
              .map((ContentIssue i) => i.code),
          contains('unreachable-goal'));
    });

    test('مدىات الحقول تُفرض', () {
      final GameContent bad = GameContent(
        title: 'x',
        heroName: '',
        difficulty: 9,
        soundPack: SoundPack.none,
        levels: kLevels,
      );
      final List<String> codes = ContentValidator.validate(bad)
          .map((ContentIssue i) => i.code)
          .toList();
      expect(codes, containsAll(<String>['title', 'hero', 'difficulty']));
    });
  });

  group('الأبعاد', () {
    const List<Size> sizes = <Size>[
      Size(320, 640),
      Size(360, 800), // هاتف عمودي
      Size(800, 360), // هاتف أفقي
      Size(1280, 800), // لوحي
      Size(320, 568), // هاتف صغير
    ];
    for (final Size size in sizes) {
      test('العالم كامل داخل شاشة $size', () {
        final GameViewport v = GameViewport.compute(size);
        expect(v.fits(size), isTrue);
        expect(
            v.viewWidth, greaterThanOrEqualTo(GameViewport.minViewWidth - 1));
        expect(v.offsetY, greaterThanOrEqualTo(0));
      });
    }
  });

  group('فيزياء ثابتة على سرعات أجهزة مختلفة', () {
    test('٣٠/٦٠/١٢٠/١٤٤ هرتز تعطي نفس الحالة بعد ثانيتين', () {
      Offset runAt(double fps) {
        final GameWorld w = GameWorld(kLevels[0]);
        final FixedStepClock clock = FixedStepClock();
        final int frames = (fps * 2).round();
        for (int i = 0; i < frames; i++) {
          final int steps = clock.advance(1 / fps);
          for (int s = 0; s < steps; s++) {
            w.step(FixedStepClock.step);
          }
        }
        return w.pos;
      }

      final Offset reference = runAt(60);
      for (final double fps in <double>[30, 120, 144]) {
        final Offset pos = runAt(fps);
        expect((pos - reference).distance, lessThan(6),
            reason: 'fps=$fps pos=$pos ref=$reference');
      }
    });
  });

  group('إثبات إنهاء كل مرحلة ببوت', () {
    const double dt = FixedStepClock.step;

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

    bool stepUpAhead(GameWorld w) {
      final double x = w.pos.dx + w.dir * 100;
      final double feet = w.pos.dy + GameWorld.heroH / 2;
      for (final Plat p in w.level.platforms) {
        final Rect r = p.rectAt(w.time);
        final double rise = feet - r.top;
        if (x >= r.left &&
            x <= r.right &&
            rise > 40 &&
            rise <= 140 &&
            r.height < 60) {
          return true;
        }
      }
      return false;
    }

    bool hazardAhead(GameWorld w, double hd) {
      final double feet = w.pos.dy + GameWorld.heroH / 2;
      for (final Rect s in w.level.spikes) {
        final double d = w.dir > 0 ? s.left - w.pos.dx : w.pos.dx - s.right;
        if (d > 0 && d < hd && (s.bottom - feet).abs() < 60) return true;
      }
      for (final Enemy e in w.enemies) {
        if (!e.alive) continue;
        final double d = (e.x - w.pos.dx) * w.dir;
        if (d > 0 && d < hd + 10 && (e.rect.bottom - feet).abs() < 60)
          return true;
      }
      for (final Saw saw in w.level.saws) {
        final Offset c = saw.centerAt(w.time);
        final double d = (c.dx - w.pos.dx) * w.dir;
        if (d > 0 && d < hd + 15 && (c.dy - w.pos.dy).abs() < 70) return true;
      }
      return false;
    }

    bool wallAhead(GameWorld w) {
      final double x = w.pos.dx + w.dir * 100;
      for (final Plat p in w.level.platforms) {
        final Rect r = p.rectAt(w.time);
        if (x >= r.left &&
            x <= r.right &&
            w.pos.dy > r.top + 20 &&
            w.pos.dy < r.bottom) {
          return true;
        }
      }
      return false;
    }

    for (int li = 0; li < kLevels.length; li++) {
      test('البوت ينهي المرحلة ${li + 1} «${kLevels[li].name}»', () {
        final GameWorld w = GameWorld(kLevels[li]);
        // سياسة بوت لكل مرحلة: وجود توقيت قفز ينهيها هو الإثبات.
        const List<int> holds = <int>[90, 90, 45, 90, 54, 90];
        const List<double> looks = <double>[100, 80, 100, 100, 100, 100];
        const List<double> hazards = <double>[95, 120, 120, 95, 95, 120];
        int holdUntil = -1;
        for (int i = 0; i < 120 * 60 && !w.won; i++) {
          if (w.grounded &&
              (!groundAhead(w, looks[li]) ||
                  hazardAhead(w, hazards[li]) ||
                  wallAhead(w) ||
                  (li == 4 && stepUpAhead(w)))) {
            w.pressJump();
            holdUntil = i + holds[li];
          }
          if (i == holdUntil) w.releaseJump();
          w.step(dt);
        }
        expect(w.won, isTrue,
            reason:
                'موتات=${w.deaths} موضع=${w.pos} عملات=${w.coinsCollected}');
      });
    }
  });

  test('الحفظ يعمل: تقدم يُكتب ويُقرأ كما هو', () async {
    final Progress p = Progress()
      ..unlocked = 3
      ..stars[0] = 3
      ..bestCoins[0] = 9;
    await AppStore.save(p.toJson());
    final Progress q = Progress.fromJson(await AppStore.load());
    expect(q.unlocked, 3);
    expect(q.totalStars, 3);
    expect(q.totalCoins, 9);
  });

  group('واجهة على أحجام شاشة', () {
    const List<Size> sizes = <Size>[
      Size(320, 640),
      Size(360, 800),
      Size(800, 360),
      Size(1280, 800),
    ];
    for (final Size size in sizes) {
      testWidgets('شاشة اللعب بلا فيض وشريطها العلوي في الأعلى $size',
          (WidgetTester tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          home: GameScreen(progress: Progress(), levelIndex: 0),
        ));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        final Finder chip = find.byIcon(Icons.monetization_on_rounded).first;
        final Offset top = tester.getTopLeft(chip);
        expect(top.dy, lessThan(80),
            reason: 'الشريط العلوي يجب أن يكون أعلى الشاشة لا منتصفها');
        // أوقف المؤقتات المعلقة (تلميح ٤ ثوانٍ)
        await tester.pump(const Duration(seconds: 5));
      });

      testWidgets('الشاشة الرئيسية بلا فيض $size', (WidgetTester tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          home: HomeScreen(progress: Progress()),
        ));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
