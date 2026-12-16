import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/net.dart';

class RoutedTransport implements Transport {
  final List<Map<String, String>> calls = [];
  final Map<String, String> replies = {};
  final Map<String, int> statuses = {};

  String? _match(String url) {
    String? best;
    for (final k in [...replies.keys, ...statuses.keys]) {
      if (url.contains(k) && (best == null || k.length > best.length)) {
        best = k;
      }
    }
    return best;
  }

  HttpResult _respond(String method, String url) {
    final k = _match(url);
    if (k == null) return const HttpResult(200, '{}');
    return HttpResult(statuses[k] ?? 200, replies[k] ?? '{}');
  }

  @override
  Future<HttpResult> get(String url, Map<String, String> headers) async {
    calls.add({'m': 'GET', 'u': url, 'auth': headers.containsKey('authorization') ? 'yes' : 'no'});
    return _respond('GET', url);
  }

  @override
  Future<HttpResult> post(
      String url, Map<String, String> headers, String body) async {
    calls.add({'m': 'POST', 'u': url, 'b': body});
    return _respond('POST', url);
  }

  @override
  Future<HttpResult> put(
          String url, Map<String, String> headers, String body) async =>
      HttpResult(200, '{}');

  @override
  Future<HttpResult> patch(
      String url, Map<String, String> headers, String body) async {
    calls.add({'m': 'PATCH', 'u': url, 'b': body});
    return _respond('PATCH', url);
  }

  @override
  Future<HttpResult> getOnce(String url, Map<String, String> headers) async {
    calls.add({'m': 'GET1', 'u': url, 'auth': headers.containsKey('authorization') ? 'yes' : 'no'});
    if (url.contains('/logs')) {
      return const HttpResult(302, '', location: 'https://blob.example/log.txt');
    }
    return _respond('GET', url);
  }
}

