import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';

void main() {
  test('الخطة بتقول لكل قسم شنو راح يعمل', () {
    var p = Project.create('لعبة', 'فكرة').withDirection('art', 'ألوان غامقة');
    final plan = planFor(p);
    expect(plan.length, 5);
    final art = plan.firstWhere((s) => s.deptId == 'art');
    expect(art.action, 'new');
    expect(art.detail, contains('ألوان غامقة'));
    final audio = plan.firstWhere((s) => s.deptId == 'audio');
    expect(audio.action, 'new');
    expect(audio.detail, isNot(contains('ألوان غامقة')));
  });

  test('قسم عنده مخرج وتوجيه = تعديل، وبلا توجيه = بلا تغيير', () {
    var p = Project.create('لعبة', 'فكرة');
    p = p.withStage(StageRun(
        deptId: 'code', status: StageStatus.done, output: 'كود قديم'));
    var plan = planFor(p);
    expect(plan.firstWhere((s) => s.deptId == 'code').action, 'same');
    p = p.withDirection('code', 'اختصر');
    plan = planFor(p);
    expect(plan.firstWhere((s) => s.deptId == 'code').action, 'revise');
  });

  test('عدد الطلبات المتوقع = عدد الأقسام اللي مزوّدها جاهز', () {
    final s = StudioSettings.defaults();
    final p = Project.create('لعبة', 'فكرة');
    expect(plannedCalls(p, s), 0); // بلا مفاتيح
    final keyed = s.copyWith(providers: {
      for (final k in ProviderKind.values)
        k: ProviderConfig(
            kind: k,
            apiKey: 'sk-test-1234567890',
            model: 'm',
            baseUrl: k == ProviderKind.custom ? 'https://x.example/v1' : ''),
    });
    expect(plannedCalls(p, keyed), 5);
  });

  test('مطالبة التشخيص تحدد ما انكسر وما يُصلح، بلا إعادة السجل', () {
    final prompt = failurePrompt('Error: kotlin plugin missing');
    expect(prompt, contains('ما الذي انكسر'));
    expect(prompt, contains('ما التغيير المطلوب'));
    expect(prompt, contains('kotlin plugin missing'));
  });
}
