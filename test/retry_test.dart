// حدّ السرعة (HTTP 429): ننتظر المدة اللي يطلبها المزوّد ونعيد نفس الطلب،
// بلا إعادة قسم ولا جولة، وبلا خسارة أي شغل نجح قبل الرفض.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

String _ok(String text) => jsonEncode({
      'choices': [
        {
          'message': {'content': text}
        }
      ]
    });

/// رسالة 429 بشكل Groq، بلا أي معرّف حساب أو رابط.
String _rateBody(String wait) => jsonEncode({
      'error': {
        'message': 'Rate limit reached for model m in organization on tokens '
            'per minute (TPM): Limit 8000, Used 7968, Requested 4309. '
            'Please try again in $wait.'
      }
    });

class _Scripted implements Transport {
  _Scripted(this.replies);
  final List<HttpResult> replies;
  final List<String> urls = [];
  final List<String> bodies = [];
  int calls = 0;

  @override
  Future<HttpResult> post(
      String url, Map<String, String> headers, String body) async {
    urls.add(url);
    bodies.add(body);
    final r = replies[calls < replies.length ? calls : replies.length - 1];
    calls++;
    return r;
  }

  @override
  Future<HttpResult> get(String u, Map<String, String> h) async =>
      const HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async =>
      const HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async =>
      const HttpResult(200, '{}');
  @override
  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      const HttpResult(200, '{}');
}

ProviderConfig _cfg() => const ProviderConfig(
    kind: ProviderKind.openai, apiKey: 'k', model: 'm1');

StudioSettings _keyed() => StudioSettings(
      providers: {
        for (final k in ProviderKind.values)
          k: ProviderConfig(
            kind: k,
            apiKey: 'k',
            model: k == ProviderKind.custom ? 'custom-model' : '',
            baseUrl: k == ProviderKind.custom ? 'https://x.test/v1' : '',
          ),
      },
      // كل الأقسام على نفس الشكل في الاختبار، فنقرأ ردًّا واحدًا معروفًا.
      assignment: {for (final d in departmentOrder) d: ProviderKind.openai},
    );

