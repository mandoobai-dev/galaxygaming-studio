import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class _Gh implements Transport {
  int getStatus = 404;
  bool isPrivate = true;
  int postStatus = 201;
  final List<String> posted = [];

  @override
  Future<HttpResult> get(String url, Map<String, String> headers) async =>
      HttpResult(getStatus, '{"private": $isPrivate}');

  @override
  Future<HttpResult> post(
      String url, Map<String, String> headers, String body) async {
    posted.add('$url $body');
    return HttpResult(postStatus, '{}');
  }

  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
}


/// نقل وهمي بيردّ حسب العنوان — لفحص اختيار مستودع العمل.
class _GhMap implements Transport {
  _GhMap(this.gets, {this.postStatus = 403});
  final Map<String, int> gets;
  final int postStatus;
  final List<String> posts = [];
  final List<String> urls = [];

  @override
  Future<HttpResult> get(String url, Map<String, String> headers) async {
    urls.add(url);
    final code = gets.entries
        .where((e) => url.endsWith(e.key))
        .map((e) => e.value)
        .followedBy([404])
        .first;
    return HttpResult(code,
        code == 200 ? '{"private": true}' : '{"message":"Not Found"}');
  }

  @override
  Future<HttpResult> post(
      String url, Map<String, String> headers, String body) async {
    posts.add('$url $body');
    return HttpResult(postStatus, '{}');
  }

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

void _resolveTests() {
  test('مستودع موجود وخاص: يُستعمل كما هو بلا تنبيه', () async {
    final t = _GhMap({'/repos/me/games': 200});
    final c = await GitHubClient(t, 'tok').resolveWorkRepo('me/games');
    expect(c.repo, 'me/games');
    expect(c.notice, isEmpty);
    expect(t.posts, isEmpty);
  });

  test('اسم محفوظ غير موجود: يُكتب على الاسم المشتق ويُقال على الشاشة', () async {
    final t = _GhMap({
      '/repos/me/old-work': 404,
      '/repos/me/games-work': 200,
    });
    final c = await GitHubClient(t, 'tok')
        .resolveWorkRepo('me/old-work', fallback: 'me/games-work');
    expect(c.repo, 'me/games-work');
    expect(c.notice, contains('me/old-work'));
    expect(c.notice, contains('me/games-work'));
    expect(c.notice, contains('غير موجود'));
    expect(t.posts, isEmpty);
  });

  test('غير موجود والاثنان غائبان: رسالة تقول السبب والاسم الصحيح', () async {
    final t = _GhMap({
      '/repos/me/old-work': 404,
      '/repos/me/games-work': 404,
    });
    expect(
      () => GitHubClient(t, 'tok')
          .resolveWorkRepo('me/old-work', fallback: 'me/games-work'),
      throwsA(predicate((e) =>
          e.toString().contains('403') &&
          e.toString().contains('Administration: Read and write') &&
          e.toString().contains('README') &&
          e.toString().contains('me/games-work'))),
    );
    expect(t.posts, isEmpty);
  });

  test('403 على المستودع نفسه: رسالة تذكر الاسم البديل', () async {
    final t = _GhMap({'/repos/me/old-work': 403});
    expect(
      () => GitHubClient(t, 'tok')
          .resolveWorkRepo('me/old-work', fallback: 'me/games-work'),
      throwsA(predicate((e) =>
          e.toString().contains('403') && e.toString().contains('me/games-work'))),
    );
  });
}

void main() {
  test('مستودع العمل بينشتق من العام إذا ما انكتب', () {
    const gh = GitHubConfig(token: 't', repo: 'mandoobai-dev/studio');
    expect(gh.workRepoEffective, 'mandoobai-dev/studio-work');
    const explicit = GitHubConfig(
        token: 't', repo: 'mandoobai-dev/studio', workRepo: 'me/mygames');
    expect(explicit.workRepoEffective, 'me/mygames');
    // بلا إعداد: لا مستودع عمل إطلاقًا — لا مستودع مطوّر مكتوب افتراضيًا
    // يُكتب فيه مشروع أي مستخدم آخر.
    expect(const GitHubConfig().workRepoEffective, '');
    expect(const GitHubConfig().derivedWorkRepo, '');
  });

  test('مستودع العمل بيتنشأ خاص إذا مش موجود', () async {
    final t = _Gh()..getStatus = 404;
    await GitHubClient(t, 'tok').ensurePrivateRepo('me/games');
    expect(t.posted.length, 1);
    expect(t.posted.first.contains('/user/repos'), isTrue);
    expect(t.posted.first.contains('"private":true'), isTrue);
    expect(t.posted.first.contains('"name":"games"'), isTrue);
  });

  test('مستودع عام موجود = رفض الكتابة', () async {
    final t = _Gh()
      ..getStatus = 200
      ..isPrivate = false;
    expect(
      () => GitHubClient(t, 'tok').ensurePrivateRepo('me/games'),
      throwsA(predicate((e) => e.toString().contains('عام'))),
    );
    expect(t.posted, isEmpty); // ما كتب شي
  });

  test('مستودع خاص موجود = يمشي بلا إنشاء', () async {
    final t = _Gh()
      ..getStatus = 200
      ..isPrivate = true;
    await GitHubClient(t, 'tok').ensurePrivateRepo('me/games');
    expect(t.posted, isEmpty);
  });

  test('فشل الإنشاء بيرمي وما بيكتب', () async {
    final t = _Gh()
      ..getStatus = 404
      ..postStatus = 403;
    expect(
      () => GitHubClient(t, 'tok').ensurePrivateRepo('me/games'),
      throwsA(predicate((e) => e.toString().contains('تعذّر إنشاء'))),
    );
  });

  test('اسم مستودع غير صالح بيرمي', () async {
    expect(
      () => GitHubClient(_Gh(), 'tok').ensurePrivateRepo('games'),
      throwsA(predicate((e) => e.toString().contains('غير صالح'))),
    );
  });

  test('بيانات المستودعين بتنحفظ وترجع', () {
    const gh = GitHubConfig(
        token: 't', repo: 'a/src', workRepo: 'a/work', privateRepo: true);
    final back = GitHubConfig.fromJson(gh.toJson());
    expect(back.repo, 'a/src');
    expect(back.workRepo, 'a/work');
    expect(back.workRepoEffective, 'a/work');
  });
  _resolveTests();
}
