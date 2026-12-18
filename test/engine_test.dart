import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class FakeTransport implements Transport {
  final List<String> urls = [];
  final List<String> bodies = [];
  int status = 200;
  String reply = '';

  /// كل مزوّد بيرد بشكله — الاختبار بيغطي القراءة الحقيقية لكل واحد.
  String _replyFor(String url) {
    if (reply.isNotEmpty) return reply;
    if (url.contains('anthropic')) {
      return '{"content":[{"type":"text","text":"مخرج من المزوّد"}]}';
    }
    if (url.contains('generativelanguage')) {
      return '{"candidates":[{"content":{"parts":[{"text":"مخرج من المزوّد"}]}}]}';
    }
    return '{"choices":[{"message":{"content":"مخرج من المزوّد"}}]}';
  }

  @override
  Future<HttpResult> post(
      String url, Map<String, String> headers, String body) async {
    urls.add(url);
    bodies.add(body);
    return HttpResult(status, _replyFor(url));
  }

  @override
  Future<HttpResult> get(String url, Map<String, String> headers) async =>
      HttpResult(status, reply);

  @override
  Future<HttpResult> patch(
          String url, Map<String, String> headers, String body) async =>
      HttpResult(status, reply);

  @override
  Future<HttpResult> getOnce(String url, Map<String, String> headers) async =>
      HttpResult(status, reply);

  @override
  Future<HttpResult> put(
          String url, Map<String, String> headers, String body) async =>
      HttpResult(200, '{}');
}

StudioSettings keyedAll(String key) => StudioSettings(
      providers: {
        for (final k in ProviderKind.values)
          k: ProviderConfig(
            kind: k,
            apiKey: key,
            model: k == ProviderKind.custom ? 'custom-model' : '',
            baseUrl: k == ProviderKind.custom ? 'https://x.test/v1' : '',
          ),
      },
      assignment: StudioSettings.defaults().assignment,
    );

void main() {
  group('المحرّك', () {
    test('يمشي على الخمسة بالترتيب', () async {
      final t = FakeTransport();
      final engine = StudioEngine(t);
      final p = await engine.run(Project.create('لعبة', 'فكرة'), keyedAll('k'));
      expect(p.stages.map((s) => s.deptId).toList(), departmentOrder);
      expect(p.doneCount, 5);
      expect(t.urls.length, 5);
      expect(p.finished, isTrue);
    });

    test('بلا مفتاح: كل قسم يرجّع نسخة تجريبية ومحدش بيكلّم الشبكة', () async {
      final t = FakeTransport();
      final engine = StudioEngine(t);
      final p = await engine.run(
          Project.create('لعبة', 'فكرة'), StudioSettings.defaults());
      expect(t.urls, isEmpty);
      expect(p.doneCount, 5);
      expect(p.stages.every((s) => s.demo), isTrue);
      expect(p.stages.every((s) => s.output.contains('نسخة تجريبية')), isTrue);
    });

    test('يقف عند القسم اللي يفشل ويحفظ الخطأ', () async {
      final t = FakeTransport()
        ..status = 401
        ..reply = '{"error":{"message":"bad key"}}';
      final engine = StudioEngine(t);
      final p = await engine.run(Project.create('لعبة', 'فكرة'), keyedAll('k'));
      expect(p.stages.first.status, StageStatus.failed);
      expect(p.stages.first.error.contains('المفتاح غير صحيح'), isTrue);
      expect(p.stages.first.errorRaw.contains('bad key'), isTrue);
      expect(p.doneCount, 0);
      // 401 يجرّب الاحتياطي (الدفعة ٣) لكن لا قسم بعد الفاشل يبدأ.
      expect(p.stages[1].status, StageStatus.pending,
          reason: 'ما بيكمّل بعد الفشل');
    });

    test('القسم اللي بعده بياخذ مخرجات اللي قبله', () async {
      final t = FakeTransport();
      final engine = StudioEngine(t);
      await engine.run(Project.create('لعبة', 'فكرة'), keyedAll('k'));
      final second = jsonDecode(t.bodies[1]) as Map;
      final messages = second['messages'] as List;
      final user =
          ((messages.last as Map)['content'] ?? '').toString();
      expect(user.contains('مخرج من المزوّد'), isTrue);
      expect(user.contains('تصميم اللعبة'), isTrue);
    });

    test('القسم اللي خلص ما بينعاد لما نكمل', () async {
      final t = FakeTransport();
      final engine = StudioEngine(t);
      var p = await engine.run(Project.create('لعبة', 'فكرة'), keyedAll('k'));
      t.urls.clear();
      p = await engine.run(p, keyedAll('k'));
      expect(t.urls, isEmpty);
    });

    test('إعادة من الأول بتمسح المخرجات', () async {
      final engine = StudioEngine(FakeTransport());
      final p = await engine.run(
          Project.create('لعبة', 'فكرة'), StudioSettings.defaults());
      final cleared = p.cleared();
      expect(cleared.doneCount, 0);
      expect(cleared.stages.every((s) => s.output.isEmpty), isTrue);
    });

    test('كود العرض التجريبي ما فيه متغيرات خام', () async {
      final engine = StudioEngine(FakeTransport());
      final p = await engine.run(
          Project.create('برج الأرقام', 'لعبة قصيرة'), StudioSettings.defaults());
      final code = p.stages.firstWhere((s) => s.deptId == 'code').output;
      expect(code.contains(r'$title'), isFalse);
      expect(code.contains(r'$idea'), isFalse);
      expect(code.contains('برج الأرقام'), isTrue);
      expect(code.contains(r'$score'), isTrue);
    });

    test('المزوّد المخصص بلا عنوان يشتغل تجريبي', () async {
      final settings = StudioSettings(
        providers: {
          for (final k in ProviderKind.values)
            k: ProviderConfig(kind: k, apiKey: 'k'),
        },
        assignment: StudioSettings.defaults().assignment,
      );
      final t = FakeTransport();
      final p = await StudioEngine(t).run(Project.create('ل', 'ف'), settings);
      final last = p.stages.last;
      expect(last.deptId, 'quality');
      expect(last.demo, isTrue);
      expect(t.urls.length, 4);
    });
  });
}