void main() {
  group('قراءة مدة الانتظار', () {
    test('من نص Groq: 32.0775s', () {
      final w = providerWait(HttpResult(429, _rateBody('32.0775s')));
      expect(w, isNotNull);
      expect(w!.inMilliseconds, 32078);
    });

    test('من نص فيه دقائق وثوان: 1m2.4s', () {
      final w = providerWait(HttpResult(429, _rateBody('1m2.4s')));
      expect(w!.inMilliseconds, 62400);
    });

    test('من هيدر retry-after', () {
      final w = providerWait(const HttpResult(429, '{}', headers: {'retry-after': '6'}));
      expect(w, const Duration(seconds: 6));
    });

    test('بلا أي إشارة: null — فينتظر الاستوديو مدة افتراضية', () {
      expect(providerWait(const HttpResult(429, '{}')), isNull);
    });
  });

  group('إعادة الطلب عند 429', () {
    test('429 ثم نجاح: ينتظر المدة المطلوبة ويعيد نفس الطلب بالحرف', () async {
      final t = _Scripted([
        HttpResult(429, _rateBody('32.0775s')),
        HttpResult(200, _ok('تم')),
      ]);
      final waits = <Duration>[];
      final out = await complete(t, _cfg(), 's', 'u',
          wait: (d) async => waits.add(d));
      expect(out, 'تم');
      expect(t.calls, 2);
      expect(waits.length, 1);
      expect(waits.single.inMilliseconds, 32578,
          reason: 'مدة المزوّد + هامش نصف ثانية');
      expect(t.bodies.first, t.bodies.last, reason: 'نفس الطلب، بلا إعادة بناء');
    });

    test('هيدر retry-after بيغلب المدة الافتراضية', () async {
      final t = _Scripted([
        const HttpResult(429, '{}', headers: {'retry-after': '6'}),
        HttpResult(200, _ok('تم')),
      ]);
      final waits = <Duration>[];
      final out = await complete(t, _cfg(), 's', 'u',
          wait: (d) async => waits.add(d));
      expect(out, 'تم');
      expect(waits.single, const Duration(milliseconds: 6500));
    });

    test('429 متكرر: أربع محاولات ثم رسالة دقيقة بلا ادعاء أن الرصيد اليومي خلص',
        () async {
      final t = _Scripted([HttpResult(429, _rateBody('6s'))]);
      final waits = <Duration>[];
      Object? caught;
      try {
        await complete(t, _cfg(), 's', 'u', wait: (d) async => waits.add(d));
      } catch (e) {
        caught = e;
      }
      expect(caught, isA<ApiException>());
      final msg = caught.toString();
      expect(t.calls, 4);
      expect(waits.length, 3);
      expect(msg, contains('انتظرنا'));
      expect(msg, contains('مرة'));
      expect(msg.contains('رصيدك اليومي'), isFalse);
      expect((caught as ApiException).raw, contains('Rate limit reached'));
    });

    test('خطأ غير 429 ما بينعاد', () async {
      final t = _Scripted([const HttpResult(500, '{}')]);
      Object? caught;
      try {
        await complete(t, _cfg(), 's', 'u', wait: (d) async {});
      } catch (e) {
        caught = e;
      }
      expect(caught, isA<ApiException>());
      expect(t.calls, 1);
    });

    test('المزوّد طلب انتظارًا أطول من الحد: يفشل فورًا ويقول المدة', () async {
      final t = _Scripted([HttpResult(429, _rateBody('600s'))]);
      final waits = <Duration>[];
      Object? caught;
      try {
        await complete(t, _cfg(), 's', 'u', wait: (d) async => waits.add(d));
      } catch (e) {
        caught = e;
      }
      expect(t.calls, 1);
      expect(waits, isEmpty);
      expect(caught.toString(), contains('أطول من الحد'));
    });

    test('محاولة واحدة بلا انتظار: رسالة قصيرة', () async {
      final t = _Scripted([HttpResult(429, _rateBody('6s'))]);
      Object? caught;
      try {
        await complete(t, _cfg(), 's', 'u',
            policy: const RetryPolicy(attempts: 1), wait: (d) async {});
      } catch (e) {
        caught = e;
      }
      expect(t.calls, 1);
      expect(caught.toString(), contains('حدّ عدد الرموز بالدقيقة'));
    });
  });

  group('تمييز الـ429: مؤقت مقابل حصة خلصت', () {
    test('حدّ الرموز بالدقيقة = مؤقت', () {
      expect(classify429(HttpResult(429, _rateBody('32.0775s'))),
          RateLimitKind.temporary);
    });

    test('حصة يومية (TPD) = خلصت، حتى لو الرسالة فيها rate limit', () {
      const body =
          '{"error":{"message":"Rate limit reached for model m on tokens per day '
          '(TPD): Limit 100000, Used 100000, Requested 4309. Please try again in 12h."}}';
      expect(classify429(const HttpResult(429, body)), RateLimitKind.exhausted);
    });

    test('رصيد OpenAI (insufficient_quota) = خلصت', () {
      const body = '{"error":{"type":"insufficient_quota","code":"insufficient_quota",'
          '"message":"You exceeded your current quota, please check your plan and billing details."}}';
      expect(classify429(const HttpResult(429, body)), RateLimitKind.exhausted);
    });

    test('رابط billing بلا كلمة حصة ما بيخليها «خلصت»', () {
      // نفس شكل رسالة Groq عن الدقيقة، ومعها رابط billing في آخرها.
      const body = '{"error":{"message":"Rate limit reached on tokens per minute '
          '(TPM). Please try again in 6s. Need more tokens? Upgrade at '
          'https://console.example/settings/billing"}}';
      expect(classify429(const HttpResult(429, body)), RateLimitKind.temporary);
    });

    test('429 بلا أي كلمة عن السبب = غير معروف', () {
      expect(classify429(const HttpResult(429, '{}')), RateLimitKind.unknown);
    });

    test('حصة خلصت: ما بينعاد ولا بينقال إنه حدّ بالدقيقة', () async {
      const body = '{"error":{"type":"insufficient_quota","message":'
          '"You exceeded your current quota."}}';
      final t = _Scripted([const HttpResult(429, body)]);
      final waits = <Duration>[];
      Object? caught;
      try {
        await complete(t, _cfg(), 's', 'u', wait: (d) async => waits.add(d));
      } catch (e) {
        caught = e;
      }
      expect(t.calls, 1, reason: 'الحصة الخالصة ما بتنتظر');
      expect(waits, isEmpty);
      expect(caught.toString(), contains('الحصة أو الرصيد انتهى'));
      expect(caught.toString().contains('بالدقيقة'), isFalse);
      expect((caught as ApiException).raw, contains('quota'));
    });

    test('429 غير مفهوم: ما بينعاد وبيقول إنه ما أعدنا', () async {
      final t = _Scripted([const HttpResult(429, '{}')]);
      Object? caught;
      try {
        await complete(t, _cfg(), 's', 'u', wait: (d) async {});
      } catch (e) {
        caught = e;
      }
      expect(t.calls, 1);
      expect(caught.toString(), contains('فلم تُعَد المحاولة'));
    });
  });

  group('طبقة الشبكة والوقت الحقيقي', () {
    test('رد فعلي من خادم محلي: هيدر retry-after بيوصل ويُقرأ', () async {
      final srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      srv.listen((req) {
        req.response.statusCode = 429;
        req.response.headers.set('retry-after', '3');
        req.response.write(
            '{"error":{"message":"Rate limit reached. Please try again in 2s."}}');
        req.response.close();
      });
      final res = await IoTransport()
          .get('http://127.0.0.1:${srv.port}/x', const {});
      await srv.close(force: true);
      expect(res.status, 429);
      expect(providerWait(res), const Duration(seconds: 3),
          reason: 'الهيدر بيغلب نص الرسالة');
    });

    test('بالوقت الحقيقي: الانتظار بيصير فعلًا قبل إعادة الطلب', () async {
      final t = _Scripted([
        const HttpResult(429, '{}', headers: {'retry-after': '1'}),
        HttpResult(200, _ok('تم')),
      ]);
      final sw = Stopwatch()..start();
      final out = await complete(t, _cfg(), 's', 'u');
      sw.stop();
      expect(out, 'تم');
      expect(t.calls, 2);
      expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(1400),
          reason: 'ثانية من المزوّد + نصف ثانية هامش');
    });
  });

  group('الرد المقطوع مع 429', () {
    test('الجزء الأول بينحفظ: 429 في الجولة الثانية ما بيرمي الشغل السابق', () async {
      final t = _Scripted([
        HttpResult(200, _ok('```dart\nvoid main() {\n')),
        HttpResult(429, _rateBody('6s')),
        HttpResult(200, _ok('}\n```')),
      ]);
      final waits = <Duration>[];
      final res = await completeLong(t, _cfg(), 's', 'u',
          wait: (d) async => waits.add(d));
      expect(t.calls, 3);
      expect(waits.length, 1);
      expect(res.complete, isTrue);
      expect(res.text, contains('void main()'));
      expect(res.text, contains('}'));
    });
  });

  group('المحرّك', () {
    test('قسم واحد يرجع 429 ثم ينجح: القسم يكمل، وما بينعاد، وما بينمسح', () async {
      final t = _Scripted([
        HttpResult(429, _rateBody('6s')),
        HttpResult(200, _ok('مخرج من المزوّد')),
      ]);
      final waits = <Duration>[];
      final engine = StudioEngine(t, wait: (d) async => waits.add(d));
      final p = await engine.run(Project.create('لعبة', 'فكرة'), _keyed(),
          only: 'code');
      final code = p.stages.firstWhere((s) => s.deptId == 'code');
      expect(code.status, StageStatus.done);
      expect(code.output.contains('مخرج من المزوّد'), isTrue);
      expect(t.calls, 2, reason: 'طلب واحد للقسم، ومحاولة ثانية لنفس الطلب');
      expect(waits.single, const Duration(milliseconds: 6500));
      expect(p.doneCount, 1, reason: 'باقي الأقسام ما اشتغلت');
      expect(p.stages.where((s) => s.status == StageStatus.failed), isEmpty);
    });

    test('حصة يومية عند القسم: يفشل بنداء واحد وبرسالة عن الحصة لا عن الدقيقة',
        () async {
      const body = '{"error":{"message":"Rate limit reached on tokens per day '
          '(TPD): Limit 100000, Used 100000."}}';
      final t = _Scripted([const HttpResult(429, body)]);
      final waits = <Duration>[];
      final engine = StudioEngine(t, wait: (d) async => waits.add(d));
      // بلا احتياط: نفحص رسالة الحصة نفسها، لا انتقال السلسلة.
      final p = await engine.run(
          Project.create('لعبة', 'فكرة').withFallbackOn(false), _keyed(),
          only: 'code');
      final code = p.stages.firstWhere((s) => s.deptId == 'code');
      expect(code.status, StageStatus.failed);
      expect(t.calls, 1);
      expect(waits, isEmpty);
      expect(code.error.contains('الحصة أو الرصيد انتهى'), isTrue);
      expect(code.error.contains('بالدقيقة'), isFalse);
      expect(code.errorRaw.contains('tokens per day'), isTrue);
    });

    test('كل الأقسام تمرّ حتى لو كل واحد صادف 429 مرة', () async {
      // كل طلب أول بيرجع 429، وكل تالٍ بينجح.
      var n = 0;
      final engine = StudioEngine(_Alternating(() => n++),
          wait: (d) async {});
      final p = await engine.run(Project.create('لعبة', 'فكرة'), _keyed());
      expect(p.doneCount, 5);
    });
  });
}

/// كل نداء أول بيرجع 429، وكل نداء ثانٍ بينجح — لتشغيل خمسة أقسام كاملة.
class _Alternating implements Transport {
  _Alternating(this.next);
  final int Function() next;

  @override
  Future<HttpResult> post(
      String url, Map<String, String> headers, String body) async {
    final i = next();
    if (i.isEven) return HttpResult(429, _rateBody('6s'));
    return HttpResult(200, _ok('مخرج من المزوّد'));
  }

  @override
  Future<HttpResult> get(String u, Map<String, String> h) async =>
      const HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async =>
      const HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async =>
      const HttpResult(200, '{}');
  @override
  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      const HttpResult(200, '{}');
}
