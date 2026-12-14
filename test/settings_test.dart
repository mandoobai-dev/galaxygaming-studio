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

  test('مسح كل البيانات بيرجّع التطبيق فاضي', () async {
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
}
