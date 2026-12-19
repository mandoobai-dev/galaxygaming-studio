// محرك قالب «قفزة النجم» المضمّن في الاستوديو — نسخة حرفية من
// flagship-demo/lib/main.dart وملفات حفظه وفحصه الآلي، تُركَّب مع محتوى
// كل لعبة منصات مولّدة بدل توليد محرك جديد من الصفر. لا تُعدَّل هنا
// يدوياً: عدّل القالب في flagship-demo/ ثم حدّث هذه النسخة منه، حتى لا
// ينحرف المحرك المختبر عن المحرك المسلَّم.

/// محرك القالب كاملاً (main.dart) بعلامات المحتوى.
// l10n:content — مصدر قالب مولَّد، ليس نص واجهة
const String flagshipEngineSource = r'''
/// «قفزة النجم» — قالب اللعبة الرائد لاستوديو الألعاب GalaxyGaming Studio.
///
/// لعبة منصات أصلية بلمسة واحدة: البطل يجري وحده ويرتدّ عن الجدران،
/// ولمستك الوحيدة هي القفز (اضغط مطوّلاً لقفزة أعلى). اجمع العملات
/// النجمية، تجنّب الأشواك والمناشير والحرّاس، واصل إلى بوابة النجم.
///
/// - بلا أي حزمة خارجية: Flutter SDK فقط (dart:math + material + services).
/// - كل الرسوم مرسومة بالكود (CustomPainter) — لا أصول، لا صور، لا خطوط.
/// - الحفظ عبر نمط AppStore الثلاثي المعتمد (lib/storage/).
/// - واجهة عربية RTL؛ إحداثيات عالم اللعبة فيزيائية دائماً ولا تُعكس أبداً
///   (درس جولة RTL: PositionedDirectional يعكس محور اللعب — ممنوع هنا).
/// - منطق اللعبة (GameWorld) نقي وقابل للاختبار بلا واجهة — انظر test/.
///
/// الروح مستوحاة من ألعاب المنصات بلمسة واحدة قصيرة المراحل، دون نسخ
/// أي أصل أو مرحلة أو اسم أو شخصية من أي لعبة موجودة.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'storage/app_store.dart';

// ---------------------------------------------------------------------------
// لوحة الألوان — هوية واحدة ثابتة لكل الشاشات والمراحل
// ---------------------------------------------------------------------------

class Palette {
  static const Color skyTop = Color(0xFF1B2A5E);
  static const Color skyBottom = Color(0xFF4A3A8C);
  static const Color hillFar = Color(0xFF2E3A7A);
  static const Color hillNear = Color(0xFF232F66);
  static const Color ground = Color(0xFF3D2C63);
  static const Color groundEdge = Color(0xFF2A1E4A);
  static const Color grass = Color(0xFF37C978);
  static const Color grassDark = Color(0xFF2AA35E);
  static const Color hero = Color(0xFFFFC94D);
  static const Color heroShade = Color(0xFFF0A832);
  static const Color scarf = Color(0xFFE5484D);
  static const Color coin = Color(0xFFFFD93B);
  static const Color coinEdge = Color(0xFFF0A832);
  static const Color spike = Color(0xFFD8DEE9);
  static const Color spikeShade = Color(0xFF9AA7C2);
  static const Color enemy = Color(0xFF7C5CD6);
  static const Color enemyShade = Color(0xFF5E43B0);
  static const Color spring = Color(0xFF38BDF8);
  static const Color gate = Color(0xFFFFE9A8);
  static const Color ink = Color(0xFF171233);
  static const Color paper = Color(0xFFFFFFFF);
  static const Color muted = Color(0xFFB9BEE6);
}

// ---------------------------------------------------------------------------
// تعريف المراحل — بيانات فقط، قابلة للتوليد/التعديل من أقسام الاستوديو
// ---------------------------------------------------------------------------

/// منصة صلبة. إن كان [moveRange] > 0 تتحرك ذهاباً وإياباً على محور واحد.
class Plat {
  const Plat(this.x, this.y, this.w, this.h,
      {this.moveRange = 0, this.moveSpeed = 0, this.vertical = false});

  final double x;
  final double y;
  final double w;
  final double h;
  final double moveRange; // نصف مدى الحركة بالبكسل
  final double moveSpeed; // دورات/ثانية (جيبي)
  final bool vertical;

  /// إزاحة المنصة عند الزمن [t] (ثوانٍ منذ بدء المرحلة).
  Offset offsetAt(double t) {
    if (moveRange == 0) return Offset.zero;
    final double s = math.sin(t * moveSpeed * math.pi * 2) * moveRange;
    return vertical ? Offset(0, s) : Offset(s, 0);
  }

  Rect rectAt(double t) {
    final Offset o = offsetAt(t);
    return Rect.fromLTWH(x + o.dx, y + o.dy, w, h);
  }
}

class Saw {
  const Saw(this.x, this.y,
      {this.moveRange = 0, this.moveSpeed = 0, this.vertical = false});
  final double x;
  final double y;
  final double moveRange;
  final double moveSpeed;
  final bool vertical;
  static const double radius = 26;

  Offset centerAt(double t) {
    if (moveRange == 0) return Offset(x, y);
    final double s = math.sin(t * moveSpeed * math.pi * 2) * moveRange;
    return vertical ? Offset(x, y + s) : Offset(x + s, y);
  }
}

class EnemyDef {
  const EnemyDef(this.x, this.y, this.minX, this.maxX, {this.speed = 55});
  final double x; // مركز البداية
  final double y; // سطح الأرض الذي يمشي عليه (أعلى المنصة)
  final double minX;
  final double maxX;
  final double speed;
}

class LevelDef {
  const LevelDef({
    required this.name,
    required this.hint,
    required this.width,
    required this.start,
    required this.goal,
    required this.platforms,
    required this.coins,
    this.spikes = const <Rect>[],
    this.saws = const <Saw>[],
    this.enemies = const <EnemyDef>[],
    this.springs = const <Offset>[],
  });

  final String name;
  final String hint;
  final double width; // عرض العالم بالبكسل (الارتفاع ثابت 540)
  final Offset start; // مركز البطل عند البداية
  final Rect goal; // بوابة النجم
  final List<Plat> platforms;
  final List<Offset> coins;
  final List<Rect> spikes; // مستطيل منطقة الأشواك (القاعدة عند أسفله)
  final List<Saw> saws;
  final List<EnemyDef> enemies;
  final List<Offset> springs; // مركز قاعدة النابض
}

/// ارتفاع العالم الافتراضي ثابت؛ العرض المرئي يتغير مع نسبة الشاشة.
const double kWorldHeight = 540;

/// ست مراحل مرسومة يدوياً بتدرّج صعوبة مقصود. قواعد التصميم (مقاسة على
/// فيزياء القالب): أقصى قفزة ~168px ارتفاعاً و~200px مسافة، لذا الفجوات
/// ≤ 140 والدرجات ≤ 110 حتى تبقى كل مرحلة قابلة للإنهاء بلا قفزة مثالية.
final List<LevelDef> kLevels = kDefaultContent.levels;

// ---------------------------------------------------------------------------
// منطق اللعبة النقي — بلا أي اعتماد على الواجهة، قابل للاختبار مباشرة
// ---------------------------------------------------------------------------

enum GameEvent { jump, land, coin, death, respawn, win, stomp, spring, bounce }

class Particle {
  Particle(this.pos, this.vel, this.life, this.maxLife, this.color, this.size,
      {this.gravity = 900});
  Offset pos;
  Offset vel;
  double life;
  final double maxLife;
  final Color color;
  final double size;
  final double gravity;
}

class FloatText {
  FloatText(this.pos, this.text);
  Offset pos;
  final String text;
  double life = 0.8;
}

class Enemy {
  Enemy(this.def)
      : x = def.x,
        dir = 1;
  final EnemyDef def;
  double x;
  int dir;
  bool alive = true;
  static const double w = 38;
  static const double h = 34;
  Rect get rect => Rect.fromLTWH(x - w / 2, def.y - h, w, h);
}

/// حالة مرحلة واحدة أثناء اللعب. خطوة فيزياء ثابتة (تُستدعى بمضاعفات
/// 1/120 ثانية من طبقة الواجهة) حتى يكون السلوك حتمياً وقابلاً للقياس.
class GameWorld {
  GameWorld(this.level) {
    reset();
  }

  final LevelDef level;

  // ثوابت الفيزياء — مضبوطة بالإحساس، موثقة في SPEC.md
  static const double runSpeed = 252;
  static const double gravity = 2100;
  static const double jumpVelocity = 845; // قمة قفزة ≈ 170px
  static const double jumpCutFactor = 0.45; // إفلات مبكر = قفزة أقصر
  static const double coyoteTime = 0.09;
  static const double jumpBufferTime = 0.13;
  static const double heroW = 34;
  static const double heroH = 38;

  late Offset pos; // مركز البطل
  late double vy;
  late int dir; // اتجاه الجري: 1 يمين، -1 يسار (فيزيائي، لا علاقة له بـRTL)
  bool grounded = false;
  bool dead = false;
  bool won = false;
  double time = 0;
  double deathTimer = 0;
  int deaths = 0;
  int coinsCollected = 0;
  double squash = 0; // -1..1 لتشوّه الانضغاط/التمدد
  double runPhase = 0;

  final Set<int> takenCoins = <int>{};
  late List<Enemy> enemies;
  final List<Particle> particles = <Particle>[];
  final List<FloatText> floatTexts = <FloatText>[];
  final List<GameEvent> events = <GameEvent>[];
  final math.Random _rng = math.Random(7);

  double _coyote = 0;
  double _buffer = 0;
  bool _holding = false;
  bool _jumpCutDone = true;
  Plat? _standingOn;
  Offset _standingOffset = Offset.zero;

  Rect get heroRect =>
      Rect.fromLTWH(pos.dx - heroW / 2, pos.dy - heroH / 2, heroW, heroH);

  int get totalCoins => level.coins.length;

  /// النجوم: إنهاء + عملات ≥70% + بلا موت.
  int get stars {
    if (!won) return 0;
    int s = 1;
    if (totalCoins == 0 || coinsCollected * 10 >= totalCoins * 7) s++;
    if (deaths == 0) s++;
    return s;
  }

  void reset() {
    pos = level.start;
    vy = 0;
    dir = 1;
    grounded = false;
    dead = false;
    won = false;
    time = 0;
    deathTimer = 0;
    deaths = 0;
    coinsCollected = 0;
    squash = 0;
    runPhase = 0;
    takenCoins.clear();
    enemies = level.enemies.map(Enemy.new).toList();
    particles.clear();
    floatTexts.clear();
    events.clear();
    _coyote = 0;
    _buffer = 0;
    _holding = false;
    _jumpCutDone = true;
    _standingOn = null;
  }

  void pressJump() {
    _holding = true;
    _buffer = jumpBufferTime;
  }

  void releaseJump() {
    _holding = false;
    if (!_jumpCutDone && vy < 0) {
      vy *= jumpCutFactor;
      _jumpCutDone = true;
    }
  }

  void _burst(Offset at, Color color, int count, double speed,
      {double size = 4, double gravity = 900}) {
    for (int i = 0; i < count; i++) {
      final double a = _rng.nextDouble() * math.pi * 2;
      final double v = speed * (0.35 + _rng.nextDouble() * 0.85);
      particles.add(Particle(
        at,
        Offset(math.cos(a) * v, math.sin(a) * v - speed * 0.35),
        0.45 + _rng.nextDouble() * 0.4,
        0.85,
        color,
        size * (0.6 + _rng.nextDouble() * 0.8),
        gravity: gravity,
      ));
    }
  }

  void _die() {
    if (dead || won) return;
    dead = true;
    deaths++;
    deathTimer = 0.55;
    events.add(GameEvent.death);
    _burst(pos, Palette.hero, 22, 260, size: 5);
    _burst(pos, Palette.scarf, 10, 200, size: 4);
  }

  void _respawn() {
    pos = level.start;
    vy = 0;
    dir = 1;
    dead = false;
    grounded = false;
    _standingOn = null;
    events.add(GameEvent.respawn);
    _burst(pos, Palette.paper, 12, 140, size: 3, gravity: -60);
  }

  /// خطوة فيزياء واحدة. [dt] ثابت من المستدعي (1/120).
  void step(double dt) {
    // الجزيئات والنصوص العائمة تعيش حتى أثناء الموت/الفوز (احتفال).
    for (final Particle p in particles) {
      p.life -= dt;
      p.vel = Offset(p.vel.dx, p.vel.dy + p.gravity * dt);
      p.pos += p.vel * dt;
    }
    particles.removeWhere((Particle p) => p.life <= 0);
    for (final FloatText f in floatTexts) {
      f.life -= dt;
      f.pos = Offset(f.pos.dx, f.pos.dy - 46 * dt);
    }
    floatTexts.removeWhere((FloatText f) => f.life <= 0);
    squash *= math.pow(0.0001, dt).toDouble(); // تلاشٍ سريع ناعم

    if (won) return;
    if (dead) {
      deathTimer -= dt;
      if (deathTimer <= 0) _respawn();
      return;
    }

    time += dt;
    _coyote -= dt;
    _buffer -= dt;

    // حمل البطل مع منصة متحركة يقف عليها
    if (_standingOn != null) {
      final Offset now = _standingOn!.offsetAt(time);
      pos += now - _standingOffset;
      _standingOffset = now;
    }

    // القفز: من الأرض أو ضمن زمن «الذئب» (coyote)، مع تخزين ضغطة مبكرة
    if (_buffer > 0 && (grounded || _coyote > 0)) {
      vy = -jumpVelocity;
      grounded = false;
      _coyote = 0;
      _buffer = 0;
      _jumpCutDone = !_holding;
      _standingOn = null;
      squash = 0.55;
      events.add(GameEvent.jump);
      _burst(Offset(pos.dx, pos.dy + heroH / 2), Palette.muted, 6, 70,
          size: 3, gravity: 300);
    }

    vy = math.min(vy + gravity * dt, 1250);

    // --- حركة أفقية + ارتداد عن الجدران ---
    double nx = pos.dx + dir * runSpeed * dt;
    Rect probe =
        Rect.fromLTWH(nx - heroW / 2, pos.dy - heroH / 2, heroW, heroH);
    for (final Plat p in level.platforms) {
      final Rect r = p.rectAt(time);
      if (!probe.overlaps(r)) continue;
      // تجاهل المنصة التي نقف على سطحها (تداخل شعري من الأعلى)
      if (pos.dy + heroH / 2 <= r.top + 6) continue;
      if (dir > 0) {
        nx = r.left - heroW / 2;
      } else {
        nx = r.right + heroW / 2;
      }
      dir = -dir;
      events.add(GameEvent.bounce);
      probe = Rect.fromLTWH(nx - heroW / 2, pos.dy - heroH / 2, heroW, heroH);
    }
    pos = Offset(nx, pos.dy);

    // --- حركة عمودية + هبوط/اصطدام سقف ---
    final bool wasGrounded = grounded;
    final double prevBottom = pos.dy + heroH / 2;
    double ny = pos.dy + vy * dt;
    grounded = false;
    Plat? landedOn;
    probe = Rect.fromLTWH(pos.dx - heroW / 2, ny - heroH / 2, heroW, heroH);
    for (final Plat p in level.platforms) {
      final Rect r = p.rectAt(time);
      if (!probe.overlaps(r)) continue;
      if (vy >= 0 && prevBottom <= r.top + 10) {
        ny = r.top - heroH / 2;
        vy = 0;
        grounded = true;
        landedOn = p;
      } else if (vy < 0 && pos.dy - heroH / 2 >= r.bottom - 10) {
        ny = r.bottom + heroH / 2;
        vy = 0;
      }
      probe = Rect.fromLTWH(pos.dx - heroW / 2, ny - heroH / 2, heroW, heroH);
    }
    pos = Offset(pos.dx, ny);
    if (grounded) {
      _coyote = coyoteTime;
      _standingOn = landedOn;
      _standingOffset = landedOn?.offsetAt(time) ?? Offset.zero;
      if (!wasGrounded) {
        squash = -0.5;
        events.add(GameEvent.land);
        _burst(Offset(pos.dx, pos.dy + heroH / 2), Palette.muted, 5, 60,
            size: 3, gravity: 260);
      }
      runPhase += dt * 11;
    } else {
      _standingOn = null;
    }

    final Rect hero = heroRect;

    // النوابض
    for (final Offset s in level.springs) {
      final Rect springRect = Rect.fromLTWH(s.dx - 22, s.dy - 16, 44, 16);
      if (hero.overlaps(springRect) && vy >= -60) {
        vy = -1180;
        grounded = false;
        _jumpCutDone = true;
        squash = 0.8;
        events.add(GameEvent.spring);
        _burst(s, Palette.spring, 10, 170, size: 3.5);
      }
    }

    // العملات
    for (int i = 0; i < level.coins.length; i++) {
      if (takenCoins.contains(i)) continue;
      final Offset c = level.coins[i];
      if ((c - pos).distance < 34) {
        takenCoins.add(i);
        coinsCollected++;
        events.add(GameEvent.coin);
        floatTexts.add(FloatText(Offset(c.dx, c.dy - 18), '+1'));
        _burst(c, Palette.coin, 10, 150, size: 3.5, gravity: 200);
      }
    }

    // الحرّاس: دعس من فوق أو موت من الجانب
    for (final Enemy e in enemies) {
      if (!e.alive) continue;
      e.x += e.dir * e.def.speed * (0.8 + kDefaultContent.difficulty * 0.1) * dt;
      if (e.x < e.def.minX) {
        e.x = e.def.minX;
        e.dir = 1;
      } else if (e.x > e.def.maxX) {
        e.x = e.def.maxX;
        e.dir = -1;
      }
      if (hero.overlaps(e.rect)) {
        final bool stomp = vy > 60 && prevBottom <= e.rect.top + 16;
        if (stomp) {
          e.alive = false;
          vy = -640;
          _jumpCutDone = true;
          squash = 0.5;
          events.add(GameEvent.stomp);
          _burst(e.rect.center, Palette.enemy, 16, 220, size: 4.5);
          floatTexts.add(FloatText(Offset(e.x, e.rect.top - 14), 'أحسنت!'));
        } else {
          _die();
          return;
        }
      }
    }

    // الأشواك: منطقة قتل أضيق من الرسم قليلاً (رحمة باللاعب)
    for (final Rect s in level.spikes) {
      final Rect kill =
          Rect.fromLTWH(s.left + 5, s.top + 12, s.width - 10, s.height - 12);
      if (hero.overlaps(kill)) {
        _die();
        return;
      }
    }

    // المناشير
    for (final Saw saw in level.saws) {
      final Offset c = saw.centerAt(time);
      if ((c - pos).distance < Saw.radius + 13) {
        _die();
        return;
      }
    }

    // سقوط خارج العالم
    if (pos.dy - heroH / 2 > kWorldHeight + 40) {
      _die();
      return;
    }

    // بوابة النجم = فوز
    if (hero.overlaps(level.goal)) {
      won = true;
      events.add(GameEvent.win);
      const List<Color> confetti = <Color>[
        Palette.coin,
        Palette.scarf,
        Palette.grass,
        Palette.spring,
        Palette.paper,
      ];
      for (int i = 0; i < 5; i++) {
        _burst(level.goal.center, confetti[i], 16, 320,
            size: 4.5, gravity: 520);
      }
    }
  }
}

// ---------------------------------------------------------------------------
// عقد المحتوى والفحص — القالب لا يقبل محتوى مستحيلاً
// ---------------------------------------------------------------------------

/// حساب إطار العرض: العالم كامل الارتفاع دائماً داخل الشاشة مهما كان
/// حجمها أو اتجاهها. في الشاشات الضيقة يُصغَّر العالم ويُوسَّط عمودياً
/// (letterbox) بدل قصّ نصفه السفلي — إصلاح عيب أبعاد العرض الأول.
class GameViewport {
  const GameViewport({
    required this.scale,
    required this.viewWidth,
    required this.offsetY,
  });

  final double scale;
  final double viewWidth; // عرض العالم المرئي بوحدات العالم
  final double offsetY; // إزاحة رسم العالم من أعلى الشاشة (بكسل شاشة)

  static const double minViewWidth = 600;

  static GameViewport compute(Size size) {
    final double byHeight = size.height / kWorldHeight;
    final double byWidth = size.width / minViewWidth;
    final double scale = math.min(byHeight, byWidth);
    final double renderedHeight = kWorldHeight * scale;
    return GameViewport(
      scale: scale,
      viewWidth: size.width / scale,
      offsetY: math.max(0.0, (size.height - renderedHeight) / 2),
    );
  }

  /// هل العالم كاملاً داخل الشاشة بهذا الإطار؟
  bool fits(Size size) =>
      offsetY >= 0 && offsetY + kWorldHeight * scale <= size.height + 0.5;
}

/// ساعة خطوة ثابتة: الفيزياء تتقدم بخطوات 1/120 ثانية مهما كانت سرعة
/// تحديث الشاشة (٣٠/٦٠/١٢٠/١٤٤ هرتز)، فلا تتغير اللعبة باختلاف الجهاز.
class FixedStepClock {
  static const double step = 1 / 120;
  double _accumulator = 0;

  /// يعيد عدد خطوات الفيزياء الواجب تنفيذها لهذا الإطار.
  int advance(double frameSeconds) {
    final double frame = math.min(frameSeconds, 1 / 20);
    _accumulator += frame;
    int steps = 0;
    while (_accumulator >= step) {
      _accumulator -= step;
      steps++;
    }
    return steps;
  }
}

/// أصوات مسموحة في العقد — أسماء فقط، التنفيذ عند طبقة الواجهة.
enum SoundPack { none, soft, arcade }

/// محتوى لعبة كامل كما يعبّئه الذكاء الاصطناعي داخل القالب.
/// كل حقل له مدى آمن يفحصه [ContentValidator] قبل أي بناء.
class GameContent {
  const GameContent({
    required this.title,
    required this.heroName,
    this.heroKind = 'star',
    required this.difficulty,
    required this.soundPack,
    required this.levels,
  });

  final String title; // ٢–٤٠ محرفاً
  final String heroName; // ٢–٢٤ محرفاً
  final String heroKind; // شكل البطل المرسوم: star/cat/robot/bird/knight/fox/rabbit/frog
  final int difficulty; // ١–٥ (يحرّك سرعة الحرّاس فقط، لا الفيزياء)
  final SoundPack soundPack;
  final List<LevelDef> levels; // ١–١٢ مرحلة
}

/// لغة واجهة اللعبة: عربية RTL أو إنجليزية LTR، بحسب لغة المشروع في
/// الاستوديو. عالم اللعبة فيزيائي دائماً ولا يتأثر بهذا أبداً.
const bool kArabicUi = true;

/// نص واجهة بلغتين: يختار بحسب [kArabicUi].
String uiText(String ar, String en) => kArabicUi ? ar : en;

/// المحتوى الافتراضي المدمج مع القالب (عرض «قفزة النجم»).
final GameContent kDefaultContent = GameContent(
  // flagship:title
  title: 'قفزة النجم',
  // flagship:heroName
  heroName: 'النجم الصغير',
  // flagship:heroKind
  heroKind: 'star',
  // flagship:difficulty
  difficulty: 2,
  // flagship:soundPack
  soundPack: SoundPack.soft,
  levels: <LevelDef>[
    // flagship:levels-begin
  // ١ — تعلّم: أرض، فجوة صغيرة، أشواك قصيرة، بوابة.
  LevelDef(
    name: 'الخطوة الأولى',
    hint: 'المس الشاشة للقفز — واضغط مطوّلاً لقفزة أعلى',
    width: 1500,
    start: Offset(90, 430),
    goal: Rect.fromLTWH(1360, 368, 64, 92),
    platforms: <Plat>[
      Plat(0, 460, 520, 80),
      Plat(620, 460, 380, 80),
      Plat(1120, 460, 380, 80),
    ],
    coins: <Offset>[
      Offset(300, 410), Offset(360, 410), Offset(420, 410),
      Offset(570, 380), // فوق الفجوة
      Offset(700, 380), Offset(760, 380),
      Offset(1060, 380),
      Offset(1240, 410), Offset(1300, 410),
    ],
    spikes: <Rect>[Rect.fromLTWH(880, 434, 90, 26)],
  ),
  // ٢ — درجات صاعدة ونابض.
  LevelDef(
    name: 'درج النجوم',
    hint: 'النابض الأزرق يقذفك عالياً',
    width: 1700,
    start: Offset(90, 430),
    goal: Rect.fromLTWH(1540, 148, 64, 92),
    platforms: <Plat>[
      Plat(0, 460, 420, 80),
      Plat(480, 396, 170, 24),
      Plat(720, 332, 170, 24),
      Plat(960, 396, 170, 24),
      Plat(1200, 460, 220, 80),
      Plat(1470, 240, 230, 24),
    ],
    coins: <Offset>[
      Offset(540, 346),
      Offset(600, 346),
      Offset(780, 282),
      Offset(840, 282),
      Offset(1020, 346),
      Offset(1080, 346),
      Offset(1280, 410),
      Offset(1340, 410),
      Offset(1520, 190),
      Offset(1580, 190),
    ],
    springs: <Offset>[Offset(1380, 460)],
    spikes: <Rect>[Rect.fromLTWH(430, 514, 740, 26)],
  ),
  // ٣ — منصة متحركة فوق حفرة ومنشار متأرجح.
  LevelDef(
    name: 'جسر الريح',
    hint: 'انتظر المنصة المتحركة… ثم اقفز',
    width: 1800,
    start: Offset(90, 430),
    goal: Rect.fromLTWH(1640, 368, 64, 92),
    platforms: <Plat>[
      Plat(0, 460, 460, 80),
      Plat(640, 420, 140, 22, moveRange: 110, moveSpeed: 0.22),
      Plat(1020, 460, 340, 80),
      Plat(1460, 460, 340, 80),
    ],
    coins: <Offset>[
      Offset(560, 360),
      Offset(640, 340),
      Offset(720, 360),
      Offset(800, 360),
      Offset(880, 380),
      Offset(1120, 410),
      Offset(1180, 410),
      Offset(1400, 380),
      Offset(1540, 410),
    ],
    saws: <Saw>[Saw(1240, 404, moveRange: 70, moveSpeed: 0.35)],
    spikes: <Rect>[Rect.fromLTWH(470, 514, 540, 26)],
  ),
  // ٤ — حرّاس دورية: اقفز فوقهم أو ادعسهم.
  LevelDef(
    name: 'دورية الحرّاس',
    hint: 'ادعس الحارس من فوق لترتدّ — ولمسه من الجانب يؤذيك',
    width: 1900,
    start: Offset(90, 430),
    goal: Rect.fromLTWH(1740, 368, 64, 92),
    platforms: <Plat>[
      Plat(0, 460, 560, 80),
      Plat(660, 460, 520, 80),
      Plat(760, 352, 180, 24),
      Plat(1280, 460, 620, 80),
      Plat(1420, 352, 180, 24),
    ],
    coins: <Offset>[
      Offset(610, 380),
      Offset(800, 302),
      Offset(850, 302),
      Offset(900, 302),
      Offset(1230, 380),
      Offset(1460, 302),
      Offset(1510, 302),
      Offset(1560, 302),
      Offset(1660, 410),
    ],
    enemies: <EnemyDef>[
      EnemyDef(900, 460, 720, 1120),
      EnemyDef(1520, 460, 1360, 1680, speed: 70),
    ],
  ),
  // ٥ — برج الارتداد: درجات صاعدة متعرجة، كل درجة ضمن مدى قفزة آمنة
  // (فجوة ≤ ١٠٠ وارتفاع ≤ ٩٦) حتى يثبت البوت إمكان إنهائها آلياً.
  LevelDef(
    name: 'برج الارتداد',
    hint: 'اصعد الدرجات درجة درجة حتى بوابة النجم',
    width: 1200,
    start: Offset(90, 470),
    goal: Rect.fromLTWH(1020, 78, 64, 92),
    platforms: <Plat>[
      Plat(0, 500, 1200, 40),
      Plat(0, 0, 36, 540), // جدار أيسر
      Plat(1164, 0, 36, 540), // جدار أيمن
      Plat(200, 404, 240, 22),
      Plat(520, 308, 240, 22),
      Plat(840, 212, 240, 22),
      Plat(920, 170, 244, 22),
    ],
    coins: <Offset>[
      Offset(280, 354),
      Offset(360, 354),
      Offset(600, 258),
      Offset(680, 258),
      Offset(900, 162),
      Offset(960, 162),
      Offset(1040, 120),
      Offset(1100, 120),
    ],
    spikes: <Rect>[Rect.fromLTWH(520, 474, 160, 26)],
  ),
  // ٦ — القمة: كل شيء معاً، أطول مرحلة.
  LevelDef(
    name: 'قمة النجم',
    hint: 'كل ما تعلّمته… في مرحلة واحدة',
    width: 2400,
    start: Offset(90, 430),
    goal: Rect.fromLTWH(2240, 248, 64, 92),
    platforms: <Plat>[
      Plat(0, 460, 440, 80),
      Plat(540, 396, 160, 24),
      Plat(800, 460, 420, 80),
      Plat(1330, 420, 140, 22, moveRange: 90, moveSpeed: 0.28, vertical: true),
      Plat(1600, 460, 380, 80),
      Plat(2040, 340, 360, 24),
    ],
    coins: <Offset>[
      Offset(590, 346),
      Offset(650, 346),
      Offset(760, 380),
      Offset(920, 410),
      Offset(980, 410),
      Offset(1400, 320),
      Offset(1720, 410),
      Offset(1780, 410),
      Offset(2120, 290),
      Offset(2180, 290),
    ],
    spikes: <Rect>[
      Rect.fromLTWH(450, 514, 340, 26),
      Rect.fromLTWH(1040, 434, 110, 26),
    ],
    saws: <Saw>[Saw(1830, 404, moveRange: 80, moveSpeed: 0.4)],
    enemies: <EnemyDef>[EnemyDef(900, 460, 840, 1000, speed: 65)],
    springs: <Offset>[Offset(1940, 460)],
  ),
    // flagship:levels-end
  ],
);

class ContentIssue {
  const ContentIssue(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => '$code: $message';
}

/// مدقق عقد المحتوى: يرفض المحتوى المستحيل قبل البناء.
/// حدود القفز مشتقة من فيزياء القالب نفسها مع هامش أمان:
/// أقصى ارتفاع قفزة ≈ ١٧٠، وأقصى مسافة ≈ ٢٠٠، فالآمن ١٤٠ و١٧٠.
class ContentValidator {
  static const double maxSafeRise = 140;
  static const double maxSafeGap = 170;
  static const double springRise = 330; // قذفة النابض ≈ ٣٣٠

  static List<ContentIssue> validate(GameContent content) {
    final List<ContentIssue> issues = <ContentIssue>[];
    void add(String code, String message) =>
        issues.add(ContentIssue(code, message));

    if (content.title.trim().length < 2 || content.title.trim().length > 40) {
      add('title', uiText('اسم اللعبة يجب أن يكون بين محرفين و٤٠ محرفاً', 'The game title must be 2-40 characters'));
    }
    if (content.heroName.trim().length < 2 ||
        content.heroName.trim().length > 24) {
      add('hero', uiText('اسم البطل يجب أن يكون بين محرفين و٢٤ محرفاً', 'The hero name must be 2-24 characters'));
    }
    if (content.difficulty < 1 || content.difficulty > 5) {
      add('difficulty', uiText('الصعوبة يجب أن تكون بين ١ و٥', 'Difficulty must be between 1 and 5'));
    }
    if (content.levels.isEmpty || content.levels.length > 12) {
      add('levels', uiText('عدد المراحل يجب أن يكون بين ١ و١٢', 'Levels must be between 1 and 12'));
    }
    for (int i = 0; i < content.levels.length; i++) {
      issues.addAll(validateLevel(content.levels[i], i));
    }
    return issues;
  }

  static List<ContentIssue> validateLevel(LevelDef level, int index) {
    final List<ContentIssue> issues = <ContentIssue>[];
    final String at = 'المرحلة ${index + 1} «${level.name}»';
    void add(String code, String message) =>
        issues.add(ContentIssue(code, '$at: $message'));

    if (level.name.trim().isEmpty || level.name.length > 40) {
      add('level-name', uiText('اسم المرحلة فارغ أو أطول من ٤٠ محرفاً', 'Level name is empty or over 40 characters'));
    }
    if (level.width < 900 || level.width > 3200) {
      add('level-width', 'عرض المرحلة ${level.width} خارج المدى ٩٠٠–٣٢٠٠');
    }
    if (level.platforms.length < 2 || level.platforms.length > 40) {
      add('platforms', 'عدد المنصات خارج المدى ٢–٤٠');
    }
    if (level.coins.length > 30) {
      add('coins', uiText('عملات أكثر من ٣٠', 'More than 30 coins'));
    }
    bool inside(Offset o) =>
        o.dx >= 0 && o.dx <= level.width && o.dy >= 0 && o.dy <= kWorldHeight;
    if (!inside(level.start)) add('start', uiText('نقطة البداية خارج المرحلة', 'Start point is outside the level'));
    if (!inside(level.goal.center) || level.goal.right > level.width) {
      add('goal', uiText('بوابة النجم خارج المرحلة', 'Star gate is outside the level'));
    }
    for (final Offset c in level.coins) {
      if (!inside(c)) add('coin-outside', 'عملة خارج حدود المرحلة عند $c');
    }
    for (final Plat p in level.platforms) {
      if ((p.w < 40 && p.h < 100) || p.w < 24 || p.h < 12) {
        // الجدران الطويلة مسموحة
        add('platform-size', 'منصة أصغر من الحد الآمن عند (${p.x}, ${p.y})');
      }
      if (p.moveRange < 0 || p.moveRange > 220) {
        add('platform-move', 'مدى حركة منصة خارج ٠–٢٢٠');
      }
      if (p.moveSpeed < 0 || p.moveSpeed > 0.8) {
        add('platform-speed', 'سرعة منصة خارج ٠–٠٫٨ دورة/ثانية');
      }
    }
    for (final EnemyDef e in level.enemies) {
      if (e.speed < 20 || e.speed > 130) {
        add('enemy-speed', 'سرعة حارس خارج ٢٠–١٣٠');
      }
      if (e.maxX - e.minX < 60) {
        add('enemy-patrol', 'مسار دورية حارس أقصر من ٦٠');
      }
    }
    for (final Saw saw in level.saws) {
      if (saw.moveSpeed < 0 || saw.moveSpeed > 0.9) {
        add('saw-speed', 'سرعة منشار خارج ٠–٠٫٩ دورة/ثانية');
      }
    }

    // قابلية الوصول: رسم منصات، حافة إن أمكن القفز/السقوط/النابض بينها.
    final List<Rect> rects =
        level.platforms.map((Plat p) => p.rectAt(0)).toList();
    // المنصات المتحركة تتسع بمدى حركتها في حساب الوصول.
    Rect reachRect(int i) {
      final Plat p = level.platforms[i];
      final Rect r = rects[i];
      if (p.moveRange == 0) return r;
      return p.vertical
          ? Rect.fromLTRB(
              r.left, r.top - p.moveRange, r.right, r.bottom + p.moveRange)
          : Rect.fromLTRB(
              r.left - p.moveRange, r.top, r.right + p.moveRange, r.bottom);
    }

    bool canReach(int from, int to) {
      final Rect a = reachRect(from);
      final Rect b = reachRect(to);
      final double gap = b.left > a.right
          ? b.left - a.right
          : (a.left > b.right ? a.left - b.right : 0);
      final double rise = a.top - b.top; // موجب = الهدف أعلى
      if (gap <= maxSafeGap && rise <= maxSafeRise) return true;
      // نابض قرب منصة الانطلاق يرفع حد الارتفاع.
      for (final Offset spring in level.springs) {
        final bool nearFrom = spring.dx >= a.left - 60 &&
            spring.dx <= a.right + 60 &&
            (spring.dy - a.top).abs() < 30;
        if (nearFrom && gap <= maxSafeGap + 60 && rise <= springRise) {
          return true;
        }
      }
      return false;
    }

    int? platformUnder(Offset point, double maxDrop) {
      int? best;
      double bestDrop = double.infinity;
      for (int i = 0; i < rects.length; i++) {
        final Rect r = reachRect(i);
        if (point.dx < r.left - 20 || point.dx > r.right + 20) continue;
        final double drop = r.top - point.dy;
        if (drop >= -60 && drop <= maxDrop && drop < bestDrop) {
          bestDrop = drop;
          best = i;
        }
      }
      return best;
    }

    final int? startPlat = platformUnder(level.start, 160);
    final int? goalPlat =
        platformUnder(Offset(level.goal.center.dx, level.goal.bottom), 30);
    if (startPlat == null) {
      add('start-platform', uiText('لا منصة تحت نقطة البداية', 'No platform under the start point'));
      return issues;
    }
    if (goalPlat == null) {
      add('goal-platform', uiText('لا منصة تحت بوابة النجم', 'No platform under the star gate'));
      return issues;
    }
    final Set<int> seen = <int>{startPlat};
    final List<int> queue = <int>[startPlat];
    while (queue.isNotEmpty) {
      final int cur = queue.removeLast();
      for (int i = 0; i < rects.length; i++) {
        if (!seen.contains(i) && canReach(cur, i)) {
          seen.add(i);
          queue.add(i);
        }
      }
    }
    if (!seen.contains(goalPlat)) {
      add('unreachable-goal',
          uiText('بوابة النجم غير قابلة للوصول: فجوة أو ارتفاع يتجاوز قدرة القفزة', 'The star gate is unreachable: a gap or rise beyond jump ability'));
    }
    return issues;
  }
}

// ---------------------------------------------------------------------------
// تقدّم اللاعب — يُحفظ فور كل تغيير (فتح مراحل، نجوم، عملات، كتم)
// ---------------------------------------------------------------------------

class Progress {
  int unlocked = 1; // عدد المراحل المفتوحة
  final Map<int, int> stars = <int, int>{};
  final Map<int, int> bestCoins = <int, int>{};
  bool muted = false;

  int get totalStars => stars.values.fold(0, (int a, int b) => a + b);
  int get totalCoins => bestCoins.values.fold(0, (int a, int b) => a + b);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'unlocked': unlocked,
        'stars': stars.map((int k, int v) => MapEntry<String, int>('$k', v)),
        'bestCoins':
            bestCoins.map((int k, int v) => MapEntry<String, int>('$k', v)),
        'muted': muted,
      };

  static Progress fromJson(Map<String, dynamic> json) {
    final Progress p = Progress();
    p.unlocked = (json['unlocked'] as num?)?.toInt() ?? 1;
    void readMap(String key, Map<int, int> into) {
      final Object? raw = json[key];
      if (raw is Map) {
        raw.forEach((Object? k, Object? v) {
          final int? ik = int.tryParse('$k');
          if (ik != null && v is num) into[ik] = v.toInt();
        });
      }
    }

    readMap('stars', p.stars);
    readMap('bestCoins', p.bestCoins);
    p.muted = json['muted'] == true;
    if (p.unlocked < 1) p.unlocked = 1;
    if (p.unlocked > kLevels.length) p.unlocked = kLevels.length;
    return p;
  }

  Future<void> persist() => AppStore.save(toJson());
}

// ---------------------------------------------------------------------------
// التطبيق والشاشات
// ---------------------------------------------------------------------------

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // كل الاتجاهات مسموحة: GameViewport يُبقي العالم كاملاً داخل الشاشة
  // في العمودي والأفقي معاً، فلا حاجة لفرض اتجاه على اللاعب.
  SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const StarLeapApp());
}

class StarLeapApp extends StatefulWidget {
  const StarLeapApp({super.key});

  @override
  State<StarLeapApp> createState() => _StarLeapAppState();
}

class _StarLeapAppState extends State<StarLeapApp> {
  Progress? _progress;
  final List<ContentIssue> _contentIssues =
      ContentValidator.validate(kDefaultContent);

  @override
  void initState() {
    super.initState();
    AppStore.load().then((Map<String, dynamic> data) {
      if (mounted) setState(() => _progress = Progress.fromJson(data));
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kDefaultContent.title,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Palette.skyBottom,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: Palette.skyTop,
      ),
      // العربية RTL للواجهة كلها. عالم اللعبة يُرسم بإحداثيات فيزيائية
      // داخل CustomPainter فلا يتأثر بالاتجاه إطلاقاً.
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: kArabicUi ? TextDirection.rtl : TextDirection.ltr,
        child: child ?? const SizedBox.shrink(),
      ),
      home: _contentIssues.isNotEmpty
          ? Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    uiText('محتوى اللعبة غير صالح للعب:\n',
                            'This game content cannot be played:\n') +
                        _contentIssues.join('\n'),
                    style:
                        const TextStyle(color: Palette.paper, fontSize: 16),
                  ),
                ),
              ),
            )
          : _progress == null
              ? const Scaffold(
                  body: Center(
                      child:
                          CircularProgressIndicator(color: Palette.coin)))
              : HomeScreen(progress: _progress!),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.progress});
  final Progress progress;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Progress get progress => widget.progress;

  Future<void> _play(int index) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(progress: progress, levelIndex: index),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final int nextLevel = math
        .min(progress.unlocked - 1, kLevels.length - 1)
        .clamp(0, kLevels.length - 1);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Palette.skyTop, Palette.skyBottom],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final bool wide = c.maxWidth > 640;
              final Widget header = SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    const CustomPaint(
                      size: Size(120, 110),
                      painter: _HeroPortraitPainter(),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      kDefaultContent.title,
                      style: const TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w900,
                        color: Palette.paper,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      uiText(
                          '${kDefaultContent.heroName} يجري وحده… ولمستك الوحيدة هي القفز',
                          '${kDefaultContent.heroName} runs on its own… your only touch is the jump'),
                      style: const TextStyle(
                          fontSize: 16, color: Palette.muted),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: <Widget>[
                        _Chip(
                          icon: Icons.star_rounded,
                          label:
                              '${progress.totalStars} / ${kLevels.length * 3}',
                        ),
                        _Chip(
                          icon: Icons.monetization_on_rounded,
                          label: '${progress.totalCoins}',
                        ),
                        IconButton.filledTonal(
                          tooltip: progress.muted
                              ? uiText('تشغيل الصوت والاهتزاز',
                                  'Turn sound and vibration on')
                              : uiText('كتم الصوت والاهتزاز',
                                  'Mute sound and vibration'),
                          onPressed: () {
                            setState(() => progress.muted = !progress.muted);
                            progress.persist();
                          },
                          icon: Icon(progress.muted
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Palette.coin,
                        foregroundColor: Palette.ink,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 36, vertical: 16),
                        textStyle: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                      onPressed: () => _play(nextLevel),
                      icon: const Icon(Icons.play_arrow_rounded, size: 28),
                      label: Text(
                          progress.unlocked > 1
                              ? uiText('أكمل اللعب', 'Keep playing')
                              : uiText('ابدأ اللعب', 'Start playing')),
                    ),
                  ],
                ),
              );
              final Widget levels = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    uiText('المراحل', 'Levels'),
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Palette.paper),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.25,
                      ),
                      itemCount: kLevels.length,
                      itemBuilder: (BuildContext context, int i) {
                        final bool locked = i >= progress.unlocked;
                        final int stars = progress.stars[i] ?? 0;
                        return Material(
                          color: locked
                              ? Palette.ink.withOpacity(0.35)
                              : Palette.paper.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: locked ? null : () => _play(i),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    if (locked)
                                      const Icon(Icons.lock_rounded,
                                          color: Palette.muted, size: 26)
                                    else
                                      Text('${i + 1}',
                                          style: const TextStyle(
                                              fontSize: 26,
                                              fontWeight: FontWeight.w900,
                                              color: Palette.paper)),
                                    const SizedBox(height: 2),
                                    Text(
                                      kLevels[i].name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 13, color: Palette.muted),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: List<Widget>.generate(
                                        3,
                                        (int s) => Icon(
                                          s < stars
                                              ? Icons.star_rounded
                                              : Icons.star_border_rounded,
                                          size: 18,
                                          color: s < stars
                                              ? Palette.coin
                                              : Palette.muted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    uiText(
                        'كيف تلعب؟ البطل يجري ويرتدّ عن الجدران وحده. المس أي مكان للقفز، واضغط مطوّلاً لقفزة أعلى. اجمع العملات، ادعس الحرّاس، واصل إلى بوابة النجم.',
                        'How to play: the hero runs and bounces off walls on its own. Tap anywhere to jump, hold for a higher jump. Collect coins, stomp guards, and reach the star gate.'),
                    style: const TextStyle(
                        fontSize: 13, color: Palette.muted, height: 1.5),
                  ),
                ],
              );
              return Padding(
                padding: const EdgeInsets.all(20),
                child: wide
                    ? Row(
                        children: <Widget>[
                          Expanded(child: header),
                          const SizedBox(width: 24),
                          Expanded(child: levels),
                        ],
                      )
                    : Column(
                        children: <Widget>[
                          Flexible(child: header),
                          const SizedBox(height: 20),
                          Expanded(child: levels),
                        ],
                      ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Palette.paper.withOpacity(0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, color: Palette.coin, size: 20),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(
                  color: Palette.paper,
                  fontSize: 16,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class GameScreen extends StatefulWidget {
  const GameScreen(
      {super.key, required this.progress, required this.levelIndex});
  final Progress progress;
  final int levelIndex;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late int _levelIndex;
  late GameWorld _world;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  final FixedStepClock _clock = FixedStepClock();
  double _cameraX = 0;
  double _shake = 0;
  bool _paused = false;
  bool _showHint = true;
  bool _savedWin = false;

  LevelDef get _level => kLevels[_levelIndex];

  @override
  void initState() {
    super.initState();
    _levelIndex = widget.levelIndex;
    _world = GameWorld(_level);
    _ticker = createTicker(_onTick)..start();
    Future<void>.delayed(const Duration(seconds: 4), () {
      if (mounted) setState(() => _showHint = false);
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _loadLevel(int index) {
    setState(() {
      _levelIndex = index;
      _world = GameWorld(_level);
      _cameraX = 0;
      _paused = false;
      _savedWin = false;
      _showHint = true;
    });
    Future<void>.delayed(const Duration(seconds: 4), () {
      if (mounted) setState(() => _showHint = false);
    });
  }

  void _feedback(GameEvent e) {
    if (e == GameEvent.death) _shake = 1;
    // حزمة الصوت من عقد المحتوى: none صامتة، soft اهتزاز فقط،
    // arcade اهتزاز + صوتا نظام. الكتم اليدوي يوقف الكل دائماً.
    if (widget.progress.muted ||
        kDefaultContent.soundPack == SoundPack.none) {
      return;
    }
    final bool sounds = kDefaultContent.soundPack == SoundPack.arcade;
    switch (e) {
      case GameEvent.coin:
        HapticFeedback.selectionClick();
        if (sounds) SystemSound.play(SystemSoundType.click);
      case GameEvent.jump:
        HapticFeedback.lightImpact();
      case GameEvent.death:
        HapticFeedback.heavyImpact();
      case GameEvent.win:
        HapticFeedback.mediumImpact();
        if (sounds) SystemSound.play(SystemSoundType.alert);
      case GameEvent.stomp:
      case GameEvent.spring:
        HapticFeedback.mediumImpact();
      case GameEvent.land:
      case GameEvent.bounce:
      case GameEvent.respawn:
        break;
    }
  }

  void _onTick(Duration elapsed) {
    final double frame =
        math.min((elapsed - _last).inMicroseconds / 1e6, 1 / 20);
    _last = elapsed;
    if (_paused) return;
    final int steps = _clock.advance(frame);
    for (int i = 0; i < steps; i++) {
      _world.step(FixedStepClock.step);
    }
    for (final GameEvent e in _world.events) {
      _feedback(e);
      if (e == GameEvent.win && !_savedWin) {
        _savedWin = true;
        final Progress p = widget.progress;
        final int earned = _world.stars;
        if (earned > (p.stars[_levelIndex] ?? 0)) {
          p.stars[_levelIndex] = earned;
        }
        if (_world.coinsCollected > (p.bestCoins[_levelIndex] ?? 0)) {
          p.bestCoins[_levelIndex] = _world.coinsCollected;
        }
        if (_levelIndex + 2 > p.unlocked && _levelIndex + 1 < kLevels.length) {
          p.unlocked = _levelIndex + 2;
        }
        p.persist();
      }
    }
    _world.events.clear();
    _shake = math.max(0, _shake - frame * 3.2);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints c) {
          final GameViewport viewport =
              GameViewport.compute(Size(c.maxWidth, c.maxHeight));
          assert(viewport.fits(Size(c.maxWidth, c.maxHeight)));
          final double scale = viewport.scale;
          final double viewWidth = viewport.viewWidth;
          // كاميرا تتبع البطل بسلاسة وتُحبس داخل حدود المرحلة
          final double target = (_world.pos.dx - viewWidth * 0.38)
              .clamp(0.0, math.max(0.0, _level.width - viewWidth));
          _cameraX += (target - _cameraX) * 0.18;
          if ((_world.pos.dx - _cameraX).abs() > viewWidth) {
            _cameraX = target; // بعد إعادة الإحياء لا ننزلق عبر المرحلة
          }
          final double shakeX = _shake == 0
              ? 0
              : (math.Random().nextDouble() - 0.5) * 14 * _shake;
          final double shakeY = _shake == 0
              ? 0
              : (math.Random().nextDouble() - 0.5) * 10 * _shake;

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) {
                  if (!_paused && !_world.won) _world.pressJump();
                },
                onTapUp: (_) => _world.releaseJump(),
                onTapCancel: () => _world.releaseJump(),
                child: CustomPaint(
                  painter: _GamePainter(
                    world: _world,
                    cameraX: _cameraX + shakeX,
                    cameraY: shakeY,
                    scale: scale,
                    viewWidth: viewWidth,
                    offsetY: viewport.offsetY,
                  ),
                ),
              ),
              // شريط علوي مثبّت أعلى الشاشة صراحة (كان يتوسطها داخل Stack)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: 760,
                        child: Row(
                          children: <Widget>[
                            _Chip(
                              icon: Icons.monetization_on_rounded,
                              label:
                                  '${_world.coinsCollected} / ${_world.totalCoins}',
                            ),
                            const SizedBox(width: 8),
                            _Chip(
                              icon: Icons.favorite_rounded,
                              label: uiText('محاولات: ${_world.deaths + 1}',
                                  'Attempts: ${_world.deaths + 1}'),
                            ),
                            const SizedBox(width: 12),
                            // اسم مرحلة طويل (حتى ٤٠ محرفاً بالعقد) يجب أن
                            // يُختصر لا أن يدفع الشريط خارج عرضه فيفيض.
                            Expanded(
                              child: Text(
                                '${_levelIndex + 1}. ${_level.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: Palette.paper,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800),
                              ),
                            ),
                            const SizedBox(width: 12),
                            IconButton.filledTonal(
                              tooltip: uiText('إعادة المرحلة', 'Restart level'),
                              onPressed: () => _loadLevel(_levelIndex),
                              icon: const Icon(Icons.replay_rounded),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filledTonal(
                              tooltip: _paused
                                  ? uiText('متابعة', 'Resume')
                                  : uiText('إيقاف مؤقت', 'Pause'),
                              onPressed: () =>
                                  setState(() => _paused = !_paused),
                              icon: Icon(_paused
                                  ? Icons.play_arrow_rounded
                                  : Icons.pause_rounded),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (_showHint && !_world.won)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 26,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(
                        color: Palette.ink.withOpacity(0.55),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _level.hint,
                        style:
                            const TextStyle(color: Palette.paper, fontSize: 16),
                      ),
                    ),
                  ),
                ),
              if (_paused) _overlayPause(),
              if (_world.won) _overlayWin(),
            ],
          );
        },
      ),
    );
  }

  Widget _overlayShell(List<Widget> children) {
    return Container(
      color: Palette.ink.withOpacity(0.55),
      alignment: Alignment.center,
      child: Container(
        width: 340,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Palette.paper,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }

  Widget _overlayPause() {
    return _overlayShell(<Widget>[
      Text(uiText('إيقاف مؤقت', 'Paused'),
          style: const TextStyle(
              fontSize: 26, fontWeight: FontWeight.w900, color: Palette.ink)),
      const SizedBox(height: 18),
      FilledButton.icon(
        onPressed: () => setState(() => _paused = false),
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(uiText('متابعة', 'Resume')),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: () => _loadLevel(_levelIndex),
        icon: const Icon(Icons.replay_rounded),
        label: Text(uiText('إعادة المرحلة', 'Restart level')),
      ),
      const SizedBox(height: 10),
      TextButton.icon(
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.home_rounded),
        label: Text(uiText('العودة للرئيسية', 'Back to home')),
      ),
    ]);
  }

  Widget _overlayWin() {
    final bool hasNext = _levelIndex + 1 < kLevels.length;
    return _overlayShell(<Widget>[
      Text(uiText('أحسنت! وصلت إلى النجم', 'Well done! You reached the star'),
          style: const TextStyle(
              fontSize: 24, fontWeight: FontWeight.w900, color: Palette.ink)),
      const SizedBox(height: 12),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List<Widget>.generate(
          3,
          (int i) => TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: Duration(milliseconds: 350 + i * 220),
            curve: Curves.elasticOut,
            builder: (BuildContext context, double v, Widget? child) =>
                Transform.scale(scale: v, child: child),
            child: Icon(
              i < _world.stars ? Icons.star_rounded : Icons.star_border_rounded,
              size: 54,
              color: i < _world.stars ? Palette.coinEdge : Palette.muted,
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        uiText(
            'عملات: ${_world.coinsCollected} / ${_world.totalCoins}   •   موتات: ${_world.deaths}',
            'Coins: ${_world.coinsCollected} / ${_world.totalCoins}   •   Deaths: ${_world.deaths}'),
        style: const TextStyle(fontSize: 16, color: Palette.ink),
      ),
      const SizedBox(height: 4),
      Text(
        _world.stars == 3
            ? uiText('مرحلة كاملة بلا خطأ!', 'A flawless level!')
            : uiText('نجمة للعملات (٧٠٪) ونجمة لبلا موت — جرّب مجدداً؟',
                'One star for coins (70%), one for no deaths — try again?'),
        style: const TextStyle(fontSize: 14, color: Palette.enemyShade),
      ),
      const SizedBox(height: 18),
      if (hasNext)
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: Palette.coin,
            foregroundColor: Palette.ink,
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            textStyle:
                const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          onPressed: () => _loadLevel(_levelIndex + 1),
          icon: const Icon(Icons.arrow_back_rounded),
          label: Text(uiText('المرحلة التالية', 'Next level')),
        )
      else
        Text(
            uiText('أنهيت كل المراحل — أنت نجم حقيقي!',
                'You finished every level — a true star!'),
            style: const TextStyle(
                fontSize: 17, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          OutlinedButton.icon(
            onPressed: () => _loadLevel(_levelIndex),
            icon: const Icon(Icons.replay_rounded),
            label: Text(uiText('إعادة', 'Replay')),
          ),
          const SizedBox(width: 10),
          TextButton.icon(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.home_rounded),
            label: Text(uiText('الرئيسية', 'Home')),
          ),
        ],
      ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// الرسم بالكود — لا أصول إطلاقاً. كل الإحداثيات فيزيائية (يسار=0) ولا
// علاقة لها باتجاه الواجهة RTL.
// ---------------------------------------------------------------------------

class _GamePainter extends CustomPainter {
  _GamePainter({
    required this.world,
    required this.cameraX,
    required this.cameraY,
    required this.scale,
    required this.viewWidth,
    required this.offsetY,
  });

  final GameWorld world;
  final double cameraX;
  final double cameraY;
  final double scale;
  final double viewWidth;
  final double offsetY;

  LevelDef get level => world.level;

  @override
  void paint(Canvas canvas, Size size) {
    // سماء متدرجة
    final Rect screen = Offset.zero & size;
    canvas.drawRect(
      screen,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Palette.skyTop, Palette.skyBottom],
        ).createShader(screen),
    );

    canvas.save();
    canvas.translate(0, offsetY);
    canvas.scale(scale);

    _drawStars(canvas);
    _drawHills(canvas, 0.25, 430, Palette.hillFar, 46);
    _drawHills(canvas, 0.5, 478, Palette.hillNear, 34);
    _drawMoon(canvas);
    _drawWorldMotif(canvas);

    canvas.translate(-cameraX, cameraY);

    _drawGoal(canvas);
    for (final Plat p in level.platforms) {
      _drawPlatform(canvas, p.rectAt(world.time));
    }
    for (final Rect s in level.spikes) {
      _drawSpikes(canvas, s);
    }
    for (final Offset s in level.springs) {
      _drawSpring(canvas, s);
    }
    for (int i = 0; i < level.coins.length; i++) {
      if (!world.takenCoins.contains(i)) {
        _drawCoin(canvas, level.coins[i], i);
      }
    }
    for (final Saw saw in level.saws) {
      _drawSaw(canvas, saw.centerAt(world.time));
    }
    for (final Enemy e in world.enemies) {
      if (e.alive) _drawEnemy(canvas, e);
    }
    if (!world.dead) _drawHero(canvas, world.pos, world.dir);

    // جزيئات
    for (final Particle p in world.particles) {
      final double a = (p.life / p.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        p.pos,
        p.size * a + 0.5,
        Paint()..color = p.color.withOpacity(a),
      );
    }
    // نصوص عائمة (+1، أحسنت!)
    for (final FloatText f in world.floatTexts) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: f.text,
          style: TextStyle(
            color: Palette.paper.withOpacity((f.life / 0.8).clamp(0.0, 1.0)),
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, f.pos - Offset(tp.width / 2, tp.height / 2));
    }

    canvas.restore();
  }

  void _drawStars(Canvas canvas) {
    final math.Random rng = math.Random(42);
    final Paint paint = Paint()..color = Palette.paper;
    for (int i = 0; i < 90; i++) {
      final double x = rng.nextDouble() * (viewWidth + 200) -
          (cameraX * 0.12) % (viewWidth + 200);
      final double y = rng.nextDouble() * 300;
      final double tw =
          0.35 + 0.65 * (0.5 + 0.5 * math.sin(world.time * 2 + i));
      paint.color = Palette.paper.withOpacity(0.55 * tw);
      canvas.drawCircle(Offset(x, y), 1.4 + rng.nextDouble() * 1.6, paint);
    }
  }

  void _drawMoon(Canvas canvas) {
    final Offset c = Offset(viewWidth - 110 - cameraX * 0.05, 86);
    canvas.drawCircle(c, 40, Paint()..color = Palette.gate.withOpacity(0.22));
    canvas.drawCircle(c, 30, Paint()..color = Palette.gate);
    canvas.drawCircle(
        c + const Offset(13, -7), 25, Paint()..color = Palette.skyTop);
  }

  void _drawHills(
      Canvas canvas, double parallax, double baseY, Color color, double amp) {
    final Path path = Path()..moveTo(-60, kWorldHeight);
    final double off = cameraX * parallax;
    for (double x = -60; x <= viewWidth + 60; x += 30) {
      final double y = baseY -
          amp * (0.5 + 0.5 * math.sin((x + off) * 0.008)) -
          amp * 0.4 * math.sin((x + off) * 0.021 + 1.7);
      path.lineTo(x, y);
    }
    path
      ..lineTo(viewWidth + 60, kWorldHeight)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawPlatform(Canvas canvas, Rect r) {
    final RRect body = RRect.fromRectAndRadius(r, const Radius.circular(10));
    canvas.drawRRect(body, Paint()..color = Palette.ground);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(r.left, r.top, r.width, math.min(16, r.height)),
        topLeft: const Radius.circular(10),
        topRight: const Radius.circular(10),
      ),
      Paint()..color = Palette.grass,
    );
    // نقاط صخرية ثابتة (بذرة من الموضع — لا وميض بين الإطارات)
    final math.Random rng = math.Random((r.left * 31 + r.top).round());
    final Paint rock = Paint()..color = Palette.groundEdge;
    final int count = (r.width / 70).floor();
    for (int i = 0; i < count; i++) {
      if (r.height < 34) break;
      canvas.drawCircle(
        Offset(r.left + 24 + rng.nextDouble() * (r.width - 48),
            r.top + 30 + rng.nextDouble() * (r.height - 42)),
        3 + rng.nextDouble() * 4,
        rock,
      );
    }
  }

  void _drawSpikes(Canvas canvas, Rect s) {
    final int teeth = math.max(2, (s.width / 18).floor());
    final double tw = s.width / teeth;
    final Path path = Path();
    for (int i = 0; i < teeth; i++) {
      final double x = s.left + i * tw;
      path
        ..moveTo(x, s.bottom)
        ..lineTo(x + tw / 2, s.top)
        ..lineTo(x + tw, s.bottom)
        ..close();
    }
    canvas.drawPath(path, Paint()..color = Palette.spike);
    canvas.drawRect(
      Rect.fromLTWH(s.left, s.bottom - 5, s.width, 5),
      Paint()..color = Palette.spikeShade,
    );
  }

  void _drawSpring(Canvas canvas, Offset base) {
    final double bounce = 1 + 0.12 * math.sin(world.time * 6);
    final Rect pad =
        Rect.fromLTWH(base.dx - 24, base.dy - 14 * bounce, 48, 14 * bounce);
    canvas.drawRRect(
      RRect.fromRectAndRadius(pad, const Radius.circular(7)),
      Paint()..color = Palette.spring,
    );
    canvas.drawRect(
      Rect.fromLTWH(base.dx - 24, base.dy - 4, 48, 4),
      Paint()..color = Palette.ink.withOpacity(0.25),
    );
  }

  void _drawCoin(Canvas canvas, Offset c, int index) {
    final double bob = math.sin(world.time * 3 + index * 0.9) * 4;
    final double spin =
        (math.cos(world.time * 4 + index * 0.9)).abs().clamp(0.25, 1.0);
    final Offset center = Offset(c.dx, c.dy + bob);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(spin, 1);
    canvas.drawCircle(Offset.zero, 13, Paint()..color = Palette.coinEdge);
    canvas.drawCircle(Offset.zero, 10.5, Paint()..color = Palette.coin);
    _drawStar(canvas, Offset.zero, 6, Palette.coinEdge);
    canvas.restore();
  }

  void _drawStar(Canvas canvas, Offset center, double radius, Color color) {
    final Path path = Path();
    for (int i = 0; i < 10; i++) {
      final double r = i.isEven ? radius : radius * 0.45;
      final double a = -math.pi / 2 + i * math.pi / 5;
      final Offset p = center + Offset(math.cos(a) * r, math.sin(a) * r);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawSaw(Canvas canvas, Offset center) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(world.time * 7);
    final Path path = Path();
    const int teeth = 12;
    for (int i = 0; i < teeth * 2; i++) {
      final double r = i.isEven ? Saw.radius : Saw.radius * 0.78;
      final double a = i * math.pi / teeth;
      final Offset p = Offset(math.cos(a) * r, math.sin(a) * r);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = Palette.spike);
    canvas.drawCircle(Offset.zero, 8, Paint()..color = Palette.spikeShade);
    canvas.drawCircle(Offset.zero, 3.5, Paint()..color = Palette.ink);
    canvas.restore();
  }

  void _drawEnemy(Canvas canvas, Enemy e) {
    final Rect r = e.rect;
    final double wobble = math.sin(world.time * 8 + e.x * 0.05) * 2;
    final Offset center = Offset(e.x, r.center.dy + wobble * 0.3);
    // جسم مستدير غاضب
    canvas.drawOval(
      Rect.fromCenter(center: center, width: Enemy.w, height: Enemy.h),
      Paint()..color = Palette.enemy,
    );
    canvas.drawOval(
      Rect.fromCenter(
          center: center + const Offset(0, 7),
          width: Enemy.w * 0.72,
          height: Enemy.h * 0.5),
      Paint()..color = Palette.enemyShade,
    );
    // قرنان صغيران
    final Path horns = Path()
      ..moveTo(center.dx - 13, center.dy - 13)
      ..lineTo(center.dx - 17, center.dy - 24)
      ..lineTo(center.dx - 5, center.dy - 16)
      ..close()
      ..moveTo(center.dx + 13, center.dy - 13)
      ..lineTo(center.dx + 17, center.dy - 24)
      ..lineTo(center.dx + 5, center.dy - 16)
      ..close();
    canvas.drawPath(horns, Paint()..color = Palette.enemyShade);
    // عين واحدة تنظر لاتجاه المشي + حاجب غاضب
    final Offset eye = center + Offset(e.dir * 6, -4);
    canvas.drawCircle(eye, 7, Paint()..color = Palette.paper);
    canvas.drawCircle(
        eye + Offset(e.dir * 2.5, 0), 3.4, Paint()..color = Palette.ink);
    canvas.drawLine(
      eye + Offset(-8, -9),
      eye + Offset(8, -5),
      Paint()
        ..color = Palette.ink
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    // قدمان
    final double step = math.sin(world.time * 10 + e.x * 0.08) * 6;
    canvas.drawCircle(Offset(e.x - 9 + step, r.bottom - 2), 5,
        Paint()..color = Palette.enemyShade);
    canvas.drawCircle(Offset(e.x + 9 - step, r.bottom - 2), 5,
        Paint()..color = Palette.enemyShade);
  }

  void _drawGoal(Canvas canvas) {
    final Rect g = level.goal;
    final double pulse = 0.5 + 0.5 * math.sin(world.time * 3.2);
    // توهّج
    canvas.drawCircle(
      g.center,
      58 + pulse * 10,
      Paint()..color = Palette.gate.withOpacity(0.16 + pulse * 0.1),
    );
    // قوس البوابة
    final Path arch = Path()
      ..moveTo(g.left, g.bottom)
      ..lineTo(g.left, g.top + 26)
      ..quadraticBezierTo(g.center.dx, g.top - 22, g.right, g.top + 26)
      ..lineTo(g.right, g.bottom)
      ..lineTo(g.right - 11, g.bottom)
      ..lineTo(g.right - 11, g.top + 28)
      ..quadraticBezierTo(g.center.dx, g.top - 8, g.left + 11, g.top + 28)
      ..lineTo(g.left + 11, g.bottom)
      ..close();
    canvas.drawPath(arch, Paint()..color = Palette.gate);
    // نجمة البوابة الدوّارة ببطء
    canvas.save();
    canvas.translate(g.center.dx, g.top + 34);
    canvas.rotate(math.sin(world.time * 1.6) * 0.25);
    _drawStar(canvas, Offset.zero, 15 + pulse * 2.5, Palette.coin);
    canvas.restore();
  }


  /// معلم خلفية من عالم الهوية: أبراج وهوائيات للروبوت، فنار للقط،
  /// أشجار للثعلب/الأرنب/الضفدع، قلعة للفارس — فلا تتطابق العوالم.
  void _drawWorldMotif(Canvas canvas) {
    final Paint p = Paint()..color = Palette.hillFar.withOpacity(0.85);
    final double base = 452;
    switch (kDefaultContent.heroKind) {
      case 'robot':
        for (final double x in <double>[120, 620, 1020]) {
          canvas.drawRect(Rect.fromLTWH(x, base - 150, 54, 150), p);
          canvas.drawLine(Offset(x + 27, base - 150),
              Offset(x + 27, base - 196), p..strokeWidth = 5);
          canvas.drawCircle(Offset(x + 27, base - 202), 7,
              Paint()..color = Palette.scarf);
          for (var i = 0; i < 3; i++) {
            canvas.drawRect(
                Rect.fromLTWH(x + 12, base - 128 + i * 38, 30, 16),
                Paint()..color = Palette.gate.withOpacity(0.8));
          }
        }
      case 'cat':
        final Path tower = Path()
          ..moveTo(1010, base)
          ..lineTo(1032, base - 190)
          ..lineTo(1072, base - 190)
          ..lineTo(1094, base)
          ..close();
        canvas.drawPath(tower, p);
        canvas.drawRect(Rect.fromLTWH(1026, base - 222, 52, 34),
            Paint()..color = Palette.gate);
        canvas.drawCircle(Offset(1052, base - 205), 10,
            Paint()..color = Palette.coin);
      case 'knight':
        canvas.drawRect(Rect.fromLTWH(980, base - 140, 130, 140), p);
        for (final double x in <double>[980, 1024, 1068]) {
          canvas.drawRect(Rect.fromLTWH(x, base - 168, 30, 32), p);
        }
      case 'fox':
      case 'rabbit':
      case 'frog':
      case 'bird':
        for (final double x in <double>[140, 560, 980]) {
          canvas.drawRect(Rect.fromLTWH(x + 18, base - 70, 14, 70), p);
          canvas.drawCircle(Offset(x + 25, base - 104), 44, p);
          canvas.drawCircle(Offset(x - 6, base - 78), 30, p);
          canvas.drawCircle(Offset(x + 56, base - 78), 30, p);
        }
      default:
        break;
    }
  }

  void _drawHero(Canvas canvas, Offset pos, int dir) {
    final double sq = world.squash.clamp(-0.6, 0.8);
    final double w = GameWorld.heroW * (1 - sq * 0.28);
    final double h = GameWorld.heroH * (1 + sq * 0.3);
    final Offset feet = Offset(pos.dx, pos.dy + GameWorld.heroH / 2);
    final Offset center = Offset(pos.dx, feet.dy - h / 2);

    // وشاح يرفرف خلف الاتجاه
    final double flutter = math.sin(world.time * 14) * 5;
    final Path scarf = Path()
      ..moveTo(center.dx - dir * w * 0.32, center.dy - h * 0.18)
      ..quadraticBezierTo(
        center.dx - dir * (w * 0.32 + 20),
        center.dy - h * 0.3 + flutter,
        center.dx - dir * (w * 0.32 + 34),
        center.dy - h * 0.05 + flutter * 1.6,
      )
      ..quadraticBezierTo(
        center.dx - dir * (w * 0.32 + 18),
        center.dy + h * 0.08,
        center.dx - dir * w * 0.3,
        center.dy + h * 0.05,
      )
      ..close();
    canvas.drawPath(scarf, Paint()..color = Palette.scarf);

    // قدمان تركضان (على الأرض) أو مثنيّتان (في الهواء)
    final Paint shoe = Paint()..color = Palette.ink;
    if (world.grounded) {
      final double s = math.sin(world.runPhase) * 10;
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(pos.dx - 8 + s, feet.dy - 3),
              width: 15,
              height: 8),
          shoe);
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(pos.dx + 8 - s, feet.dy - 3),
              width: 15,
              height: 8),
          shoe);
    } else {
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(pos.dx - 8, feet.dy - 6), width: 15, height: 8),
          shoe);
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(pos.dx + 9, feet.dy - 10), width: 15, height: 8),
          shoe);
    }

    // جسم البطل يختلف شكله بنوعه فعلاً: روبوت معدني مستطيل، قط/ثعلب
    // بيضاوي، ضفدع عريض، أرنب طويل، فارس درع، طائر انسيابي، نجم مستدير.
    final Paint bodyPaint = Paint()..color = Palette.hero;
    switch (kDefaultContent.heroKind) {
      case 'robot':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: center, width: w * 0.92, height: h),
            const Radius.circular(10),
          ),
          bodyPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: center + Offset(0, h * 0.22),
                width: w * 0.56,
                height: h * 0.34),
            const Radius.circular(6),
          ),
          Paint()..color = Palette.scarf,
        );
      case 'frog':
        canvas.drawOval(
          Rect.fromCenter(center: center, width: w * 1.18, height: h * 0.82),
          bodyPaint,
        );
      case 'rabbit':
        canvas.drawOval(
          Rect.fromCenter(center: center, width: w * 0.82, height: h * 1.05),
          bodyPaint,
        );
      case 'knight':
        final Path shield = Path()
          ..moveTo(center.dx - w * 0.46, center.dy - h * 0.42)
          ..lineTo(center.dx + w * 0.46, center.dy - h * 0.42)
          ..lineTo(center.dx + w * 0.46, center.dy + h * 0.1)
          ..quadraticBezierTo(center.dx + w * 0.4, center.dy + h * 0.42,
              center.dx, center.dy + h * 0.52)
          ..quadraticBezierTo(center.dx - w * 0.4, center.dy + h * 0.42,
              center.dx - w * 0.46, center.dy + h * 0.1)
          ..close();
        canvas.drawPath(shield, bodyPaint);
      case 'bird':
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(dir * -0.18);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: w * 1.12, height: h * 0.84),
          bodyPaint,
        );
        canvas.restore();
      default:
        canvas.drawOval(
          Rect.fromCenter(center: center, width: w, height: h),
          bodyPaint,
        );
        canvas.drawOval(
          Rect.fromCenter(
              center: center + Offset(0, h * 0.18),
              width: w * 0.62,
              height: h * 0.52),
          Paint()..color = Palette.gate,
        );
    }
    // ملامح نوع البطل: الشكل يتبع هوية اللعبة لا اسمها فقط.
    final Paint kindPaint = Paint()..color = Palette.heroShade;
    switch (kDefaultContent.heroKind) {
      case 'cat':
      case 'fox':
        for (final double dx in <double>[-w * 0.3, w * 0.3]) {
          final Path ear = Path()
            ..moveTo(center.dx + dx - 7, center.dy - h * 0.38)
            ..lineTo(center.dx + dx, center.dy - h * 0.72)
            ..lineTo(center.dx + dx + 7, center.dy - h * 0.38)
            ..close();
          canvas.drawPath(ear, kindPaint);
        }
        final Path tail = Path()
          ..moveTo(center.dx - dir * w * 0.45, center.dy + h * 0.25)
          ..quadraticBezierTo(center.dx - dir * (w * 0.45 + 26),
              center.dy - h * 0.1, center.dx - dir * (w * 0.45 + 20),
              center.dy - h * 0.42)
          ..quadraticBezierTo(center.dx - dir * (w * 0.45 + 8),
              center.dy - h * 0.05, center.dx - dir * w * 0.4,
              center.dy + h * 0.35)
          ..close();
        canvas.drawPath(tail, kindPaint);
      case 'robot':
        canvas.drawLine(
          Offset(center.dx, center.dy - h / 2),
          Offset(center.dx, center.dy - h / 2 - 16),
          Paint()
            ..color = Palette.ink
            ..strokeWidth = 3,
        );
        canvas.drawCircle(Offset(center.dx, center.dy - h / 2 - 20), 5,
            Paint()..color = Palette.scarf);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: center + Offset(dir * 3, -h * 0.14),
                width: w * 0.72,
                height: h * 0.3),
            const Radius.circular(8),
          ),
          Paint()..color = Palette.ink.withOpacity(0.85),
        );
      case 'bird':
        final Path beak = Path()
          ..moveTo(center.dx + dir * w * 0.42, center.dy - h * 0.12)
          ..lineTo(center.dx + dir * (w * 0.42 + 16), center.dy - h * 0.02)
          ..lineTo(center.dx + dir * w * 0.42, center.dy + h * 0.08)
          ..close();
        canvas.drawPath(beak, Paint()..color = Palette.scarf);
        canvas.drawOval(
          Rect.fromCenter(
              center: center + Offset(-dir * w * 0.28, h * 0.08),
              width: w * 0.5,
              height: h * 0.34),
          kindPaint,
        );
      case 'knight':
        canvas.drawArc(
          Rect.fromCenter(center: center, width: w * 1.04, height: h * 1.04),
          math.pi * 0.95,
          math.pi * 1.1,
          false,
          Paint()
            ..color = Palette.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7,
        );
        final Path plume = Path()
          ..moveTo(center.dx - dir * 2, center.dy - h / 2 - 4)
          ..quadraticBezierTo(center.dx - dir * 20, center.dy - h / 2 - 20,
              center.dx - dir * 30, center.dy - h / 2 - 2)
          ..quadraticBezierTo(center.dx - dir * 14, center.dy - h / 2 - 8,
              center.dx + dir * 4, center.dy - h / 2 - 2)
          ..close();
        canvas.drawPath(plume, Paint()..color = Palette.scarf);
      case 'rabbit':
        for (final double dx in <double>[-8, 8]) {
          canvas.drawOval(
            Rect.fromCenter(
                center: Offset(center.dx + dx, center.dy - h * 0.78),
                width: 11,
                height: h * 0.62),
            kindPaint,
          );
        }
      case 'frog':
        for (final double dx in <double>[-11, 11]) {
          canvas.drawCircle(
              Offset(center.dx + dx, center.dy - h * 0.46), 8, kindPaint);
        }
      default:
        break;
    }

    // خصلة شعر
    final Path tuft = Path()
      ..moveTo(center.dx - 4, center.dy - h / 2 + 2)
      ..quadraticBezierTo(center.dx + dir * 3, center.dy - h / 2 - 13,
          center.dx + dir * 11, center.dy - h / 2 - 6)
      ..quadraticBezierTo(center.dx + 3, center.dy - h / 2 - 3, center.dx + 5,
          center.dy - h / 2 + 3)
      ..close();
    canvas.drawPath(tuft, Paint()..color = Palette.heroShade);

    // عينان تنظران لاتجاه الجري + فم صغير + خدّ
    final Offset eyeBase = center + Offset(dir * 5, -h * 0.14);
    for (final double dx in <double>[-7, 7]) {
      canvas.drawCircle(
          eyeBase + Offset(dx, 0), 5.4, Paint()..color = Palette.paper);
      canvas.drawCircle(eyeBase + Offset(dx + dir * 2, 0.6), 2.8,
          Paint()..color = Palette.ink);
    }
    canvas.drawArc(
      Rect.fromCenter(
          center: center + Offset(dir * 4, h * 0.08), width: 13, height: 10),
      0.15 * math.pi,
      0.7 * math.pi,
      false,
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      center + Offset(-dir * w * 0.3, h * 0.06),
      4.6,
      Paint()..color = Palette.scarf.withOpacity(0.45),
    );
  }

  @override
  bool shouldRepaint(_GamePainter oldDelegate) => true;
}

/// صورة البطل في الشاشة الرئيسية — نفس الرسم، بحجم أكبر.
class _HeroPortraitPainter extends CustomPainter {
  const _HeroPortraitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final GameWorld dummy = GameWorld(kLevels.first)
      ..time = 1.2
      ..grounded = true
      ..runPhase = 2.4;
    final _GamePainter painter = _GamePainter(
      world: dummy,
      cameraX: 0,
      cameraY: 0,
      scale: 1,
      viewWidth: size.width,
      offsetY: 0,
    );
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(2.1);
    painter._drawHero(canvas, Offset.zero, 1);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HeroPortraitPainter oldDelegate) => false;
}
''';

