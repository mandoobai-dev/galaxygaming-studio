import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class _T implements Transport {
  final List<String> urls = [];
  String _reply(String u) {
    if (u.contains('anthropic')) return '{"content":[{"type":"text","text":"x"}]}';
    if (u.contains('generativelanguage')) {
      return '{"candidates":[{"content":{"parts":[{"text":"x"}]}}]}';
    }
    return '{"choices":[{"message":{"content":"x"}}]}';
  }
  @override
  Future<HttpResult> post(String u, Map<String, String> h, String b) async {
    urls.add(u);
    return HttpResult(200, _reply(u));
  }
  @override
  Future<HttpResult> get(String u, Map<String, String> h) async => HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async => HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async => HttpResult(200, '{}');
  @override
  Future<HttpResult> getOnce(String u, Map<String, String> h) async => HttpResult(200, '{}');
}

StudioSettings _ready() => StudioSettings.defaults().copyWith(providers: {
      for (final k in ProviderKind.values)
        k: ProviderConfig(
            kind: k,
            apiKey: 'd',
            model: 'm',
            baseUrl: k == ProviderKind.custom ? 'https://api.example.com/v1' : ''),
    });

void main() {
  test('نوع المشروع يُحفظ ويُقرأ', () {
    final p = Project.create('أداة حساب', 'تجمع الأرقام', type: ProjectType.tool);
    final back = Project.fromJson(p.toJson());
    expect(back.type, ProjectType.tool);
    expect(Project.fromJson({'id': 'x', 'title': 't', 'idea': 'i'}).type,
        ProjectType.game);
  });

  test('اللعبة تشغّل الأقسام الخمسة', () async {
    final t = _T();
    final out = await StudioEngine(t).run(
        Project.create('لعبة', 'فكرة'), _ready());
    expect(t.urls.length, departments.length);
    expect(out.stages.every((s) => s.status == StageStatus.done), isTrue);
  });

  test('التطبيق والأداة يشغّلان التصميم والبرمجة والجودة فقط', () async {
    for (final type in [ProjectType.app, ProjectType.tool]) {
      final t = _T();
      final out = await StudioEngine(t).run(
          Project.create('منتج', 'فكرة', type: type), _ready());
      expect(t.urls.length, 3, reason: 'طلبات $type');
      final done = out.stages.where((s) => s.status == StageStatus.done).map((s) => s.deptId);
      expect(done, containsAll(['design', 'code', 'quality']));
      expect(done, isNot(contains('art')));
    }
  });

  test('نوع المشروع يظهر في مطالبة القسم', () {
    final prompt = buildUserPrompt(
        departmentById('code')!,
        Project.create('أداة', 'فكرة', type: ProjectType.tool),
        const []);
    expect(prompt, contains('أداة جوال'));
  });

  test('الفن يبقى ممكنًا عند الطلب اليدوي لتطبيق', () async {
    final t = _T();
    await StudioEngine(t).run(
        Project.create('منتج', 'فكرة', type: ProjectType.app), _ready(),
        only: 'art');
    expect(t.urls.length, 1);
  });
}
