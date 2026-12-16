import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/library.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('الإعدادات بتحفظ اللغة والكتم وبترجعهم', () {
    final s = StudioSettings.defaults().copyWith(language: 'en', muted: true);
    final back = StudioSettings.fromJson(s.toJson());
    expect(back.language, 'en');
    expect(back.muted, isTrue);
    expect(back.voiceEnabled, isTrue);
  });

  test('الافتراضي عربي وغير مكتوم', () {
    final s = StudioSettings.defaults();
    expect(s.language, 'ar');
    expect(s.muted, isFalse);
    expect(s.voiceEnabled, isTrue);
  });

  test('تصدير مشروع واستيراده بيرجّع نفس الشي', () {
    final p = Project.create('لعبة', 'فكرة')
        .withDirection('code', 'أبسط')
        .withStyleSheet('غامق');
    final back = Project.decode(p.encode());
    expect(back.title, 'لعبة');
    expect(back.directionFor('code'), 'أبسط');
    expect(back.styleSheet, 'غامق');
    expect(back.stages.length, p.stages.length);
  });

  test('مسح كل البيانات بيرجّع التطبيق فارغ', () async {
    SharedPreferences.setMockInitialValues({});
    final store = StudioStore();
    final app = AppState(store);
    await app.load();
    await app.upsertProject(Project.create('لعبة', 'فكرة'));
    await app.saveSettings(StudioSettings.defaults().copyWith(language: 'en'));
    expect(app.projects, isNotEmpty);

    await app.deleteAll();
    expect(app.projects, isEmpty);
    expect(app.settings.language, 'ar');

    final reloaded = AppState(StudioStore());
    await reloaded.load();
    expect(reloaded.projects, isEmpty);
    expect(reloaded.settings.language, 'ar');
  });

  test('قائمة التراخيص بتغطي كل المكتبة', () {
    expect(assetLibrary, isNotEmpty);
    for (final e in assetLibrary) {
      expect(e.licence.trim(), isNotEmpty);
    }
  });

  customModels();
}

void customModels() {
  test('موديل خاص بيصير مزوّد القسم بعد ما تحدده', () {
    final c = const CustomProvider(
      id: 'c1',
      name: 'Manus',
      baseUrl: 'https://api.example.com/v1',
      apiKey: 'k-123',
      model: 'manus-1',
    );
    var s = StudioSettings.defaults().withCustom(c);
    expect(s.providerFor('quality').kind, ProviderKind.custom);
    expect(s.providerFor('quality').ready, isFalse); // لسا ما انعيّن

    s = s.assignCustom('quality', 'c1');
    final cfg = s.providerFor('quality');
    expect(cfg.kind, ProviderKind.custom);
    expect(cfg.ready, isTrue);
    expect(cfg.displayName, 'Manus');
    expect(cfg.baseUrl, 'https://api.example.com/v1');
  });

  test('حذف موديل بيشيل تعيينه ويرجّع الافتراضي', () {
    var s = StudioSettings.defaults()
        .withCustom(const CustomProvider(
            id: 'c1',
            name: 'X',
            baseUrl: 'https://x/v1',
            apiKey: 'k',
            model: 'm'))
        .assignCustom('art', 'c1');
    expect(s.providerFor('art').kind, ProviderKind.custom);
    s = s.withoutCustom('c1');
    expect(s.providerFor('art').kind, ProviderKind.gemini);
    expect(s.customs, isEmpty);
  });

  test('الموديلات الخاصة بتنحفظ وترجع', () {
    final s = StudioSettings.defaults()
        .withCustom(const CustomProvider(
            id: 'c1',
            name: 'Manus',
            baseUrl: 'https://x/v1',
            apiKey: 'k',
            model: 'm'))
        .assignCustom('quality', 'c1');
    final back = StudioSettings.fromJson(s.toJson());
    expect(back.customs.length, 1);
    expect(back.customAssignment['quality'], 'c1');
    expect(back.providerFor('quality').displayName, 'Manus');
  });
}
