// سلسلة الاحتياط: المزوّد المضبوط أولًا، وبعد 429 أو انتهاء المهلة ينتقل للاحتياطي.
// لا مفتاح حقيقي هنا — النقل وهمي، والفحص على العنوان والنتيجة.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class _Fake implements Transport {
  _Fake(this.statusFor, {this.errorBody = ''});
  final Map<String, int> statusFor;
  final String errorBody;

  /// retry-after بالثواني كما يرسله المزوّد.
  int retryAfterSeconds = 0;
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
      return HttpResult(
          s,
          errorBody.isEmpty
              ? '{"error":{"message":"rate limited"}}'
              : errorBody,
          headers: retryAfterSeconds > 0
              ? {'retry-after': '$retryAfterSeconds'}
              : const {});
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
        return m.contains('OVH') && m.contains('لم ينجح أي مزوّد');
      })),
    );
  });

  test('المزوّدون اللي بلا مفتاح لا تُجرَّب قبل وجود مفتاحها', () {
    final chain = FallbackProvider.builtIn;
    final usable = chain.where((f) => f.usable).map((f) => f.name).toList();
    expect(usable, contains('OVH AI Endpoints'));
    expect(usable.contains('Cloudflare Workers AI'), isFalse);
    expect(usable.contains('Z.AI GLM'), isFalse);
    // مفتاح وحده لا يكفي: العنوان ما زال فيه ACCOUNT_ID، فلا يبدو جاهزًا.
    expect(
        FallbackProvider.cloudflare.withKey('cf-key').usable, isFalse);
    expect(
        FallbackProvider.cloudflare
            .withKey('cf-key')
            .withAccount('acc123')
            .usable,
        isTrue);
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

  test('موديل مسحوب 410: ينتقل للمزوّد التالي بدل إعادة المحاولة', () async {
    final t = _Fake({'api.groq.com': 410});
    final res = await completeWithFallback(
        t, _primary(), _project(), 'sys', 'user',
        wait: (_) async {});
    expect(res.text, contains('ovh.net'));
    expect(t.urls.where((u) => u.contains('api.groq.com')).length, 1,
        reason: '410 لا يُعاد');
  });

  test('403 مع 5035 (موديل محجوب على الحساب): ينتقل للتالي', () async {
    final t = _Fake({'api.groq.com': 403},
        errorBody: '{"errors":[{"code":5035,"message":"model blocked"}]}');
    final res = await completeWithFallback(
        t, _primary(), _project(), 'sys', 'user',
        wait: (_) async {});
    expect(res.text, contains('ovh.net'));
  });

  test('401 عند المضبوط: يُجرَّب الاحتياطي (الدفعة ٣)', () async {
    final t = _Fake({'api.groq.com': 401});
    final res = await completeWithFallback(
        t, _primary(), _project(), 'sys', 'user',
        wait: (_) async {});
    expect(res.text, contains('ovh.net'));
  });

  test('التوزيع الافتراضي: خمسة أقسام على ثلاثة موديلات مجانية', () {
    final seen = {for (final d in departmentOrder) d: defaultGroqModelFor(d)};
    expect(seen.values.toSet().length, 3, reason: 'ثلاثة موديلات لا واحد');
    for (final m in seen.values) {
      expect(groqFreeModels.contains(m), isTrue, reason: m);
    }
    // كل موديل يحمل حصته: لا موديل يحمل الأقسام الخمسة
    expect(seen.values.where((m) => m == 'openai/gpt-oss-120b').length, 2);
    expect(seen.values.where((m) => m == 'openai/gpt-oss-20b').length, 2);
    expect(seen.values.where((m) => m == 'qwen/qwen3.8-27b').length, 1);
  });

  test('موديلات Enterprise لا تُعرض ولا تُقترح', () {
    expect(isEnterpriseOnlyModel('llama-3.3-70b-versatile'), isTrue);
    expect(isEnterpriseOnlyModel('llama-3.1-8b-instant'), isTrue);
    for (final m in groqFreeModels) {
      expect(isEnterpriseOnlyModel(m), isFalse, reason: m);
    }
  });

  test('اختيار المستخدم للموديل يغلب الافتراضي', () {
    final s = StudioSettings.defaults().copyWith(
      deptModel: {'code': 'openai/gpt-oss-20b'},
    );
    expect(s.modelFor('code', 'x', 'https://api.groq.com/openai/v1'),
        'openai/gpt-oss-20b');
    expect(s.modelFor('art', 'x', 'https://api.groq.com/openai/v1'),
        defaultGroqModelFor('art'));
    // غير Groq: يبقى ما كتبه
    expect(s.modelFor('art', 'my-model', 'https://api.openai.com/v1'),
        'my-model');
  });

  test('retry-after يوم كامل: لا ينتظر، ينتقل للمزوّد التالي فورًا', () async {
    final t = _Fake({'api.groq.com': 429})..retryAfterSeconds = 1407752;
    final res = await completeWithFallback(
        t, _primary(), _project(), 'sys', 'user',
        wait: (_) async {});
    expect(res.text, contains('ovh.net'));
    expect(t.urls.where((u) => u.contains('api.groq.com')).length, 1,
        reason: 'لا إعادة محاولة ولا انتظار');
  });

  test('retry-after قصير (٣٠ ثانية) يُحترم ويُعاد الطلب', () async {
    final t = _Fake({'api.groq.com': 429})..retryAfterSeconds = 30;
    final waits = <Duration>[];
    await completeWithFallback(t, _primary(), _project(), 'sys', 'user',
        wait: (d) async => waits.add(d));
    expect(waits, isNotEmpty);
    expect(waits.first.inSeconds, lessThan(120));
  });
}
