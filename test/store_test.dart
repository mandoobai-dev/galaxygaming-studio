import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/model.dart';

void main() {
  test('الإعدادات بترجع زي ما انحفظت', () {
    final s = StudioSettings.defaults().copyWith(
      providers: {
        ...StudioSettings.defaults().providers,
        ProviderKind.gemini: const ProviderConfig(
            kind: ProviderKind.gemini, apiKey: 'AIza', model: 'gemini-2.5-flash'),
      },
      assignment: {
        ...StudioSettings.defaults().assignment,
        'art': ProviderKind.custom,
      },
    );
    final back = StudioSettings.fromJson(s.toJson());
    expect(back.providers[ProviderKind.gemini]!.apiKey, 'AIza');
    expect(back.assignment['art'], ProviderKind.custom);
    expect(back.assignment['design'], ProviderKind.openai);
  });

  test('المشروع بيرجع زي ما انحفظ', () {
    final p = Project.create('لعبة', 'فكرة');
    final back = Project.decode(p.encode());
    expect(back.title, 'لعبة');
    expect(back.stages.length, 5);
    expect(back.stages.first.deptId, 'design');
  });

  test('مشروع بلا مفاتيح: المزوّد غير جاهز', () {
    final s = StudioSettings.defaults();
    expect(s.providerFor('design').ready, isFalse);
    expect(s.providerFor('quality').ready, isFalse);
  });
}
