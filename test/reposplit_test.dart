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

void main() {
  test('مستودع العمل بينشتق من العام إذا ما انكتب', () {
    const gh = GitHubConfig(token: 't', repo: 'mandoobai-dev/studio');
    expect(gh.workRepoEffective, 'mandoobai-dev/studio-work');
    const explicit = GitHubConfig(
        token: 't', repo: 'mandoobai-dev/studio', workRepo: 'me/mygames');
    expect(explicit.workRepoEffective, 'me/mygames');
    expect(const GitHubConfig().workRepoEffective, '');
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
      throwsA(predicate((e) => e.toString().contains('ما قدرت أنشئ'))),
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
}
