import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class _Fake implements Transport {
  int calls = 0;
  @override
  Future<HttpResult> post(
      String url, Map<String, String> headers, String body) async {
    calls++;
    if (url.contains('anthropic')) {
      return HttpResult(200, '{"content":[{"type":"text","text":"مخرج $calls"}]}');
    }
    if (url.contains('generativelanguage')) {
      return HttpResult(200,
          '{"candidates":[{"content":{"parts":[{"text":"مخرج $calls"}]}}]}');
    }
    return HttpResult(200, '{"choices":[{"message":{"content":"مخرج $calls"}}]}');
  }

  @override
  Future<HttpResult> get(String url, Map<String, String> headers) async =>
      HttpResult(200, '{}');
  Future<HttpResult> getOnce(String url, Map<String, String> headers) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(
          String url, Map<String, String> headers, String body) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> put(
          String url, Map<String, String> headers, String body) async =>
      HttpResult(200, '{}');
}

StudioSettings _keys() {
  final s = StudioSettings.defaults();
  return s.copyWith(providers: {
    for (final k in ProviderKind.values)
      k: ProviderConfig(
          kind: k,
          apiKey: 'sk-test-1234567890',
          model: s.providerFor('design').model),
  });
}

void main() {
  test('توجيه القسم بينحط بالمطالبة', () {
    final art = departmentById('art')!;
    final p = Project.create('لعبة', 'فكرة').withDirection('art', 'ألوان غامقة');
    final prompt = buildUserPrompt(art, p, const []);
    expect(prompt, contains('ألوان غامقة'));
  });

  test('توجيه قسم ما بينتسرّب لقسم ثاني', () {
    final code = departmentById('code')!;
    final p = Project.create('لعبة', 'فكرة').withDirection('art', 'ألوان غامقة');
    expect(buildUserPrompt(code, p, const []), isNot(contains('ألوان غامقة')));
  });

  test('تشغيل قسم لحاله ما بيلمس باقي الأقسام', () async {
    final engine = StudioEngine(_Fake());
    var p = Project.create('لعبة', 'فكرة');
    p = await engine.run(p, _keys());
    expect(p.doneCount, 5);

    final before = {
      for (final s in p.stages)
        if (s.deptId != 'audio') s.deptId: s.output,
    };
    p = await engine.run(p, _keys(), only: 'audio');
    expect(p.doneCount, 5);
    for (final e in before.entries) {
      expect(p.stages.firstWhere((s) => s.deptId == e.key).output, e.value);
    }
  });

  test('إعادة البناء بتحفظ نسخة قبل ما تغيّر', () async {
    final engine = StudioEngine(_Fake());
    var p = Project.create('لعبة', 'فكرة');
    p = await engine.run(p, _keys());
    expect(p.versions.length, 0); // أول تشغيل ما في شي ينحفظ
    p = await engine.run(p, _keys());
    expect(p.versions.length, 1);
    expect(p.versions.last.trigger, 'all');
    expect(p.versions.last.outputs.length, 5);
  });

  test('الرجوع لنسخة بيرجّع مخرجاتها القديمة', () async {
    final engine = StudioEngine(_Fake());
    var p = Project.create('لعبة', 'فكرة');
    p = await engine.run(p, _keys());
    p = await engine.run(p, _keys());
    final first = p.versions.first;
    final oldOutputs = Map<String, String>.from(first.outputs);
    p = await engine.run(p, _keys());
    p = p.restore(p.versions.first);
    for (final e in oldOutputs.entries) {
      expect(p.stages.firstWhere((s) => s.deptId == e.key).output, e.value);
    }
  });

  test('المقارنة بتفرّق بين جديد ونفس الشي وتغيّر', () {
    expect(changeBetween('', 'شي'), ChangeKind.fresh);
    expect(changeBetween('شي', 'شي'), ChangeKind.same);
    expect(changeBetween('شي', 'شي ثاني'), ChangeKind.changed);
    expect(changeBetween('شي', ''), ChangeKind.failed);
  });

  test('التوجيه بينحفظ مع المشروع وبيرجع بعد الترميز', () {
    final p = Project.create('لعبة', 'فكرة').withDirection('code', 'كود أبسط');
    final back = Project.decode(p.encode());
    expect(back.directionFor('code'), 'كود أبسط');
  });
}
