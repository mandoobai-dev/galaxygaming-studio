import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class Rev2 implements Transport {
  final List<String> bodies = [];
  String reviewReply = '''
[design]
- اكتب حلقة اللعب بثلاث خطوات.
[code]
- اختصر main.dart لـ٨٠ سطر.
[art]
- اربط كل أصل بترخيصه.
''';
  int reviewCalls = 0;
  @override
  Future<HttpResult> post(
      String url, Map<String, String> headers, String body) async {
    bodies.add(body);
    final isReview = body.contains('اكتب ملاحظاتك بصيغة ثابتة');
    if (isReview) {
      reviewCalls++;
      return HttpResult(200, _wrapFor(url, reviewReply));
    }
    return HttpResult(200, _wrapFor(url, 'مخرج معدّل ${bodies.length}'));
  }

  String _wrapFor(String url, String t) {
    if (url.contains('anthropic')) {
      return '{"content":[{"type":"text","text":${_json(t)}}]}';
    }
    if (url.contains('generativelanguage')) {
      return '{"candidates":[{"content":{"parts":[{"text":${_json(t)}}]}}]}';
    }
    return '{"choices":[{"message":{"content":${_json(t)}}}]}';
  }

  String _wrap(String t) {
    if (t.isEmpty) return '{}';
    return '{"choices":[{"message":{"content":${_json(t)}}}]}';
  }

  String _json(String t) =>
      '"${t.replaceAll('\\', '\\\\').replaceAll('"', '\\"').replaceAll('\n', '\\n')}"';

  @override
  Future<HttpResult> get(String u, Map<String, String> h) async =>
      HttpResult(200, '{}');
  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
}

StudioSettings keys2() {
  final s = StudioSettings.defaults();
  return s.copyWith(providers: {
    for (final k in ProviderKind.values)
      k: ProviderConfig(
          kind: k,
          apiKey: 'sk-test-1234567890',
          model: 'm-1',
          baseUrl: k == ProviderKind.custom ? 'https://manus.example/v1' : ''),
  });
}

void main() {
  test('الملاحظات بتنقرأ لكل قسم على حدة', () {
    final notes = parseDeptNotes('''
مقدمة ما إلها داعي
[design]
- نقطة أولى
- نقطة ثانية
[code]
- نقطة كود
[unknown]
- تنسى
''');
    expect(notes.keys.toSet(), {'design', 'code'});
    expect(notes['design'], contains('نقطة ثانية'));
    expect(notes['code'], contains('نقطة كود'));
  });

  test('كل قسم بياخذ ملاحظاته هو بس', () {
    final art = departmentById('art')!;
    final p = Project.create('لعبة', 'فكرة');
    final prompt = revisionPrompt(art, p, 'شغلي القديم', 'ملاحظة خاصة بالفن');
    expect(prompt, contains('ملاحظة خاصة بالفن'));
    expect(prompt, contains('شغلي القديم'));
    expect(prompt, isNot(contains('نقطة كود')));
  });

  test('الجولة بتكلّف ٤ طلبات بالحد الأقصى هنا: مراجعة + ٣ أقسام عندها ملاحظات', () async {
    final rec = Rev2();
    var p = Project.create('لعبة', 'فكرة');
    p = await StudioEngine(rec).run(p, keys2());
    final callsAfterBuild = rec.bodies.length;
    p = await StudioEngine(rec).runReview(p, keys2());
    final reviewCalls = rec.bodies.length - callsAfterBuild;
    expect(reviewCalls, 4); // quality + design + code + art
    expect(rec.reviewCalls, 1);
  });

  test('الجولة بتنحفظ كنسخة وبتسجّل قبل وبعد لكل قسم', () async {
    final rec = Rev2();
    var p = Project.create('لعبة', 'فكرة');
    p = await StudioEngine(rec).run(p, keys2());
    final versionsBefore = p.versions.length;
    p = await StudioEngine(rec).runReview(p, keys2());
    expect(p.versions.length, versionsBefore + 1);
    expect(p.versions.last.trigger, 'review');
    expect(p.reviews.length, 1);
    final r = p.reviews.last;
    expect(r.notes.containsKey('audio'), isFalse);
    expect(r.before['code'], isNot(equals(r.after['code'])));
    expect(r.after['audio'], r.before['audio']); // قسم بلا ملاحظات ما بينلمس
  });

  test('قسم بلا ملاحظات ما بينحرق عليه طلب', () {
    final notes = parseDeptNotes('[design]\n- شي');
    expect(notes.containsKey('audio'), isFalse);
  });
}
