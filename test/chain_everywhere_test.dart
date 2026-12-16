// كل نداء موديل يمرّ بالسلسلة: 429 عند المزوّد المضبوط لا يوقف إصلاح
// المكان الفارغ، ولا ملاحظات المراجعة، ولا تحليل فشل البناء.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class _Split implements Transport {
  _Split();
  final List<String> urls = [];
  int primaryCalls = 0;
  int fallbackCalls = 0;

  @override
  Future<HttpResult> post(String u, Map<String, String> h, String b) async {
    urls.add(u);
    if (u.contains('groq')) {
      primaryCalls++;
      return HttpResult(429,
          '{"error":{"message":"Rate limit reached for requests per day (RPD)"}}');
    }
    fallbackCalls++;
    return HttpResult(
        200,
        jsonEncode({
          'choices': [
            {
              'message': {'content': 'رد من ${Uri.parse(u).host}'}
            }
          ]
        }));
  }

  @override
  Future<HttpResult> get(String u, Map<String, String> h) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
}

StudioSettings _settings() => StudioSettings(
      providers: {
        for (final k in ProviderKind.values)
          k: k == ProviderKind.custom
              ? const ProviderConfig(
                  kind: ProviderKind.custom,
                  apiKey: 'gsk-test',
                  model: 'openai/gpt-oss-120b',
                  baseUrl: 'https://api.groq.com/openai/v1')
              : ProviderConfig(kind: k),
      },
      assignment: {
        'design': ProviderKind.custom,
        'code': ProviderKind.custom,
        'art': ProviderKind.custom,
        'audio': ProviderKind.custom,
        'quality': ProviderKind.custom,
      },
      cfToken: 'cf-key',
      cfAccount: 'acc123',
    );

Project _project() => Project(
      id: 'p1',
      title: 'لعبة',
      idea: 'فكرة',
      createdAt: DateTime.utc(2026, 12, 15),
      stages: [
        StageRun(deptId: 'design', status: StageStatus.done, output: 'ورقة أسلوب'),
        StageRun(deptId: 'code', status: StageStatus.done, output: 'void main() {}'),
        StageRun(deptId: 'art', status: StageStatus.done, output: 'أصول'),
        StageRun(deptId: 'audio', status: StageStatus.done, output: 'أصوات'),
        StageRun(deptId: 'quality', status: StageStatus.done, output: 'مراجعة'),
      ],
    );

void main() {
  test('إصلاح المكان الفارغ ينتقل للاحتياطي حين 429', () async {
    final t = _Split();
    final p = await StudioEngine(t).reviseWithNote(
        _project(), _settings(), 'code', 'lib/screens/map_screen.dart:58 مكان فارغ');
    final code = p.stages.firstWhere((s) => s.deptId == 'code');
    expect(t.primaryCalls, 1, reason: 'المزوّد المضبوط جُرّب أولًا');
    expect(t.fallbackCalls, greaterThan(0), reason: 'ثم الاحتياطي');
    expect(code.status, StageStatus.done);
    // Groq هو المضبوط نفسه فلا يُعاد، وأول الجاهز بعده Cloudflare.
    expect(code.output, contains('api.cloudflare.com'));
    expect(code.providerName, contains('Cloudflare'));
  });

  test('تحليل فشل البناء ينتقل للاحتياطي حين 429', () async {
    final t = _Split();
    final text = await StudioEngine(t).analyseFailure('error: 1 issue', _settings());
    expect(t.fallbackCalls, greaterThan(0));
    expect(text, contains('api.cloudflare.com'));
  });

  test('ملاحظات المراجعة تنتقل للاحتياطي حين 429', () async {
    final t = _Split();
    final p = await StudioEngine(t).runReview(_project(), _settings());
    expect(t.primaryCalls, greaterThan(0));
    expect(t.fallbackCalls, greaterThan(0),
        reason: 'الجودة ما توقفت عند 429 — قرأت الملاحظات من الاحتياطي');
    expect(p.stages, isNotEmpty);
  });

  test('بلا احتياطي جاهز: الخطأ نفسه يُرمى، لا رسالة ملفّقة', () async {
    final t = _Split();
    final cfg = _settings().providerFor('code');
    await expectLater(
        completeWithChain(t, cfg, 's', 'u', chain: const []),
        throwsA(isA<ProviderBusy>()));
    expect(t.fallbackCalls, 0);
    expect(t.primaryCalls, 1);
  });
}
