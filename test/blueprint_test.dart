// المخطط: شكل ثابت يُعتمد قبل أي كود.
import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/blueprint.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';

Blueprint _sample() => Blueprint(
      appName: 'مذكرة',
      template: 'أداة',
      direction: 'فاتح نظيف',
      primary: '#1E90FF',
      palette: const ['#0A1F44', '#00BFA5', '#FFB300'],
      radius: 18,
      spacing: 10,
      screens: const [
        BlueprintScreen(name: 'الرئيسية', purpose: 'يبدأ منها المستخدم'),
        BlueprintScreen(name: 'الإضافة', purpose: 'يكتب ملاحظة'),
      ],
    );

void main() {
  test('القوائم المغلقة ثابتة وغير فارغة', () {
    expect(blueprintTemplates, isNotEmpty);
    expect(blueprintDirections, isNotEmpty);
    expect(blueprintTemplates.toSet().length, blueprintTemplates.length);
    expect(blueprintDirections.toSet().length, blueprintDirections.length);
  });

  test('التحويل إلى JSON ورجوعه يحفظ كل حقل', () {
    final b = _sample();
    final back = Blueprint.fromJson(b.toJson());
    expect(back.appName, b.appName);
    expect(back.template, b.template);
    expect(back.direction, b.direction);
    expect(back.primary, b.primary);
    expect(back.palette, b.palette);
    expect(back.radius, b.radius);
    expect(back.spacing, b.spacing);
    expect(back.screens.length, 2);
    expect(back.screens.first.name, 'الرئيسية');
    expect(back.screens.last.purpose, 'يكتب ملاحظة');
  });

  test('ملف السمة يحمل اللون الأساسي والزوايا والتباعد', () {
    final t = _sample().themeFile();
    expect(t, contains('class AppTheme'));
    expect(t, contains('Color(0xFF1E90FF)'));
    expect(t, contains('radius = 18.0'));
    expect(t, contains('gap = 10.0'));
    expect(t, contains('ThemeData theme()'));
  });

  test('المخطط الافتراضي صالح حين يفشل الموديل', () {
    final b = Blueprint.fallbackFor('', 'لعبة', '');
    expect(b.appName, isNotEmpty);
    expect(blueprintTemplates, contains(b.template));
    expect(blueprintDirections, contains(b.direction));
    expect(b.screens, isNotEmpty);
    expect(b.screens.first.name, isNotEmpty);
  });

  test('المخطط الافتراضي يحفظ نوع المشروع إن كان من القائمة', () {
    final b = Blueprint.fallbackFor('مشروع', 'لعبة', 'فكرة');
    expect(b.template, 'لعبة');
    expect(b.screens.first.purpose, 'فكرة');
  });

  test('استخراج JSON من كلام حوله', () {
    final j = extractJsonObject('هذا مخططي:\n{"appName":"أ","radius":12}\nشكرًا');
    expect(j, isNotNull);
    expect(j!['appName'], 'أ');
    expect(j['radius'], 12);
  });

  test('استخراج JSON يعيد لا شيء حين لا يوجد JSON', () {
    expect(extractJsonObject('لا شيء هنا'), isNull);
    expect(extractJsonObject(''), isNull);
  });

  test('المشروع يحفظ المخطط وحالة الاعتماد', () {
    final p = Project(
      id: 'p1',
      title: 'مذكرة',
      idea: 'ملاحظات سريعة',
      createdAt: DateTime.utc(2026, 1, 1),
      stages: const [],
    );
    expect(p.blueprint, isNull);
    expect(p.blueprintApproved, isFalse);

    final withBp = p.withBlueprint(_sample());
    expect(withBp.blueprint, isNotNull);
    expect(withBp.blueprintApproved, isFalse);

    final approved = withBp.withBlueprintApproved(true);
    expect(approved.blueprintApproved, isTrue);
    expect(approved.blueprint!.appName, 'مذكرة');

    final back = Project.fromJson(approved.toJson());
    expect(back.blueprint, isNotNull);
    expect(back.blueprint!.screens.length, 2);
    expect(back.blueprintApproved, isTrue);
  });

  test('نص القسم يحمل المخطط والشاشات', () {
    final s = _sample().summary;
    expect(s, contains('مذكرة'));
    expect(s, contains('فاتح نظيف'));
    expect(s, contains('الرئيسية'));
    expect(s, contains('الإضافة'));
  });

  test('المخطط يبقى بعد كل تعديل على المشروع — لا يُمحى بتشغيل قسم', () {
    final base = Project(
      id: 'p2',
      title: 'مذكرة',
      idea: 'ملاحظات',
      createdAt: DateTime.utc(2026, 1, 1),
      stages: const [
        StageRun(deptId: 'design'),
        StageRun(deptId: 'code'),
      ],
    ).withBlueprint(_sample(), approved: true);

    void keeps(Project p, String what) {
      expect(p.blueprint, isNotNull, reason: 'المخطط ضاع بعد $what');
      expect(p.blueprintApproved, isTrue, reason: 'الاعتماد ضاع بعد $what');
    }

    keeps(base.withStage(const StageRun(deptId: 'code', status: StageStatus.done)), 'withStage');
    keeps(base.withStyleSheet('ورقة'), 'withStyleSheet');
    keeps(base.withDirection('code', 'توجيه'), 'withDirection');
    keeps(base.withLang('en'), 'withLang');
    keeps(base.withUiLang('en'), 'withUiLang');
    keeps(base.withFallbackOn(false), 'withFallbackOn');
    keeps(base.cleared(), 'cleared');
  });

  test('واجهة ملف السمة المعلنة تطابق ما يكتبه الملف فعلًا', () {
    final b = _sample();
    final iface = b.themeInterface();
    final file = b.themeFile();
    // كل عضو معلن موجود في الملف، ولا عضو في الملف غير معلن.
    for (final member in ['primary', 'color0', 'color1', 'color2', 'color3', 'radius', 'gap', 'direction', 'theme()']) {
      expect(iface, contains(member), reason: 'الواجهة تنقصها $member');
      expect(file, contains(member), reason: 'الملف ينقصه $member');
    }
    expect(iface, isNot(contains('light')));
    expect(iface, isNot(contains('dark')));
    expect(file, isNot(contains('light()')));
  });
}