void main() {
  group('GitHub', () {
    late RoutedTransport t;
    late GitHubClient gh;

    setUp(() {
      t = RoutedTransport();
      gh = GitHubClient(t, 'tok');
      t.replies['/user'] = '{"login":"mandoobai-dev"}';
      t.replies['/repos/a/b/git/ref/heads/main'] =
          '{"object":{"sha":"parent1"}}';
      t.replies['/repos/a/b/git/commits/parent1'] = '{"tree":{"sha":"tree1"}}';
      t.replies['/git/blobs'] = '{"sha":"blob1"}';
      t.replies['/repos/a/b/git/trees'] = '{"sha":"tree2"}';
      t.replies['/repos/a/b/git/commits'] = '{"sha":"commit2"}';
      t.replies['/repos/a/b/git/refs/heads/main'] = '{"ref":"refs/heads/main"}';
    });

    test('me بيرجّع اسم الحساب', () async {
      final u = await gh.me();
      expect(u.login, 'mandoobai-dev');
    });

    test('repoExists بيفرّق بين 404 و 200', () async {
      expect(await gh.repoExists('a/b'), isTrue);
      t.statuses['/repos/a/b'] = 404;
      expect(await gh.repoExists('a/b'), isFalse);
    });

    test('commitFiles بيكتب الملفات بكوميت واحد ويحدّث الفرع', () async {
      final sha = await gh.commitFiles('a/b', {
        'lib/main.dart': 'void main() {}',
        '.github/workflows/build-apk.yml': 'name: x',
      }, message: 'studio');

      expect(sha, 'commit2');
      final treeCall = t.calls.firstWhere((c) => c['u']!.endsWith('/git/trees'));
      final body = jsonDecode(treeCall['b']!) as Map;
      expect(body['base_tree'], 'tree1');
      final paths = (body['tree'] as List).map((e) => (e as Map)['path']).toList();
      expect(paths, containsAll(['lib/main.dart', '.github/workflows/build-apk.yml']));

      final blobCall = t.calls.firstWhere((c) => c['u']!.endsWith('/git/blobs'));
      final blobBody = jsonDecode(blobCall['b']!) as Map;
      expect(blobBody['encoding'], 'base64');
      expect(utf8.decode(base64Decode(blobBody['content'] as String)),
          'void main() {}');

      final commitCall = t.calls.firstWhere(
          (c) => c['u']!.endsWith('/git/commits') && c['m'] == 'POST');
      final commitBody = jsonDecode(commitCall['b']!) as Map;
      expect(commitBody['parents'], ['parent1']);
      expect(commitBody['tree'], 'tree2');

      final refCall = t.calls.last;
      expect(refCall['u'], endsWith('/git/refs/heads/main'));
      expect((jsonDecode(refCall['b']!) as Map)['sha'], 'commit2');
    });

    test('runForCommit بيختار تشغيل كوميتنا وسير عملنا بس', () async {
      t.replies['/actions/runs'] = jsonEncode({
        'workflow_runs': [
          {
            'id': 9,
            'run_number': 99,
            'status': 'completed',
            'conclusion': 'success',
            'head_sha': 'other',
            'html_url': 'u',
            'created_at': 't',
            'path': '.github/workflows/build-game-x.yml',
          },
          {
            'id': 7,
            'run_number': 12,
            'status': 'in_progress',
            'conclusion': null,
            'head_sha': 'abc',
            'html_url': 'u',
            'created_at': 't',
            'path': '.github/workflows/build-game-x.yml',
          },
          {
            'id': 8,
            'run_number': 5,
            'status': 'completed',
            'conclusion': 'success',
            'head_sha': 'abc',
            'html_url': 'u',
            'created_at': 't',
            'path': '.github/workflows/build-studio-apk.yml',
          },
        ],
      });
      final r = await gh.runForCommit('a/b',
          sha: 'abc', workflowPath: '.github/workflows/build-game-x.yml');
      expect(r!.id, 7);
      expect(r.runNumber, 12);
      expect(r.finished, isFalse);
      expect(
        await gh.runForCommit('a/b', sha: 'nope', workflowPath: 'x'),
        isNull,
      );
    });

    test('jobs و jobLog بيرجّعوا سجل الفشل', () async {
      t.replies['/actions/runs/7/jobs'] =
          '{"jobs":[{"id":3,"name":"build","conclusion":"failure"}]}';
      t.replies['https://blob.example/log.txt'] = 'line1\nline2\nError: gradle failed';
      final jobs = await gh.jobs('a/b', 7);
      expect(jobs.single.id, 3);
      expect(jobs.single.conclusion, 'failure');
      final log = await gh.jobLog('a/b', 3);
      expect(log.contains('gradle failed'), isTrue);
    });

    test('jobLog بيتبع التحويل بلا توكن للرابط الموقّع', () async {
      t.replies['https://blob.example/log.txt'] = 'line1\nERROR: gradle failed';
      final log = await gh.jobLog('a/b', 3);
      expect(log.contains('gradle failed'), isTrue);
      final blobCall = t.calls.firstWhere((c) => c['u'] == 'https://blob.example/log.txt');
      expect(blobCall['auth'], 'no', reason: 'التوكن ما بينبعت للرابط الموقّع');
    });

    test('releaseApkUrl بيلاقي ملف APK', () async {
      t.replies['/releases/tags/build-12'] =
          '{"assets":[{"name":"app-release.apk","browser_download_url":"https://x/app.apk"}]}';
      expect(await gh.releaseApkUrl('a/b', 'build-12'), 'https://x/app.apk');
    });

    test('التوكن المرفوض بيطلّع رسالة واضحة', () async {
      t.statuses['/user'] = 401;
      t.replies['/user'] = '{"message":"Bad credentials"}';
      expect(
        () => gh.me(),
        throwsA(predicate((e) => e.toString().contains('401'))),
      );
    });
  });

  group('اسم المجلد', () {
    test('عنوان عربي بيرجع اسم آمن بالمعرّف', () {
      expect(slugFor('برج الأرقام', '1700000000'), 'game-000000');
    });
    test('عنوان إنجليزي بينضّف', () {
      expect(slugFor('Tower  Of Numbers!', 'x'), 'tower-of-numbers');
    });
  });

  group('ملفات المستودع', () {
    test('بيطلّع main.dart وpubspec وسير العمل', () {
      const out = 'هيكل:\n```dart\nvoid main() => runApp(const App());\n```\n';
      final plan = planRepoFiles(out, 'my-game');
      expect(plan.ok, isTrue);
      expect(plan.files['games/my-game/lib/main.dart'], contains('runApp'));
      expect(plan.files['privacy/my-game.html'], contains('سياسة الخصوصية'));
      expect(plan.files['play/README.md'], contains('Google Play'));
      expect(plan.files['play/README.md'], contains('٨٠'));
      expect(plan.files['games/my-game/pubspec.yaml'], contains('flutter'));
      expect(plan.workflowPath, '.github/workflows/build-game-my-game.yml');
      final wf = plan.files[plan.workflowPath]!;
      expect(wf, contains('flutter build apk --release'));
      expect(wf, contains("flutter-version: '3.50.3'"));
      expect(wf, contains('working-directory: games/my-game'));
      expect(plan.tagFor(7), 'game-my-game-7');
    });

    test('بلا بلوك dart بيرجّع خطأ واضح مش ملف فارغ', () {
      final plan = planRepoFiles('ما في كود هون', 'g');
      expect(plan.ok, isFalse);
      expect(plan.error.contains('dart'), isTrue);
      expect(plan.files, isEmpty);
    });

    test('بياخذ أكبر بلوك dart لو في كذا واحد', () {
      const out = '```dart\nshort\n```\n```dart\nvoid main(){ /* أطول بكثير */ }\n```';
      final plan = planRepoFiles(out, 'my-game');
      expect(plan.files['games/my-game/lib/main.dart'], contains('أطول'));
    });
  });
}
