import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/manifest.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

void main() {
  test('البيان بيفصل البلوك عن نص القسم', () {
    const raw = '''وثيقة التصميم هنا.

<<<MANIFEST
{"idea": "برج أرقام", "loop": "اسحب وأفلت"}
MANIFEST>>>''';
    final p = parseManifestBlock(raw);
    expect(p.found, isTrue);
    expect(p.text, 'وثيقة التصميم هنا.');
    expect(p.values['idea'], 'برج أرقام');
  });

  test('بلوك مكسور ما بيكسر الجولة', () {
    const raw = 'مخرج\n<<<MANIFEST\n{هذا مش JSON}\nMANIFEST>>>';
    final p = parseManifestBlock(raw);
    expect(p.found, isTrue);
    expect(p.text, 'مخرج');
  });

  test('القسم بيكتب خاناته هو بس', () {
    const m = ProjectManifest({'idea': 'قديم'});
    final next = m.mergeWrites('art', {
      'style': 'غامق',
      'palette': 'أسود وذهبي',
      'idea': 'محاولة تغيير فكرة التصميم',
    });
    expect(next['style'], 'غامق');
    expect(next['palette'], 'أسود وذهبي');
    expect(next['idea'], 'قديم'); // الفن ما بيكتب خانة التصميم
  });

  test('كل قسم بيقرأ خانات اللي قبله بس', () {
    expect(ProjectManifest.readsFor('design'), ['idea', 'loop', 'controls']);
    expect(ProjectManifest.readsFor('art'),
        containsAll(['idea', 'loop', 'tech', 'style']));
    expect(ProjectManifest.readsFor('art'), isNot(contains('audio')));
    expect(ProjectManifest.readsFor('audio'), contains('audio'));
  });

  test('المطالبة بتحتوي الخانات المقرؤة وتطلب بلوك بالخانات المكتوبة', () {
    const m = ProjectManifest({'idea': 'لعبة برج', 'audio': 'هادئ'});
    final prompt = m.promptBlock('art');
    expect(prompt, contains('لعبة برج'));
    expect(prompt, isNot(contains('هادئ')));
    expect(prompt, contains('"style"'));
    expect(prompt, contains('"assets"'));
    expect(prompt, isNot(contains('"audio"')));
  });

  test('الجولة بتمشي والبيان بينبني من مخرجات الأقسام', () async {
    final t = _Fake();
    final settings = StudioSettings.defaults().copyWith(providers: {
      for (final k in ProviderKind.values)
        k: ProviderConfig(
            kind: k,
            apiKey: 'sk-test-1234567890',
            model: 'm',
            baseUrl: k == ProviderKind.custom ? 'https://x.example/v1' : ''),
    });
    var p = await StudioEngine(t).run(Project.create('لعبة', 'فكرة'), settings);
    expect(p.manifest['idea'], isNotEmpty);
    expect(p.manifest['style'], isNotEmpty);
    expect(p.manifest['screens'], isNotEmpty);
    // البلوك ما بينعرض للمستخدم داخل المخرج
    for (final st in p.stages) {
      expect(st.output.contains('<<<MANIFEST'), isFalse);
    }
  });

  test('البيان بينحفظ ويرجع مع المشروع', () {
    final p = Project.create('لعبة', 'فكرة')
        .withManifest(const ProjectManifest({'idea': 'برج', 'loop': 'سحب'}));
    final back = Project.decode(p.encode());
    expect(back.manifest['idea'], 'برج');
    expect(back.manifest['loop'], 'سحب');
  });
}

class _Fake implements Transport {
  @override
  Future<HttpResult> post(
      String url, Map<String, String> headers, String body) async {
    // كل مزوّد بيرجّع نص + بلوك بيان
    final dept = body.contains('مدير تصميم')
        ? 'design'
        : body.contains('مطوّر ألعاب')
            ? 'code'
            : body.contains('مدير فني')
                ? 'art'
                : body.contains('مصمم صوت')
                    ? 'audio'
                    : 'quality';
    final payload = switch (dept) {
      'design' => '{"idea":"برج أرقام","loop":"اسحب وأفلت","controls":"لمس"}',
      'code' => '{"tech":"Flutter بلا حزم"}',
      'art' => '{"style":"مسطّح","palette":"#000 #E3B341","assets":"Kenney UI Pack"}',
      'audio' => '{"audio":"هادئ"}',
      _ => '{"screens":"رئيسية · لعب","risks":"محتوى قليل"}',
    };
    final text = 'مخرج $dept\\n<<<MANIFEST\\n$payload\\nMANIFEST>>>';
    if (url.contains('anthropic')) {
      return HttpResult(200, '{"content":[{"type":"text","text":${_q(text)}}]}');
    }
    if (url.contains('generativelanguage')) {
      return HttpResult(
          200, '{"candidates":[{"content":{"parts":[{"text":${_q(text)}}]}}]}');
    }
    return HttpResult(200, '{"choices":[{"message":{"content":${_q(text)}}}]}');
  }

  String _q(String s) =>
      '"${s.replaceAll('\\', '\\\\').replaceAll('"', '\\"').replaceAll('\n', '\\n')}"';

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
