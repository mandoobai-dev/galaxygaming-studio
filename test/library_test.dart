import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/library.dart';
import 'package:game_studio/model.dart';

void main() {
  test('كل أصل له ترخيص ورابط مقروء من المصدر', () {
    for (final e in assetLibrary) {
      expect(e.licence.trim(), isNotEmpty, reason: e.name);
      expect(e.url.startsWith('https://'), isTrue, reason: e.name);
      expect(e.provider.trim(), isNotEmpty, reason: e.name);
    }
  });

  test('ما في أصلين بنفس الاسم', () {
    final names = assetLibrary.map((e) => e.name).toList();
    expect(names.toSet().length, names.length);
  });

  test('كل فئة فيها أصل واحد على الأقل', () {
    for (final c in AssetCategory.values) {
      expect(libraryFor(c), isNotEmpty, reason: assetCategoryLabel(c));
    }
  });

  test('قسم الفن يشوف أصول الفن والخطوط بس', () {
    final art = departmentById('art')!;
    final p = Project.create('اختبار', 'فكرة');
    final prompt = buildUserPrompt(art, p, const []);
    expect(prompt, contains('KayKit'));
    expect(prompt, contains('Cairo'));
    expect(prompt, contains('مكتبة الأصول'));
    expect(prompt, isNot(contains('Freesound')));
  });

  test('قسم الصوت يشوف أصول الصوت بس', () {
    final audio = departmentById('audio')!;
    final p = Project.create('اختبار', 'فكرة');
    final prompt = buildUserPrompt(audio, p, const []);
    expect(prompt, contains('Freesound'));
    expect(prompt, contains('Kenney'));
    expect(prompt, isNot(contains('KayKit')));
  });

  test('قسم التصميم ما ينعرض عليه أي أصل', () {
    final design = departmentById('design')!;
    final p = Project.create('اختبار', 'فكرة');
    final prompt = buildUserPrompt(design, p, const []);
    expect(prompt, isNot(contains('مكتبة الأصول')));
  });
}
