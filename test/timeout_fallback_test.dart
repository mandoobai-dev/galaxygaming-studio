// انتهاء مهلة المزوّد المضبوط لا يوقف القسم: ينتقل للاحتياطي الجاهز،
// وإذا انتهت مهلة الجميع فالرسالة عربية مفهومة لا TimeoutException خام.
// قبل الإصلاح كان هذا الملف يفشل: TimeoutException after 0:02:00 تُرمى
// كما هي ولا يُجرَّب أي احتياطي، فيتوقف المشروع كله عند أول قسم.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class _Fake implements Transport {
  _Fake({this.timeoutHosts = const {}, this.hangHosts = const {}});
  final Set<String> timeoutHosts;

  /// مضيفون لا يردّون أبدًا — المهلة هي من يقطعهم.
  final Set<String> hangHosts;
  final List<String> urls = [];

  @override
  Future<HttpResult> post(String u, Map<String, String> h, String b) async {
    urls.add(u);
    if (hangHosts.any(u.contains)) {
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    if (timeoutHosts.any(u.contains)) {
      throw TimeoutException(
          'Future not completed', const Duration(seconds: 120));
    }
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
      const HttpResult(200, '{}');
  @override
  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      const HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async =>
      const HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async =>
      const HttpResult(200, '{}');
}

ProviderConfig _primary() => const ProviderConfig(
    kind: ProviderKind.custom,
    apiKey: 'primary-key',
    model: 'primary-model',
    baseUrl: 'https://primary.example.com/v1',
    label: 'المخصص');

const _groq = FallbackProvider(
    name: 'Groq',
    baseUrl: 'https://api.groq.com/openai/v1',
    model: 'openai/gpt-oss-120b',
    apiKey: 'groq-key');

const _cf = FallbackProvider(
    name: 'Cloudflare Workers AI',
    baseUrl: 'https://api.cloudflare.com/client/v4/accounts/x/ai/v1',
    model: '@cf/openai/gpt-oss-20b',
    apiKey: 'cf-key');

void main() {
  test('انتهت مهلة المضبوط: ينتقل إلى Groq أولًا وينجح القسم', () async {
    final t = _Fake(timeoutHosts: {'primary.example.com'});
    final progress = <String>[];
    final res = await completeWithChain(
      t,
      _primary(),
      'sys',
      'user',
      wait: (_) async {},
      chain: const [_groq, _cf],
      onProgress: progress.add,
    );
    expect(res.text, contains('api.groq.com'));
    expect(res.servedBy, 'Groq');
    // التقدم ظاهر: من انتظرنا، وأن المهلة انتهت فانتقلنا إلى Groq.
    expect(progress.first, contains('المحاولة 1'));
    expect(progress.join('\n'), contains('انتهت مهلة'));
    expect(progress.join('\n'), contains('Groq'));
    expect(t.urls.where((u) => u.contains('cloudflare')), isEmpty);
  });

  test('انتهت مهلة الاحتياطي الأول أيضًا: ينتقل إلى الذي بعده', () async {
    final t =
        _Fake(timeoutHosts: {'primary.example.com', 'api.groq.com'});
    final res = await completeWithChain(t, _primary(), 'sys', 'user',
        wait: (_) async {}, chain: const [_groq, _cf]);
    expect(res.servedBy, 'Cloudflare Workers AI');
    expect(res.text, contains('api.cloudflare.com'));
  });

  test('مزود صامت لا يرد: مهلة المحاولة تقطعه وينتقل للاحتياطي', () async {
    final t = _Fake(hangHosts: {'primary.example.com'});
    final sw = Stopwatch()..start();
    final res = await completeWithChain(
      t,
      _primary(),
      'sys',
      'user',
      wait: (_) async {},
      chain: const [_groq],
      policy: const RetryPolicy(attemptTimeout: Duration(milliseconds: 60)),
      providerTimeout: const Duration(milliseconds: 200),
      totalTimeout: const Duration(seconds: 5),
    );
    sw.stop();
    expect(res.servedBy, 'Groq');
    expect(sw.elapsedMilliseconds, lessThan(2000),
        reason: 'لا تعليق: المهلة قطعت الصامت وانتقلنا');
  });

  test('الكل صامت: حد إجمالي يوقف المحاولات برسالة عربية', () async {
    final t = _Fake(hangHosts: {
      'primary.example.com',
      'api.groq.com',
      'api.cloudflare.com'
    });
    final sw = Stopwatch()..start();
    await expectLater(
      completeWithChain(
        t,
        _primary(),
        'sys',
        'user',
        wait: (_) async {},
        chain: const [_groq, _cf],
        policy: const RetryPolicy(attemptTimeout: Duration(milliseconds: 50)),
        providerTimeout: const Duration(milliseconds: 60),
        totalTimeout: const Duration(milliseconds: 130),
      ),
      throwsA(predicate((e) {
        final m = e.toString();
        return m.contains('مهلة') && !m.contains('TimeoutException');
      })),
    );
    sw.stop();
    expect(sw.elapsedMilliseconds, lessThan(2000));
  });

  test('انتهت مهلة الجميع: رسالة عربية لا TimeoutException خام', () async {
    final t =
        _Fake(timeoutHosts: {'primary.example.com', 'api.groq.com'});
    await expectLater(
      completeWithChain(t, _primary(), 'sys', 'user',
          wait: (_) async {}, chain: const [_groq]),
      throwsA(predicate((e) {
        final m = e.toString();
        return m.contains('مهلة') &&
            m.contains('أعد تشغيل القسم') &&
            !m.contains('TimeoutException');
      })),
    );
  });

  test('لا احتياطي جاهز وانتهت المهلة: رسالة عربية تقول الحل', () async {
    final t = _Fake(timeoutHosts: {'primary.example.com'});
    await expectLater(
      completeWithChain(t, _primary(), 'sys', 'user',
          wait: (_) async {}, chain: const []),
      throwsA(predicate((e) {
        final m = e.toString();
        return m.contains('مهلة') &&
            m.contains('أعد تشغيل القسم') &&
            !m.contains('TimeoutException');
      })),
    );
  });

  test('اسم المزوّد المنقذ يُحفظ مع القسم ويعود بعد إعادة الفتح', () {
    const stage = StageRun(
        deptId: 'design',
        status: StageStatus.done,
        output: 'x',
        providerName: 'Groq',
        fallbackBy: 'Groq');
    final back = StageRun.fromJson(
        jsonDecode(jsonEncode(stage.toJson())) as Map<String, dynamic>);
    expect(back.fallbackBy, 'Groq');
    expect(stage.copyWith(status: StageStatus.running).fallbackBy, 'Groq');
  });
}
