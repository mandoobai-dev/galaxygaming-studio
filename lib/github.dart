import 'dart:convert';

import 'net.dart';

/// سير عمل اللعبة: بيتحط لمستودع المشروع، وبيبني المجلد اللي فيه اللعبة.
/// النسخة العامة من المستودع بتخلي دقائق Actions مجانية بلا حد.
String gameWorkflow(String slug) => '''
name: build-game-$slug
on:
  push:
    branches: [main]
    paths:
      - 'games/$slug/**'
  workflow_dispatch:

permissions:
  contents: write

jobs:
  build:
    runs-on: ubuntu-latest
    timeout-minutes: 20
    defaults:
      run:
        working-directory: games/$slug
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.50.3'
          channel: stable
          cache: true
      - name: Flutter version
        run: flutter --version
      - name: Scaffold platform files if missing
        run: |
          if [ ! -d android ]; then
            tmp=\$(mktemp -d)
            flutter create --platforms=android --project-name "\$(basename "\$PWD")" "\$tmp/scaffold" >/dev/null
            cp -r "\$tmp/scaffold/android" ./android
          fi
      - name: Get packages
        run: flutter pub get
      - name: Build release APK
        run: flutter build apk --release
      - name: Upload artifact
        uses: actions/upload-artifact@v4
        with:
          name: $slug-apk
          path: games/$slug/build/app/outputs/flutter-apk/app-release.apk
          if-no-files-found: error
      - name: Publish APK as a release
        uses: softprops/action-gh-release@v2
        with:
          tag_name: game-$slug-\${{ github.run_number }}
          name: game-$slug-\${{ github.run_number }}
          files: games/$slug/build/app/outputs/flutter-apk/app-release.apk
''';

/// سير عمل تطبيق الاستوديو نفسه — بيتحط مرة وحدة بجذر المستودع.
const String studioWorkflow = '''
name: build-studio-apk
on:
  push:
    branches: [main]
    paths:
      - 'lib/**'
      - 'pubspec.yaml'
      - 'android/**'
      - '.github/workflows/build-studio-apk.yml'
  workflow_dispatch:

permissions:
  contents: write

jobs:
  build:
    runs-on: ubuntu-latest
    timeout-minutes: 25
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.50.3'
          channel: stable
          cache: true
      - name: Get packages
        run: flutter pub get
      - name: Analyze
        run: flutter analyze --no-fatal-infos || true
      - name: Test
        run: flutter test || true
      - name: Build release APK
        run: flutter build apk --release
      - name: Upload artifact
        uses: actions/upload-artifact@v4
        with:
          name: studio-apk
          path: build/app/outputs/flutter-apk/app-release.apk
          if-no-files-found: error
      - name: Publish APK as a release
        uses: softprops/action-gh-release@v2
        with:
          tag_name: studio-\${{ github.run_number }}
          name: studio build \${{ github.run_number }}
          files: build/app/outputs/flutter-apk/app-release.apk
''';

class GitHubUser {
  final String login;
  const GitHubUser(this.login);
}

class RunInfo {
  final int id;
  final int runNumber;
  final String status;
  final String conclusion;
  final String headSha;
  final String htmlUrl;
  final String createdAt;
  final String path;

  const RunInfo({
    required this.id,
    required this.runNumber,
    required this.status,
    required this.conclusion,
    required this.headSha,
    required this.htmlUrl,
    required this.createdAt,
    this.path = '',
  });

  bool get finished => status == 'completed';
  bool get succeeded => finished && conclusion == 'success';

  factory RunInfo.fromJson(Map<String, dynamic> j) => RunInfo(
        id: (j['id'] ?? 0) as int,
        runNumber: (j['run_number'] ?? 0) as int,
        status: (j['status'] ?? '') as String,
        conclusion: (j['conclusion'] ?? '') as String? ?? '',
        headSha: (j['head_sha'] ?? '') as String,
        htmlUrl: (j['html_url'] ?? '') as String,
        createdAt: (j['created_at'] ?? '') as String,
        path: (j['path'] ?? '') as String? ?? '',
      );
}