/// مدخل الحفظ المشروط الثلاثي الملفات.
// l10n:content — مصدر قالب مولَّد، ليس نص واجهة
const String flagshipStoreEntry = r'''
export 'app_store_stub.dart' if (dart.library.io) 'app_store_io.dart';
''';

/// حفظ JSON الأصلي (الملف الوحيد الذي يلمس dart:io).
// l10n:content — مصدر قالب مولَّد، ليس نص واجهة
const String flagshipStoreIo = r'''
import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// الحفظ الدائم بلا حزم خارجية — الملف الوحيد المسموح له بلمس dart:io.
/// النمط المعتمد في quality-lab/runs/persistence-round-2/DESIGN.md:
/// مجلد خاص بالتطبيق مشتق من تخطيط صندوق الرمل، كتابة ذرّية عبر ملف وسيط،
/// ونسخة الويب (stub) ذاكرة فقط حتى يبقى بناء الويب/اللقطات سليماً.
class AppStore {
  static Future<void> _queue = Future<void>.value();

  static Future<Directory> _dir() async {
    final Directory temp = Directory.systemTemp;
    Directory base;
    if (Platform.isAndroid) {
      base = Directory('${temp.parent.path}/files/studio_store');
    } else if (Platform.isIOS || Platform.isMacOS) {
      base = Directory(
          '${temp.parent.path}/Library/Application Support/studio_store');
    } else if (Platform.isWindows &&
        (Platform.environment['APPDATA'] ?? '').isNotEmpty) {
      base = Directory('${Platform.environment['APPDATA']}/studio_store');
    } else if ((Platform.environment['HOME'] ?? '').isNotEmpty) {
      base = Directory('${Platform.environment['HOME']}/.local/share/studio_store');
    } else {
      base = Directory('${temp.path}/studio_store');
    }
    try {
      await base.create(recursive: true);
      return base;
    } catch (_) {
      // ملاذ أخير متدهور (قد يمسحه النظام) — أفضل من الانهيار.
      final Directory fallback = Directory('${temp.path}/studio_store');
      await fallback.create(recursive: true);
      return fallback;
    }
  }

  static Future<Map<String, dynamic>> load() async {
    try {
      final Directory dir = await _dir();
      final File file = File('${dir.path}/app_data.json');
      if (!await file.exists()) return <String, dynamic>{};
      final String text = await file.readAsString();
      final Object? decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic> && decoded['data'] is Map) {
        return Map<String, dynamic>.from(decoded['data'] as Map);
      }
      return <String, dynamic>{};
    } catch (_) {
      // JSON تالف: نبعده جانباً بدل تدميره بصمت عند أول حفظ.
      try {
        final Directory dir = await _dir();
        final File file = File('${dir.path}/app_data.json');
        if (await file.exists()) {
          await file.rename(
              '${dir.path}/app_data.corrupt-${DateTime.now().millisecondsSinceEpoch}.json');
        }
      } catch (_) {
        // تجاهل: إرجاع خريطة فارغة يكفي لتشغيل اللعبة.
      }
      return <String, dynamic>{};
    }
  }

  static Future<void> save(Map<String, dynamic> data) {
    _queue = _queue.then((_) async {
      try {
        final Directory dir = await _dir();
        final File tmp = File('${dir.path}/app_data.json.tmp');
        final File file = File('${dir.path}/app_data.json');
        await tmp.writeAsString(
          jsonEncode(<String, dynamic>{'version': 1, 'data': data}),
          flush: true,
        );
        try {
          await tmp.rename(file.path);
        } catch (_) {
          if (await file.exists()) await file.delete();
          await tmp.rename(file.path);
        }
      } catch (_) {
        // الحفظ الفاشل لا يجب أن يكسر اللعب أبداً.
      }
    });
    return _queue;
  }
}
''';

