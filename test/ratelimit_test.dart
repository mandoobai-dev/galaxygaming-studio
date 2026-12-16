// الكم المتبقي: من المزوّد نفسه لا من سقف المستخدم، والرسالة تقول الحقيقة
// حين يمنع نقص الحصة إصلاح الشاشة.
import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/stubs.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Rl implements Transport {
  _Rl(this.status, this.headers, {this.body = ''});
  final int status;
  final Map<String, String> headers;
  final String body;
  int calls = 0;

  @override
  Future<HttpResult> post(String url, Map<String, String> h, String b) async {
    calls++;
    return HttpResult(status, body, headers: headers);
  }

  @override
  Future<HttpResult> get(String url, Map<String, String> h) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> getOnce(String url, Map<String, String> h) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String url, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String url, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
}

ProviderConfig _groq() => ProviderConfig(
      kind: ProviderKind.custom,
      apiKey: 'k',
      model: 'openai/gpt-oss-120b',
    );

void main() {
  test('يقرأ ما أعلنه المزوّد في الهيدرز', () {
    final rl = RateLimit.fromHeaders({
      'x-ratelimit-remaining-requests': '7',
      'x-ratelimit-remaining-tokens': '1200',
      'x-ratelimit-reset-requests': '2m59.56s',
    });
    expect(rl, isNotNull);
    expect(rl!.remainingRequests, 7);
    expect(rl.remainingTokens, 1200);
    expect(rl.resetRequests, '2m59.56s');
    expect(rl.known, isTrue);
  });

  test('بلا هيدرز = غير معروف، ولا رقم مخترع', () {
    expect(RateLimit.fromHeaders({}), isNull);
    expect(RateLimit.fromHeaders({'content-type': 'application/json'}), isNull);
    expect(
        RateLimit.fromHeaders({'x-ratelimit-remaining-requests': 'كثير'}), isNull);
  });

  test('الرد الناجح يمرّر ما أعلنه المزوّد إلى المستمع', () async {
    final got = <RateLimit>[];
    rateLimitSink = (k, rl) => got.add(rl);
    addTearDown(() => rateLimitSink = null);
    final t = _Rl(200, {'x-ratelimit-remaining-requests': '42'}, body: '{"choices":[{"message":{"content":"تم"}}]}');
    await complete(t, _groq(), 's', 'u');
    expect(got, hasLength(1));
    expect(got.first.remainingRequests, 42);
  });

  test('الرد 429 يحمل حصته أيضًا — الرفض لا يخفي الرقم', () async {
    final got = <RateLimit>[];
    rateLimitSink = (k, rl) => got.add(rl);
    addTearDown(() => rateLimitSink = null);
    final t = _Rl(429, {'x-ratelimit-remaining-requests': '0'},
        body: '{"error":{"message":"Rate limit reached ... tokens per day"}}');
    await expectLater(
        complete(t, _groq(), 's', 'u'), throwsA(isA<ProviderBusy>()));
    expect(got, hasLength(1));
    expect(got.first.remainingRequests, 0);
  });

  test('العدّاد يقرأ من المزوّد لا من سقف المستخدم', () async {
    SharedPreferences.setMockInitialValues({});
    final app = AppState(StudioStore());
    await app.load();
    expect(app.remainingToday(ProviderKind.custom), isNull,
        reason: 'بلا رقم من المزوّد = غير معروف، لا سقف المستخدم');
    app.noteRateLimit(
        ProviderKind.custom, const RateLimit(remainingRequests: 12, remainingTokens: 300));
    expect(app.remainingToday(ProviderKind.custom), 12);
    expect(app.usageFor(ProviderKind.custom).remainingTokens, 300);
  });

  test('UsageEntry يحفظ رقم المزوّد ويعيده', () {
    const e = UsageEntry(
        day: '2026-12-15', calls: 3, remainingRequests: 97, remainingTokens: 500);
    final back = UsageEntry.fromJson(e.toJson());
    expect(back.remainingRequests, 97);
    expect(back.remainingTokens, 500);
    expect(back.calls, 3);
  });

  test('رسالة النقص تقول إن الحصة هي المانع وتذكر طريق الخروج', () {
    const issues = [
      CompletenessIssue(CompletenessKind.placeholder, 'lib/screens/map_screen.dart', 58, 'Globe Placeholder'),
    ];
    final msg = repairBlockedMessage(
        ProviderBusy('المزوّد رفض الطلب (429)'), issues);
    expect(msg, contains('الشاشة ناقصة'));
    expect(msg, contains('لا توجد حصة'));
    expect(msg, contains('مفتاح مزوّد آخر'));
    expect(msg, contains('الغد'));
    expect(msg, isNot(contains('429')));
  });

  test('عطل آخر يبقى عطله، لكن مع تفصيل الناقص', () {
    const issues = [
      CompletenessIssue(CompletenessKind.placeholder, 'lib/main.dart', 10, 'TODO'),
    ];
    final msg = repairBlockedMessage(ApiException('انقطع الاتصال'), issues);
    expect(msg, contains('انقطع الاتصال'));
    expect(msg, contains('lib/main.dart:10'));
    expect(msg, isNot(contains('ما في حصة')));
  });
}