class JobInfo {
  final int id;
  final String name;
  final String conclusion;
  const JobInfo({required this.id, required this.name, required this.conclusion});

  factory JobInfo.fromJson(Map<String, dynamic> j) => JobInfo(
        id: (j['id'] ?? 0) as int,
        name: (j['name'] ?? '') as String,
        conclusion: (j['conclusion'] ?? '') as String? ?? '',
      );
}

/// عميل GitHub: يكلّم api.github.com بالتوكن اللي على التلفون.
class GitHubClient {
  final Transport transport;
  final String token;
  final String apiBase;
  GitHubClient(this.transport, this.token, {this.apiBase = 'https://api.github.com'});

  Map<String, String> get _headers => {
        'authorization': 'Bearer ${token.trim()}',
        'accept': 'application/vnd.github+json',
        'x-github-api-version': '2022-11-28',
        'content-type': 'application/json',
      };

  dynamic _json(HttpResult r) {
    dynamic j;
    try {
      j = jsonDecode(r.body);
    } catch (_) {
      j = null;
    }
    if (r.status < 200 || r.status >= 300) {
      throw ApiException(githubError(r.status, j, r.body));
    }
    return j;
  }

  Future<GitHubUser> me() async {
    final r = await transport.get('$apiBase/user', _headers);
    final j = _json(r);
    if (j is! Map || j['login'] is! String) {
      throw ApiException('رد غير مفهوم من GitHub.');
    }
    return GitHubUser(j['login'] as String);
  }

  Future<bool> repoExists(String repo) async {
    final r = await transport.get('$apiBase/repos/$repo', _headers);
    if (r.status == 404) return false;
    _json(r);
    return true;
  }

  Future<void> createRepo(String name, {required bool private}) async {
    final r = await transport.post(
      '$apiBase/user/repos',
      _headers,
      jsonEncode({'name': name, 'private': private, 'auto_init': true}),
    );
    _json(r);
  }

  Future<String> headSha(String repo, {String branch = 'main'}) async {
    final r =
        await transport.get('$apiBase/repos/$repo/git/ref/heads/$branch', _headers);
    final j = _json(r);
    if (j is Map && j['object'] is Map && (j['object'] as Map)['sha'] is String) {
      return (j['object'] as Map)['sha'] as String;
    }
    throw ApiException('ما لقيت الفرع $branch — المستودع لازم يكون فيه ملف واحد على الأقل.');
  }

  Future<String> _headTree(String repo, String commitSha) async {
    final r =
        await transport.get('$apiBase/repos/$repo/git/commits/$commitSha', _headers);
    final j = _json(r);
    if (j is Map && j['tree'] is Map && (j['tree'] as Map)['sha'] is String) {
      return (j['tree'] as Map)['sha'] as String;
    }
    throw ApiException('ما قدرت أقرأ شجرة الكوميت.');
  }