/// بديل الحفظ للويب واللقطات.
// l10n:content — مصدر قالب مولَّد، ليس نص واجهة
const String flagshipStoreStub = r'''
/// نسخة الويب/اللقطات: ذاكرة فقط (لا تعيش بعد إعادة التحميل — حدّ معلن).
class AppStore {
  static Map<String, dynamic> _memory = <String, dynamic>{};

  static Future<Map<String, dynamic>> load() async =>
      Map<String, dynamic>.from(_memory);

  static Future<void> save(Map<String, dynamic> data) async {
    _memory = Map<String, dynamic>.from(data);
  }
}
''';

/// فحص القالب الآلي الذي ينزل مع اللعبة المولّدة.
// l10n:content — مصدر قالب مولَّد، ليس نص واجهة
const String flagshipGeneratedTest = r'''
// فحص قالب «قفزة النجم» الآلي الذي ينزل مع كل لعبة منصات مولّدة:
// عقد المحتوى، الأبعاد على أحجام شاشات، فيزياء ثابتة الخطوة،
// إثبات إنهاء كل مرحلة ببوت، وحفظ التقدم. يعمل في CI قبل بناء APK،
// وفشله يحجب البناء فلا تصل لعبة مستحيلة إلى الهاتف.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/main.dart';
import '../lib/storage/app_store.dart';

void main() {
  test('محتوى اللعبة يمر بمدقق العقد بلا أي ملاحظة', () {
    expect(ContentValidator.validate(kDefaultContent), isEmpty);
  });

  test('العالم كامل داخل الشاشة عمودياً وأفقياً', () {
    for (final Size size in const <Size>[
      Size(360, 800),
      Size(800, 360),
      Size(1280, 800),
      Size(320, 568),
    ]) {
      final GameViewport v = GameViewport.compute(size);
      expect(v.fits(size), isTrue, reason: 'size=$size');
      expect(v.viewWidth,
          greaterThanOrEqualTo(GameViewport.minViewWidth - 1));
      expect(v.offsetY, greaterThanOrEqualTo(0));
    }
  });

  test('فيزياء ثابتة: نفس الحالة على سرعات أجهزة مختلفة', () {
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
      expect((runAt(fps) - reference).distance, lessThan(6),
          reason: 'fps=$fps');
    }
  });

  test('حفظ التقدم يذهب ويعود كما هو', () async {
    final Progress p = Progress()
      ..unlocked = 2
      ..stars[0] = 3
      ..bestCoins[0] = 7;
    await AppStore.save(p.toJson());
    final Progress q = Progress.fromJson(await AppStore.load());
    expect(q.unlocked, 2);
    expect(q.totalStars, 3);
    expect(q.totalCoins, 7);
  });

  group('بوت الإنهاء', () {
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
        if (d > 0 && d < hd + 10 && (e.rect.bottom - feet).abs() < 60) {
          return true;
        }
      }
      for (final Saw saw in w.level.saws) {
        final Offset c = saw.centerAt(w.time);
        final double d = (c.dx - w.pos.dx) * w.dir;
        if (d > 0 && d < hd + 15 && (c.dy - w.pos.dy).abs() < 70) {
          return true;
        }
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

    bool botFinishes(LevelDef level, int hold, double look, double hazard) {
      final GameWorld w = GameWorld(level);
      int holdUntil = -1;
      for (int i = 0; i < 120 * 45 && !w.won; i++) {
        if (w.grounded &&
            (!groundAhead(w, look) ||
                hazardAhead(w, hazard) ||
                wallAhead(w) ||
                stepUpAhead(w))) {
          w.pressJump();
          holdUntil = i + hold;
        }
        if (i == holdUntil) w.releaseJump();
        w.step(dt);
      }
      return w.won;
    }

    for (int li = 0; li < kLevels.length; li++) {
      test('البوت ينهي المرحلة ${li + 1} «${kLevels[li].name}»', () {
        // وجود توقيت قفز واحد ينهي المرحلة هو الإثبات؛ نجرب شبكة توقيتات.
        bool finished = false;
        for (final int hold in const <int>[40, 54, 70, 90]) {
          for (final double look in const <double>[70, 90, 110]) {
            for (final double hazard in const <double>[95, 120]) {
              if (botFinishes(kLevels[li], hold, look, hazard)) {
                finished = true;
                break;
              }
            }
            if (finished) break;
          }
          if (finished) break;
        }
        expect(finished, isTrue,
            reason:
                'لم ينهِ البوت المرحلة بأي توقيت قفز — المرحلة أصعب من أن تُبنى كما هي');
      });
    }
  });

  // أسماء المراحل حتى ٤٠ محرفاً بالعقد: الشريط العلوي يجب ألا يفيض
  // بأي حجم، صغيراً كان أم أفقياً (فيض ١٣ بكسل أبلغ عنه إبراهيم).
  for (final Size size in const <Size>[
    Size(320, 640),
    Size(360, 800),
    Size(800, 360),
  ]) {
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
      expect(tester.getTopLeft(chip).dy, lessThan(80));
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
''';

