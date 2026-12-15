// سلسلة الاحتياط: المزوّد المضبوط أولًا، وبعد 429 فقط ينتقل للاحتياطي.
// لا مفتاح حقيقي هنا — النقل وهمي، والفحص على العنوان والنتيجة.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class _Fake implements Transport {
  _Fake(this.statusFor);
  final Map<String, int> statusFor;
  final List<String> urls = [];

  int _status(String url) {
    for (final e in statusFor.entries) {
      if (url.contains(e.key)) return e.value;
    }
    return 200;
  }

  String _body(String url) => jsonEncode({
        'choices': [
          {
            'message': {'content': 'رد من ${Uri.parse(url).host}'}
          }
        ]
      });

  @override
  Future<HttpResult> get(String u, Map<String, String> h) async =>
      HttpResult(_status(u), '{}');
  @override
  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      HttpResult(_status(u), '{}');
  @override
  Future<HttpResult> post(String u, Map<String, String> h, String b) async {
    urls.add(u);
    final s = _status(u);
    if (s != 200) {
      return HttpResult(s, '{"error":{"message":"rate limited"}}');
    }
    return HttpResult(200, _body(u));
  }

  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
}

ProviderConfig _primary() => const ProviderConfig(
    kind: ProviderKind.custom,
    apiKey: 'sk-test',
    model: 'groq-model',
    baseUrl: 'https://api.groq.com/openai/v1');

Project _project({bool on = true}) =>
    Project.create('Calc', 'A calculator', lang: 'en').withFallbackOn(on);

void main() {
  test('المزوّد المضبوط ينجح: لا يُلمس أي احتياطي', () async {
    final t = _Fake({'api.groq.com': 200});
    final res = await completeWithFallback(
        t, _primary(), _project(), 'sys', 'user',
        wait: (_) async {});
    expect(res.text, contains('api.groq.com'));
    expect(t.urls.length, 1);
    expect(t.urls.first, contains('api.groq.com'));
  });

  test('429 من المضبوط: ينتقل إلى OVH بلا مفتاح وينجح', () async {
    final t = _Fake({'api.groq.com': 429});
    final res = await completeWithFallback(
        t, _primary(), _project(), 'sys', 'user',
        wait: (_) async {});
    expect(res.text, contains('ovh.net'));
    expect(t.urls.any((u) => u.contains('oai.endpoints.kepler.ai.cloud.ovh.net')),
        isTrue);
  });

  test('الاحتياط مطفأ لهذا المشروع: 429 يرجع كما هو', () async {
    final t = _Fake({'api.groq.com': 429});
    expect(
      () => completeWithFallback(
          t, _primary(), _project(on: false), 'sys', 'user',
          wait: (_) async {}),
      throwsA(predicate((e) =>
          e.toString().contains('بالدقيقة') || e.toString().contains('429'))),
    );
  });

  test('كل المزوّدين فشلوا: الرسالة تسمّي من جُرّب', () async {
    final t = _Fake({
      'api.groq.com': 429,
      'ovh.net': 429,
      'api.cloudflare.com': 429,
      'api.z.ai': 429,
    });
    expect(
      () => completeWithFallback(t, _primary(), _project(), 'sys', 'user',
          wait: (_) async {}),
      throwsA(predicate((e) {
        final m = e.toString();
        return m.contains('OVH') && m.contains('رفضوا الطلب');
      })),
    );
  });

  test('المزوّدون اللي بلا مفتاح لا تُجرَّب قبل وجود مفتاحها', () {
    final chain = FallbackProvider.builtIn;
    final usable = chain.where((f) => f.usable).map((f) => f.name).toList();
    expect(usable, contains('OVH AI Endpoints'));
    expect(usable.contains('Cloudflare Workers AI'), isFalse);
    expect(usable.contains('Z.AI GLM'), isFalse);
    expect(
        FallbackProvider.cloudflare.withKey('cf-key').usable, isTrue);
  });

  test('السلسلة تُحفظ مع المشروع وتعود', () {
    final p = Project.create('Calc', 'A calculator')
        .withFallbackOn(false);
    final back = Project.fromJson(
        jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
    expect(back.fallbackOn, isFalse);
    expect(back.usableFallbacks, isEmpty);
  });

  test('مفاتيح الاحتياط في الإعدادات تصل إلى السلسلة بلا خطوة أخرى', () {
    final s = StudioSettings.defaults().copyWith(
      cfToken: 'cf-token',
      cfAccount: 'https://api.cloudflare.com/client/v4/accounts/e46b46f17567cfcdf40a8cf90d07e523/ai/v1',
      zaiKey: 'zai-key',
    );
    final chain = s.fallbackChain;
    final cf = chain.firstWhere((f) => f.name.contains('Cloudflare'));
    expect(cf.usable, isTrue);
    expect(cf.baseUrl, contains('e46b46f17567cfcdf40a8cf90d07e523'));
    expect(chain.firstWhere((f) => f.name.contains('Z.AI')).usable, isTrue);
    expect(s.cloudflareAccount, 'e46b46f17567cfcdf40a8cf90d07e523');
  });

  test('بلا مفاتيح: Cloudflare وZ.AI ناقصان وOVH وحده جاهز', () {
    final chain = StudioSettings.defaults().fallbackChain;
    final usable = chain.where((f) => f.usable).map((f) => f.name).toList();
    expect(usable, ['OVH AI Endpoints']);
  });
}