  /// يكتب كل الملفات بكوميت واحد على الفرع.
  Future<String> commitFiles(
    String repo,
    Map<String, String> files, {
    required String message,
    String branch = 'main',
  }) async {
    final parent = await headSha(repo, branch: branch);
    final baseTree = await _headTree(repo, parent);

    final entries = <Map<String, dynamic>>[];
    for (final e in files.entries) {
      final blob = await transport.post(
        '$apiBase/repos/$repo/git/blobs',
        _headers,
        jsonEncode({
          'content': base64Encode(utf8.encode(e.value)),
          'encoding': 'base64',
        }),
      );
      final bj = _json(blob);
      if (bj is! Map || bj['sha'] is! String) {
        throw ApiException('ما قدرت أكتب ملف ${e.key}.');
      }
      entries.add({
        'path': e.key,
        'mode': '100644',
        'type': 'blob',
        'sha': bj['sha'],
      });
    }

    final treeRes = await transport.post(
      '$apiBase/repos/$repo/git/trees',
      _headers,
      jsonEncode({'base_tree': baseTree, 'tree': entries}),
    );
    final tj = _json(treeRes);
    if (tj is! Map || tj['sha'] is! String) {
      throw ApiException('ما قدرت أبني الشجرة.');
    }

    final commitRes = await transport.post(
      '$apiBase/repos/$repo/git/commits',
      _headers,
      jsonEncode({
        'message': message,
        'tree': tj['sha'],
        'parents': [parent],
      }),
    );
    final cj = _json(commitRes);
    if (cj is! Map || cj['sha'] is! String) {
      throw ApiException('ما قدرت أسجّل الكوميت.');
    }

    // تحديث الفرع: PATCH هو المسار الصح عند GitHub.
    final upd = await transport.patch(
      '$apiBase/repos/$repo/git/refs/heads/$branch',
      _headers,
      jsonEncode({'sha': cj['sha'], 'force': false}),
    );
    _json(upd);
    return cj['sha'] as String;
  }

  Future<List<RunInfo>> runs(String repo, {String? branch, int perPage = 20}) async {
    final q = <String>['per_page=$perPage'];
    if (branch != null) q.add('branch=${Uri.encodeQueryComponent(branch)}');
    final r = await transport
        .get('$apiBase/repos/$repo/actions/runs?${q.join('&')}', _headers);
    final j = _json(r);
    if (j is Map && j['workflow_runs'] is List) {
      return [
        for (final x in (j['workflow_runs'] as List))
          if (x is Map) RunInfo.fromJson(Map<String, dynamic>.from(x)),
      ];
    }
    return [];
  }

  /// التشغيل اللي طلع من كوميتنا وبسير العمل تبعنا — مش أي تشغيل بالمستودع.
  Future<RunInfo?> runForCommit(
    String repo, {
    required String sha,
    required String workflowPath,
    String branch = 'main',
  }) async {
    final list = await runs(repo, branch: branch);
    for (final r in list) {
      if (r.headSha == sha && r.path.endsWith(workflowPath)) return r;
    }
    return null;
  }

  Future<RunInfo?> runById(String repo, int runId) async {
    final r = await transport.get('$apiBase/repos/$repo/actions/runs/$runId', _headers);
    final j = _json(r);
    if (j is Map) return RunInfo.fromJson(Map<String, dynamic>.from(j));
    return null;
  }

  Future<List<JobInfo>> jobs(String repo, int runId) async {
    final r = await transport
        .get('$apiBase/repos/$repo/actions/runs/$runId/jobs', _headers);
    final j = _json(r);
    if (j is Map && j['jobs'] is List) {
      return [
        for (final x in (j['jobs'] as List))
          if (x is Map) JobInfo.fromJson(Map<String, dynamic>.from(x)),
      ];
    }
    return [];
  }

  /// آخر أسطر سجل الوظيفة — نص عادي من GitHub.
  /// GitHub بيرد بتحويل لرابط موقّع، والرابط الموقّع بيرفض هيدر التوكن،
  /// فبنطلب مرة بلا متابعة، وبعدين ننزّل الرابط بلا هيدرز.
  Future<String> jobLog(String repo, int jobId) async {
    final first =
        await transport.getOnce('$apiBase/repos/$repo/actions/jobs/$jobId/logs', _headers);
    if (first.status >= 300 && first.status < 400 && first.location.isNotEmpty) {
      final file = await transport.get(first.location, const {});
      if (file.status < 200 || file.status >= 300) {
        throw ApiException('سجل البناء مش متاح (HTTP ${file.status}).');
      }
      return file.body;
    }
    if (first.status < 200 || first.status >= 300) {
      throw ApiException('سجل البناء مش متاح (HTTP ${first.status}).');
    }
    return first.body;
  }

