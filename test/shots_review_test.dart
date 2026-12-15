// المراجعة تقرأ شاشات البناء: الصور توصل للجودة كصور حقيقية، ولا توصل
// لمزوّد لا يقرأ الصور — ولا يُقال إنها رأتها.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class Shots2 implements Transport {
  final List<String> bodies = [];
  final List<String> urls = [];
  String reviewReply = '[design]\n- نقطة\n';

  @override
  Future<HttpResult> post(
      String url, Map<String, String> headers, String body) async {
    bodies.add(body);
    urls.add(url);
    final isReview = body.contains('اكتب ملاحظاتك بصيغة ثابتة');
    if (isReview) {
      return HttpResult(200,
          '{"choices":[{"message":{"content":${jsonEncode(reviewReply)}}}]}');
    }
    return HttpResult(
        200, '{"choices":[{"message":{"content":"مخرج ${bodies.length}"}}]}');
  }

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

StudioSettings _keys({required bool vision}) {
  final s = StudioSettings.defaults();
  return s.copyWith(
    providers: {
      for (final k in ProviderKind.values)
        k: ProviderConfig(
            kind: k,
            apiKey: 'sk-test-1234567890',
            model: 'm-1',
            baseUrl: k == ProviderKind.custom ? 'https://free.example/v1' : ''),
    },
    customs: [
      CustomProvider(
        id: 'c1',
        name: 'خدمة تجريبية',
        baseUrl: 'https://free.example/v1',
        apiKey: 'sk-test-1234567890',
        model: 'm-1',
        vision: vision,
      ),
    ],
    customAssignment: const {'quality': 'c1'},
  );
}

List<MediaPart> _shots(int n) => [
      for (var i = 1; i <= n; i++)
        MediaPart('image/png', 'PNGBASE64$i', 'phone-$i.png'),
    ];

String _reviewBody(Shots2 rec) =>
    rec.bodies.firstWhere((b) => b.contains('اكتب ملاحظاتك بصيغة ثابتة'));

Future<Project> _built(Shots2 rec, StudioSettings keys) async {
  var p = Project.create('لعبة', 'فكرة');
  p = await StudioEngine(rec).run(p, keys);
  rec.bodies.clear();
  return p;
}

void main() {
  test('الجودة تستلم لقطات البناء كصور فعلية لما المزوّد يقرأ الصور', () async {
    final rec = Shots2();
    final keys = _keys(vision: true);
    final p = await _built(rec, keys);
    await StudioEngine(rec)
        .runReview(p, keys, shots: _shots(3));
    final body = _reviewBody(rec);
    expect(body, contains('"image_url"'));
    expect(body, contains('data:image/png;base64,PNGBASE641'));
    expect(body, contains('لقطات شاشة حقيقية'));
    expect(body, isNot(contains('لا تدّعِ أنك رأيتها')));
  });

  test('ثلاث لقطات كحد أقصى — الرابعة والخامسة لا تنبعث', () async {
    final rec = Shots2();
    final keys = _keys(vision: true);
    final p = await _built(rec, keys);
    await StudioEngine(rec).runReview(p, keys, shots: _shots(5));
    final body = _reviewBody(rec);
    expect('data:image/png;base64,'.allMatches(body).length, 3);
    expect(body, contains('PNGBASE643'));
    expect(body, isNot(contains('PNGBASE644')));
  });

  test('مزوّد لا يقرأ الصور: لا صور تنبعث، والمطالبة تقول ذلك صراحة', () async {
    final rec = Shots2();
    final keys = _keys(vision: false);
    final p = await _built(rec, keys);
    await StudioEngine(rec).runReview(p, keys, shots: _shots(3));
    final body = _reviewBody(rec);
    expect(body, isNot(contains('image_url')));
    expect(body, contains('لا تدّعِ أنك رأيتها'));
  });

  test('بلا لقطات: المراجعة تعمل كما كانت، بلا ذكر للصور', () async {
    final rec = Shots2();
    final keys = _keys(vision: true);
    final p = await _built(rec, keys);
    await StudioEngine(rec).runReview(p, keys);
    final body = _reviewBody(rec);
    expect(body, isNot(contains('image_url')));
    expect(body, isNot(contains('لقطات شاشة')));
  });

  test('قاعدة القراءة: المعروفون يقرأون، والمخصص يتبع اختيار صاحبه', () {
    expect(configReadsImages(const ProviderConfig(kind: ProviderKind.gemini)), isTrue);
    expect(
        configReadsImages(const ProviderConfig(kind: ProviderKind.deepseek)), isFalse);
    expect(
        configReadsImages(
            const ProviderConfig(kind: ProviderKind.custom, vision: true)),
        isTrue);
    expect(
        configReadsImages(
            const ProviderConfig(kind: ProviderKind.custom, vision: false)),
        isFalse);
  });

  test('لقطات المستودع: تُقرأ أسماؤها، وتُفكّ الصورة إلى base64 سليم', () async {
    final t = _RepoTransport();
    final c = GitHubClient(t, 'tok');
    final paths = await c.shotPaths('me/work', 'burj');
    expect(paths, ['games/burj/screenshots/phone-1.png', 'games/burj/screenshots/phone-2.png']);
    final m = await c.shotMedia('me/work', 'games/burj/screenshots/phone-1.png');
    expect(m, isNotNull);
    expect(m!.mimeType, 'image/png');
    expect(m.base64, base64Encode(utf8.encode('PNG-ONE')));
    expect(m.label, 'phone-1.png');
  });

  test('مستودع بلا لقطات يرجّع قائمة فاضية بلا استثناء', () async {
    final c = GitHubClient(_RepoTransport(empty: true), 'tok');
    expect(await c.shotPaths('me/work', 'burj'), isEmpty);
  });
}

class _RepoTransport implements Transport {
  _RepoTransport({this.empty = false});
  final bool empty;

  @override
  Future<HttpResult> get(String url, Map<String, String> h) async {
    if (url.endsWith('/contents/games/burj/screenshots')) {
      if (empty) return const HttpResult(404, '{}');
      return HttpResult(
          200,
          jsonEncode([
            {'name': 'phone-2.png', 'path': 'games/burj/screenshots/phone-2.png'},
            {'name': 'phone-1.png', 'path': 'games/burj/screenshots/phone-1.png'},
            {'name': 'notes.txt', 'path': 'games/burj/screenshots/notes.txt'},
          ]));
    }
    if (url.endsWith('/contents/games/burj/screenshots/phone-1.png')) {
      return HttpResult(200,
          jsonEncode({'content': base64Encode(utf8.encode('PNG-ONE'))}));
    }
    return const HttpResult(404, '{}');
  }

  @override
  Future<HttpResult> post(String u, Map<String, String> h, String b) async =>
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
