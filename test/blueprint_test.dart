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
}