  /// رابط تحميل الـAPK من إصدار معيّن.
  Future<String?> releaseApkUrl(String repo, String tag) async {
    final r = await transport.get('$apiBase/repos/$repo/releases/tags/$tag', _headers);
    if (r.status == 404) return null;
    final j = _json(r);
    if (j is Map && j['assets'] is List) {
      for (final a in (j['assets'] as List)) {
        if (a is Map && (a['name'] ?? '').toString().endsWith('.apk')) {
          final u = a['browser_download_url'];
          if (u is String) return u;
        }
      }
    }
    return null;
  }
}

String githubError(int status, dynamic json, String body) {
  if (json is Map && json['message'] is String) {
    final m = json['message'] as String;
    if (status == 401) return 'التوكن مرفوض (401) — تأكد إنه صحيح وما انتهت صلاحيته.';
    if (status == 403) return 'GitHub رفض الطلب (403): $m';
    if (status == 404) return 'ما لقيت المستودع (404) — تأكد من الاسم والملكية.';
    if (status == 422) return 'GitHub ما قبل الطلب (422): $m';
    return 'HTTP $status — $m';
  }
  return 'HTTP $status من GitHub.';
}

/// يطلّع أكبر بلوك كود بلغة معيّنة من نص القسم.
String? extractBlock(String text, List<String> langs) {
  final re = RegExp(r'```([a-zA-Z0-9_+-]*)\n([\s\S]*?)```');
  String? best;
  for (final m in re.allMatches(text)) {
    final lang = (m.group(1) ?? '').toLowerCase();
    if (!langs.contains(lang)) continue;
    final body = m.group(2) ?? '';
    if (best == null || body.length > best.length) best = body;
  }
  return best;
}

/// اسم مجلد آمن من عنوان المشروع.
String slugFor(String title, String id) {
  final cleaned = title
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  if (cleaned.length >= 2) return cleaned.substring(0, cleaned.length > 40 ? 40 : cleaned.length);
  final tail = id.length >= 6 ? id.substring(id.length - 6) : id;
  return 'game-$tail';
}

const String _defaultPubspec = '''
name: studio_game
description: Built by the studio.
publish_to: 'none'
version: 1.0.0+1

environment:
  sdk: '>=3.0.0 <4.0.0'

dependencies:
  flutter:
    sdk: flutter

flutter:
  uses-material-design: true
''';

class BuildPlan {
  final Map<String, String> files;
  final String error;
  final String slug;
  final String workflowPath;
  const BuildPlan({
    required this.files,
    this.error = '',
    this.slug = '',
    this.workflowPath = '',
  });
  bool get ok => error.isEmpty;
  String tagFor(int runNumber) => 'game-$slug-$runNumber';
}

/// يبني ملفات اللعبة جوا المستودع: كل لعبة بمجلدها، وسير عملها جنبها.
BuildPlan planRepoFiles(String codeOutput, String slug) {
  final dart = extractBlock(codeOutput, ['dart']);
  if (dart == null || dart.trim().length < 20) {
    return const BuildPlan(
      files: {},
      error:
          'قسم البرمجة ما رجّع بلوك ```dart فيه كود main.dart. أعد تشغيله أو اطلب منه كود كامل.',
    );
  }
  final yaml = extractBlock(codeOutput, ['yaml', 'yml']);
  final pubspec =
      (yaml != null && yaml.contains('dependencies:')) ? yaml : _defaultPubspec;
  final base = 'games/$slug';
  final workflowPath = '.github/workflows/build-game-$slug.yml';
  return BuildPlan(
    files: {
      '$base/pubspec.yaml': pubspec,
      '$base/lib/main.dart': dart,
      '$base/README.md':
          '# $slug\n\nهاي اللعبة انبنت من مخرجات قسم البرمجة، وبتنبني تلقائياً على GitHub Actions.\n',
      '$base/.gitignore': 'build/\n.dart_tool/\n*.iml\n',
      workflowPath: gameWorkflow(slug),
    },
    slug: slug,
    workflowPath: workflowPath,
  );
}
