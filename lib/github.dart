import 'dart:convert';

import 'flagship.dart';
import 'l10n.dart';
import 'model.dart';
import 'net.dart';
import 'stubs.dart' show fixDeprecatedApis;

/// سير عمل اللعبة: بيتحط لمستودع المشروع، وبيبني المجلد اللي فيه اللعبة.
/// النسخة العامة من المستودع بتخلي دقائق Actions مجانية بلا حد.
/// سكربت يربط توقيع الإصدار بمفتاح الاستوديو داخل مشروع مولّد.
/// يعمل على Kotlin DSL أو Groovy حسب ما ينشئه `flutter create`.
const String applySigningScript = r"""
import pathlib
import re

KTS_PROPS = (
    "import java.util.Properties\n"
    "import java.io.FileInputStream\n"
    "val keystoreProperties = Properties()\n"
    "val keystorePropertiesFile = rootProject.file(\"key.properties\")\n"
    "if (keystorePropertiesFile.exists()) {\n"
    "    keystoreProperties.load(FileInputStream(keystorePropertiesFile))\n"
    "}\n"
)

KTS_BLOCK = (
    "signingConfigs {\n"
    "        create(\"release\") {\n"
    "            keyAlias = keystoreProperties[\"keyAlias\"] as String?\n"
    "            keyPassword = keystoreProperties[\"keyPassword\"] as String?\n"
    "            storeFile = keystoreProperties[\"storeFile\"]?.let { file(it) }\n"
    "            storePassword = keystoreProperties[\"storePassword\"] as String?\n"
    "        }\n"
    "    }\n    "
)

GROOVY_BLOCK = (
    "signingConfigs {\n"
    "        release {\n"
    "            keyAlias keystoreProperties['keyAlias']\n"
    "            keyPassword keystoreProperties['keyPassword']\n"
    "            storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null\n"
    "            storePassword keystoreProperties['storePassword']\n"
    "        }\n"
    "    }\n    "
)

for name, is_kts in (('android/app/build.gradle.kts', True), ('android/app/build.gradle', False)):
    f = pathlib.Path(name)
    if not f.exists():
        continue
    t = f.read_text()
    if 'key.properties' in t:
        print('already configured:', name)
        continue
    if is_kts:
        t = KTS_PROPS + t
        t = t.replace('signingConfigs.getByName("debug")', 'signingConfigs.getByName("release")')
        t = re.sub(r'(android \{)', lambda m: m.group(1) + '\n    ' + KTS_BLOCK, t, count=1)
    else:
        t = "def keystoreProperties = new Properties()\n" \
            "def keystorePropertiesFile = rootProject.file('key.properties')\n" \
            "if (keystorePropertiesFile.exists()) { keystoreProperties.load(new FileInputStream(keystorePropertiesFile)) }\n" + t
        t = t.replace('signingConfigs.getByName("debug")', 'signingConfigs.getByName("release")')
        t = re.sub(r'(android \{)', lambda m: m.group(1) + '\n    ' + GROOVY_BLOCK, t, count=1)
    f.write_text(t)
    print('patched', name)
""";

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
  analyze:
    runs-on: ubuntu-latest
    timeout-minutes: 15
    defaults:
      run:
        working-directory: games/$slug
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.50.3'
          channel: stable
          cache: true
      - name: Get packages
        run: flutter pub get
      - name: Analyze before building
        run: dart analyze --no-fatal-warnings lib
      - name: Template checks before building
        run: |
          if [ -f test/flagship_test.dart ]; then
            flutter test test/flagship_test.dart
          else
            echo "no template checks in this project"
          fi

  build:
    needs: analyze
    runs-on: ubuntu-latest
    timeout-minutes: 25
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
            cp lib/main.dart /tmp/main.dart.bak
            PKG=\$(python3 -c "import json;print(json.load(open('tool/identity.json'))['projectName'])" 2>/dev/null || echo game)
            flutter create --platforms=android --project-name "\$PKG" .
            cp /tmp/main.dart.bak lib/main.dart
          fi
      - name: Apply this project's own Android identity
        run: python3 tool/identity.py
      - name: Get packages
        run: flutter pub get
      - name: Sign with the Studio release key
        id: signing
        env:
          STORE_PASSWORD: \${{ secrets.SIGNING_STORE_PASSWORD }}
          KEY_PASSWORD: \${{ secrets.SIGNING_KEY_PASSWORD }}
        run: |
          set -euo pipefail
          KS="../../signing/upload-keystore.jks.b64"
          if [ -z "\$STORE_PASSWORD" ] || [ -z "\$KEY_PASSWORD" ] || [ ! -s "\$KS" ]; then
            echo "present=false" >> "\$GITHUB_OUTPUT"
            echo "::warning::No signing secrets in this repository — this build is signed with the debug key and cannot be published to Play. Add SIGNING_STORE_PASSWORD and SIGNING_KEY_PASSWORD to this repository secrets."
            exit 0
          fi
          base64 -d "\$KS" > "\$RUNNER_TEMP/upload.jks"
          test -s "\$RUNNER_TEMP/upload.jks"
          cat > android/key.properties <<EOF
          storeFile=\$RUNNER_TEMP/upload.jks
          storePassword=\$STORE_PASSWORD
          keyPassword=\$KEY_PASSWORD
          keyAlias=galaxygaming-upload
          EOF
          chmod 600 android/key.properties
          python3 tool/apply_signing.py
          echo "present=true" >> "\$GITHUB_OUTPUT"
          echo "Release signing configured."
      - name: Build release APK
        run: flutter build apk --release --build-number \${{ github.run_number }}
      - name: Build release AAB
        run: flutter build appbundle --release --build-number \${{ github.run_number }}
      - name: Upload artifact
        uses: actions/upload-artifact@v4
        with:
          name: $slug-apk
          path: |
            games/$slug/build/app/outputs/flutter-apk/app-release.apk
            games/$slug/build/app/outputs/bundle/release/app-release.aab
          if-no-files-found: error
      - name: Verify the APK carries this project's identity
        run: |
          EXPECTED=\$(python3 -c "import json;print(json.load(open('tool/identity.json'))['appId'])" 2>/dev/null || echo '')
          if [ -z "\$EXPECTED" ]; then
            echo "identity: no identity.json — nothing to verify"
            exit 0
          fi
          APK=build/app/outputs/flutter-apk/app-release.apk
          FOUND=""
          AAPT=\$(ls "\$ANDROID_HOME"/build-tools/*/aapt2 2>/dev/null | sort -V | tail -1)
          if [ -n "\$AAPT" ] && [ -f "\$APK" ]; then
            FOUND=\$("\$AAPT" dump badging "\$APK" 2>/dev/null | sed -n "s/^package: name='\\([^']*\\)'.*/\\1/p" | head -1)
            [ -n "\$FOUND" ] && echo "identity: read from the built APK"
          fi
          if [ -z "\$FOUND" ]; then
            FOUND=\$(grep -rho 'package="[^"]*"' build/app/intermediates/merged_manifest*/release/*/AndroidManifest.xml 2>/dev/null | head -1 | sed 's/package="//;s/"//')
            [ -n "\$FOUND" ] && echo "identity: read from the merged manifest"
          fi
          echo "identity expected=\$EXPECTED found=\$FOUND"
          if [ -z "\$FOUND" ]; then
            echo "::error::could not read the built identity from the APK or the merged manifest — refusing to publish an unverified build"
            exit 1
          fi
          if [ "\$FOUND" != "\$EXPECTED" ]; then
            echo "::error::APK identity is \$FOUND, expected \$EXPECTED"
            exit 1
          fi
      - name: Name the artifacts after this project
        run: |
          NAME=\$(python3 -c "import json,re;s=json.load(open('tool/identity.json'))['slug'];print(re.sub(r'[^a-z0-9._-]','',s.lower()))" 2>/dev/null || echo '')
          if [ -z "\$NAME" ]; then
            echo "::error::identity.json has no usable slug — refusing to name an artifact with an empty name"
            exit 1
          fi
          cp build/app/outputs/flutter-apk/app-release.apk "build/app/outputs/flutter-apk/\$NAME-\${{ github.run_number }}.apk"
          cp build/app/outputs/bundle/release/app-release.aab "build/app/outputs/bundle/release/\$NAME-\${{ github.run_number }}.aab"
      - name: Build web for screenshots
        run: |
          if [ ! -d web ]; then
            cp lib/main.dart /tmp/main.dart.web.bak
            PKG=\$(python3 -c "import json;print(json.load(open('tool/identity.json'))['projectName'])" 2>/dev/null || echo game)
            flutter create --platforms=web --project-name "\$PKG" .
            cp /tmp/main.dart.web.bak lib/main.dart
          fi
          flutter build web --release
      - name: Capture real screenshots from the running app
        run: |
          mkdir -p screenshots
          python3 -m http.server 8080 --directory build/web > /tmp/http.log 2>&1 &
          sleep 2
          npm init -y > /dev/null 2>&1
          npm i --no-save puppeteer-core@23 > /dev/null 2>&1
          node tool/screenshot.mjs http://localhost:8080 screenshots
      - name: Keep the screenshots with the project
        run: |
          git config user.name "studio-bot"
          git config user.email "studio-bot@users.noreply.github.com"
          git add screenshots
          git commit -m "screenshots: run \${{ github.run_number }}" || echo "no screenshot changes"
          git push || echo "screenshots not pushed"
      - name: Remove signing material
        if: always()
        run: rm -f android/key.properties

      - name: Package the source
        run: |
          zip -r "\$RUNNER_TEMP/$slug-source.zip" . -x 'build/*' '.dart_tool/*' '.git/*' 'android/key.properties' 'key.properties' '*.jks' '*.keystore'
      - name: Publish APK, AAB, source and Play pack as a release
        uses: softprops/action-gh-release@v2
        with:
          tag_name: game-$slug-\${{ github.run_number }}
          name: game-$slug-\${{ github.run_number }}
          files: |
            games/$slug/build/app/outputs/flutter-apk/$slug-\${{ github.run_number }}.apk
            games/$slug/build/app/outputs/bundle/release/$slug-\${{ github.run_number }}.aab
            games/$slug/screenshots/*.png
            \${{ runner.temp }}/$slug-source.zip

  pages:
    needs: build
    runs-on: ubuntu-latest
    continue-on-error: true
    permissions:
      pages: write
      id-token: write
    environment:
      name: github-pages
      url: \${{ steps.deployment.outputs.page_url }}
    steps:
      - uses: actions/checkout@v4
      - uses: actions/configure-pages@v5
      - uses: actions/upload-pages-artifact@v3
        with:
          path: privacy
      - id: deployment
        uses: actions/deploy-pages@v4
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

/// اختيار تشغيل أُرسل يدويًا: من سير عمل هذا المشروع وحده، ولم يكن
/// موجودًا قبل الإرسال (أو على كوميتنا) — لا أول تشغيل في المستودع
/// أيًّا كان مشروعه.
RunInfo? selectDispatchedRun(
  List<RunInfo> runs, {
  required String workflowPath,
  required Set<int> knownIds,
  required String sha,
}) {
  for (final r in runs) {
    if (!r.path.endsWith(workflowPath)) continue;
    if (!knownIds.contains(r.id) || r.headSha == sha) return r;
  }
  return null;
}

/// نتيجة التحقق من مستودع العمل: الاسم الذي ستُكتب عليه المشاريع فعلًا،
/// وتنبيه يُعرض على الشاشة إذا اضطررنا لاستعمال اسم غير المكتوب.
class WorkRepoCheck {
  const WorkRepoCheck(this.repo, {this.notice = ''});
  final String repo;
  final String notice;
  bool get changed => notice.isNotEmpty;
}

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
      throw ApiException(tr('ردٌّ غير مفهوم من GitHub.'));
    }
    return GitHubUser(j['login'] as String);
  }

  Future<bool> repoExists(String repo) async {
    final r = await transport.get('$apiBase/repos/$repo', _headers);
    if (r.status == 404) return false;
    _json(r);
    return true;
  }

  /// يتأكد إن مستودع العمل موجود وخاص. وإن لم يكن موجودًا ينشئه خاصًّا.
  /// بيرمي استثناء واضح إذا ما قدر — ما في كتابة صامتة على المستودع العام.
  Future<void> ensurePrivateRepo(String repo) async {
    await resolveWorkRepo(repo);
  }

  /// يتحقق من مستودع العمل قبل أي كتابة، ويرجّع الاسم الذي ستُكتب عليه فعلًا:
  /// موجود وخاص → نكتب عليه. غير موجود → نجرّب الاسم المشتق الصحيح
  /// (مستودعك الخاص الفعلي)، وإلا ننشئه، وإلا نرمي رسالة تقول السبب والاسم الصحيح.
  /// [fallback] هو الاسم المشتق من المستودع العام.
  Future<WorkRepoCheck> resolveWorkRepo(String configured,
      {String fallback = ''}) async {
    final repo = configured.trim();
    if (!repo.contains('/')) {
      throw ApiException(tr('اسم مستودع العمل غير صالح: $repo'));
    }
    final alt = fallback.trim();
    final hasAlt = alt.isNotEmpty && alt != repo;
    final r = await transport.get('$apiBase/repos/$repo', _headers);
    if (r.status == 200) {
      final j = _json(r);
      if (j is Map && j['private'] == false) {
        throw ApiException(
            tr('المستودع $repo موجود لكنه عام. لا أكتب مشاريعك في مستودع عام — ' 'غيّره إلى خاص أو احذفه، فينشئ التطبيق واحدًا خاصًّا.'));
      }
      return WorkRepoCheck(repo);
    }
    if (r.status == 403) {
      throw ApiException(hasAlt
          ? tr('GitHub ردّ بـ403 على مستودع العمل $repo. التوكن لا يملك وصولًا إليه — أعطه صلاحية Administration: Read and write وContents، أو صحّح الاسم في «المفاتيح» إلى $alt.')
          : tr('GitHub ردّ بـ403 على مستودع العمل $repo. التوكن لا يملك وصولًا إليه — أعطه صلاحية Administration: Read and write وContents ثم أعد المحاولة.'));
    }
    if (r.status != 404) {
      throw ApiException(tr('تعذّر التحقّق من مستودع العمل $repo (HTTP ${r.status}). تحقّق من الشبكة ومن التوكن ثم أعد المحاولة.'));
    }
    // غير موجود: الاسم المشتق غالبًا هو الصحيح، وهو المستودع الخاص الفعلي.
    if (hasAlt) {
      final a = await transport.get('$apiBase/repos/$alt', _headers);
      if (a.status == 200) {
        final j = _json(a);
        if (j is Map && j['private'] == true) {
          return WorkRepoCheck(alt,
              notice: tr('المستودع $repo غير موجود على GitHub. ' 'كتبت على $alt، وهو مستودع عملك الخاص الفعلي. ' 'صحّح الاسم في «المفاتيح» ليتوقف هذا التنبيه.'));
        }
      }
    }
    final name = repo.split('/').last;
    final created = await transport.post('$apiBase/user/repos', _headers,
        jsonEncode({'name': name, 'private': true, 'auto_init': true}));
    if (created.status < 200 || created.status >= 300) {
      throw ApiException(hasAlt
          ? tr('مستودع العمل $repo غير موجود على GitHub، وتعذّر إنشاءه (HTTP ${created.status}). التوكن يحتاج صلاحية إنشاء المستودعات (Administration: Read and write)، أو أنشئ المستودع فارغًا مع README من المتصفح ثم أعد المحاولة. الاسم الصحيح لمستودعك هو $alt.')
          : tr('مستودع العمل $repo غير موجود على GitHub، وتعذّر إنشاءه (HTTP ${created.status}). التوكن يحتاج صلاحية إنشاء المستودعات (Administration: Read and write)، أو أنشئ المستودع فارغًا مع README من المتصفح ثم أعد المحاولة.'));
    }
    return WorkRepoCheck(repo);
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
    throw ApiException(tr('لم أجد الفرع $branch — يجب أن يحتوي المستودع على ملف واحد على الأقل.'));
  }

  /// كل المسارات تحت [prefix] في شجرة الكوميت.
  Future<List<String>> _pathsUnder(
      String repo, String treeSha, String prefix) async {
    final r = await transport.get(
        '$apiBase/repos/$repo/git/trees/$treeSha?recursive=1', _headers);
    final j = _json(r);
    if (j is Map && j['truncated'] == true) {
      throw ApiException(tr(
          'شجرة المستودع أكبر من أن تُقرأ كاملة، فلا أستطيع تنظيف ملفات التشغيل السابق بأمان.'));
    }
    if (j is! Map || j['tree'] is! List) return const [];
    final out = <String>[];
    for (final t in (j['tree'] as List)) {
      if (t is Map && t['type'] == 'blob' && t['path'] is String) {
        final path = t['path'] as String;
        if (path.startsWith(prefix)) out.add(path);
      }
    }
    return out;
  }

  Future<String> _headTree(String repo, String commitSha) async {
    final r =
        await transport.get('$apiBase/repos/$repo/git/commits/$commitSha', _headers);
    final j = _json(r);
    if (j is Map && j['tree'] is Map && (j['tree'] as Map)['sha'] is String) {
      return (j['tree'] as Map)['sha'] as String;
    }
    throw ApiException(tr('تعذّر قراءة شجرة الكوميت.'));
  }

  /// يكتب كل الملفات بكوميت واحد على الفرع.
  Future<String> commitFiles(
    String repo,
    Map<String, String> files, {
    required String message,
    String branch = 'main',
    /// مجلد يُنظَّف قبل الكتابة: كل ملف تحته وليس في [files] يُحذف.
    /// حتى لا يفشل بناء اليوم بسبب ملفات كتبها تشغيل الأمس.
    String pruneUnder = '',
  }) async {
    // مستودع جديد فارغ ما عنده ولا كوميت: ننشئ أول كوميت وفرع باسم main.
    String? parent;
    String? baseTree;
    try {
      parent = await headSha(repo, branch: branch);
      baseTree = await _headTree(repo, parent);
    } on ApiException catch (e) {
      // 404 وحده يعني مستودعًا فارغًا بلا فرع. أي خطأ آخر (403، شبكة)
      // يُرفع كما هو، لا يُبتلع كأنه مستودع فارغ فتُكتب فوقه ملفات.
      if (!e.message.contains('404')) rethrow;
      parent = null;
      baseTree = null;
    }

    if (parent == null && files.isNotEmpty) {
      // مستودع فارغ تمامًا: أول ملف بينكتب بContents API وبينشئ أول كوميت،
      // وبعدها مسار git العادي بيشتغل على باقي الملفات.
      final first = files.entries.first;
      final put = await transport.put(
        '$apiBase/repos/$repo/contents/${first.key}',
        _headers,
        jsonEncode({
          'message': message,
          'content': base64Encode(utf8.encode(first.value)),
          'branch': branch,
        }),
      );
      _json(put);
      if (files.length == 1) {
        final shaNow = await headSha(repo, branch: branch);
        return shaNow;
      }
      return commitFiles(repo, {for (final e in files.entries.skip(1)) e.key: e.value},
          message: message, branch: branch, pruneUnder: pruneUnder);
    }

    final entries = <Map<String, dynamic>>[];
    // تنظيف أولًا: ملفات التشغيل السابق تحت المجلد تُمحى من الشجرة.
    if (pruneUnder.isNotEmpty && baseTree != null) {
      final stale = await _pathsUnder(repo, baseTree, pruneUnder);
      for (final path in stale) {
        if (files.containsKey(path)) continue;
        entries.add({
          'path': path,
          'mode': '100644',
          'type': 'blob',
          'sha': null,
        });
      }
    }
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
        throw ApiException(tr('تعذّر كتابة الملف ${e.key}.'));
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
      jsonEncode({
        if (baseTree != null) 'base_tree': baseTree,
        'tree': entries,
      }),
    );
    final tj = _json(treeRes);
    if (tj is! Map || tj['sha'] is! String) {
      throw ApiException(tr('تعذّر بناء الشجرة.'));
    }
    // لا كوميت فارغ: لو الشجرة مطابقة لشجرة الفرع فما في شيء يتغيّر،
    // والكوميت الفارغ لا يشغّل سير العمل (مقيَّد بـpaths) فينتظر المستخدم عبثًا.
    if (parent != null && baseTree != null && tj['sha'] == baseTree) {
      return parent;
    }

    final commitRes = await transport.post(
      '$apiBase/repos/$repo/git/commits',
      _headers,
      jsonEncode({
        'message': message,
        'tree': tj['sha'],
        if (parent != null) 'parents': [parent],
      }),
    );
    final cj = _json(commitRes);
    if (cj is! Map || cj['sha'] is! String) {
      throw ApiException(tr('تعذّر تسجيل الكوميت.'));
    }

    if (parent == null) {
      // ما في فرع بعد: ننشئه على الكوميت الجديد.
      final created = await transport.post(
        '$apiBase/repos/$repo/git/refs',
        _headers,
        jsonEncode({'ref': 'refs/heads/$branch', 'sha': cj['sha']}),
      );
      _json(created);
      return cj['sha'] as String;
    }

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

  /// التشغيل اللي طلع من كوميتنا وبسير العمل الخاص بنا، لا أي تشغيل في المستودع.
  /// تشغيل سير العمل يدويًّا. لازم حين لا يولّد الكوميت تشغيلًا تلقائيًّا:
  /// سير العمل مقيَّد بـpaths، فكوميت بلا تغيير في مجلد المشروع لا يشغّله.
  Future<void> dispatchWorkflow(String repo, String workflowFile,
      {String ref = 'main'}) async {
    final r = await transport.post(
        '$apiBase/repos/$repo/actions/workflows/$workflowFile/dispatches',
        _headers,
        jsonEncode({'ref': ref}));
    if (r.status != 204 && (r.status < 200 || r.status >= 300)) {
      throw ApiException(
          tr('تعذّر تشغيل سير العمل $workflowFile يدويًّا (HTTP ${r.status}).'));
    }
  }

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
        throw ApiException(tr('سجل البناء غير متاح (HTTP ${file.status}).'));
      }
      return file.body;
    }
    if (first.status < 200 || first.status >= 300) {
      throw ApiException(tr('سجل البناء غير متاح (HTTP ${first.status}).'));
    }
    return first.body;
  }

  /// مشاريع محفوظة بالمستودع: كل ملف projects/*.json.
  Future<List<String>> listProjectFiles(String repo) async {
    final r = await transport
        .get('$apiBase/repos/$repo/contents/projects', _headers);
    if (r.status < 200 || r.status >= 300) return const [];
    final j = _json(r);
    if (j is! List) return const [];
    return [
      for (final f in j)
        if (f is Map && (f['name'] ?? '').toString().endsWith('.json'))
          (f['path'] ?? '').toString()
    ];
  }

  /// محتوى ملف من المستودع كنص.
  Future<String?> fileText(String repo, String path) async {
    final r = await transport.get('$apiBase/repos/$repo/contents/$path', _headers);
    if (r.status < 200 || r.status >= 300) return null;
    final j = _json(r);
    if (j is Map && j['content'] is String) {
      final raw = (j['content'] as String).replaceAll(RegExp(r'\s'), '');
      try {
        return utf8.decode(base64Decode(raw));
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// لقطات الشاشة اللي سير العمل يحفظها مع المشروع نفسه: games/<slug>/screenshots.
  /// هذه صور حقيقية من النسخة المبنية، لا رسم يدوي.
  Future<List<String>> shotPaths(String repo, String slug) async {
    final r = await transport.get(
        '$apiBase/repos/$repo/contents/games/$slug/screenshots', _headers);
    if (r.status < 200 || r.status >= 300) return const [];
    final j = _json(r);
    if (j is! List) return const [];
    final out = [
      for (final f in j)
        if (f is Map &&
            (f['name'] ?? '').toString().toLowerCase().endsWith('.png'))
          (f['path'] ?? '').toString()
    ]..sort();
    return out;
  }

  /// صورة واحدة من المستودع، جاهزة للانبعاث مع الطلب.
  /// Contents API بيرجّع المحتوى base64 للملفات الصغيرة (صور الشاشة عادة أقل من ميغا).
  Future<MediaPart?> shotMedia(String repo, String path) async {
    final r = await transport.get('$apiBase/repos/$repo/contents/$path', _headers);
    if (r.status < 200 || r.status >= 300) return null;
    final j = _json(r);
    if (j is Map && j['content'] is String) {
      final raw = (j['content'] as String).replaceAll(RegExp(r'\s'), '');
      if (raw.isEmpty) return null;
      final name = path.split('/').last;
      return MediaPart('image/png', raw, name);
    }
    return null;
  }

  /// كل ملفات الإصدار: الاسم ← رابط التحميل.
  Future<Map<String, String>> releaseAssets(String repo, String tag) async {
    final r = await transport
        .get('$apiBase/repos/$repo/releases/tags/$tag', _headers);
    if (r.status < 200 || r.status >= 300) return {};
    final j = _json(r);
    final out = <String, String>{};
    if (j is Map && j['assets'] is List) {
      for (final a in (j['assets'] as List)) {
        if (a is Map) {
          final name = (a['name'] ?? '').toString();
          final url = (a['browser_download_url'] ?? '').toString();
          if (name.isNotEmpty && url.isNotEmpty) out[name] = url;
        }
      }
    }
    return out;
  }

  /// ملفات الإصدار مع أحجامها بالبايت — بوابة البناء تحتاج الحجم لا الاسم.
  Future<Map<String, int>> releaseAssetsWithSize(String repo, String tag) async {
    final r = await transport
        .get('$apiBase/repos/$repo/releases/tags/$tag', _headers);
    if (r.status < 200 || r.status >= 300) return {};
    final j = _json(r);
    final out = <String, int>{};
    if (j is Map && j['assets'] is List) {
      for (final a in (j['assets'] as List)) {
        if (a is Map) {
          final name = (a['name'] ?? '').toString();
          final size = (a['size'] is num) ? (a['size'] as num).toInt() : 0;
          if (name.isNotEmpty) out[name] = size;
        }
      }
    }
    return out;
  }

  /// آخر بناء منشور لهذا المشروع — قراءة فقط، بلا إعادة تشغيل ولا بناء.
  ///
  /// يقرأ الإصدارات اللي وسمها game-<المفتاح>-<رقم> وياخذ أعلى رقم، ويقرأ
  /// ملفاتها. بيشتغل على الإصدارات القديمة كمان، لأن الـAPK بينختار بامتداده.
  Future<LastBuild?> latestBuild(String repo, String slug) async {
    if (slug.isEmpty) return null;
    final r = await transport
        .get('$apiBase/repos/$repo/releases?per_page=50', _headers);
    if (r.status < 200 || r.status >= 300) return null;
    final list = _json(r);
    if (list is! List) return null;
    final prefix = 'game-$slug-';
    LastBuild? best;
    for (final raw in list) {
      if (raw is! Map) continue;
      final tag = (raw['tag_name'] ?? '').toString();
      if (!tag.startsWith(prefix)) continue;
      final run = int.tryParse(tag.substring(prefix.length));
      if (run == null || run <= 0) continue;
      if (best != null && run <= best.run) continue;
      var apk = '';
      final sizes = <String, int>{};
      for (final a in (raw['assets'] as List? ?? const [])) {
        if (a is! Map) continue;
        final name = (a['name'] ?? '').toString();
        final url = (a['browser_download_url'] ?? '').toString();
        final size = (a['size'] is num) ? (a['size'] as num).toInt() : 0;
        if (name.isEmpty || url.isEmpty) continue;
        sizes[name] = size;
        if (name.toLowerCase().endsWith('.apk')) apk = url;
      }
      best = LastBuild(
        run: run,
        tag: tag,
        releaseUrl: (raw['html_url'] ?? '').toString(),
        apkUrl: apk,
        sizes: sizes,
      );
    }
    return best;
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

/// آخر بناء منشور لمشروع: رقم التشغيل ووسمه ورابطاه وحجوم ملفاته.
class LastBuild {
  final int run;
  final String tag;
  final String releaseUrl;
  final String apkUrl;
  final Map<String, int> sizes;
  const LastBuild({
    required this.run,
    required this.tag,
    required this.releaseUrl,
    required this.apkUrl,
    this.sizes = const {},
  });
}

String githubError(int status, dynamic json, String body) {
  if (json is Map && json['message'] is String) {
    final m = json['message'] as String;
    if (status == 401) return tr('التوكن مرفوض (401) — تحقّق من صحته ومن أن صلاحيته لم تنتهِ.');
    if (status == 403) return tr('GitHub رفض الطلب (403): $m');
    if (status == 404) return tr('لم أجد المستودع (404) — تحقّق من الاسم والملكية.');
    if (status == 422) return tr('GitHub لم يقبل الطلب (422): $m');
    return 'HTTP $status — $m';
  }
  return tr('HTTP $status من GitHub.');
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

/// اسم مجلد آمن من عنوان المشروع (المشاريع القديمة بلا مفتاح مثبّت).
String slugFor(String title, String id) => slugFromTitle(title, id);

/// بادئة معرّف أندرويد بحسب نوع المشروع: لعبة أو تطبيق أو أداة.
String androidPrefixFor(ProjectType t) => switch (t) {
      ProjectType.game => 'com.galaxygaming',
      ProjectType.app => 'com.galaxyapp',
      ProjectType.tool => 'com.galaxytool',
    };

/// معرّف أندرويد لكل مشروع: البادئة بحسب النوع ثم مفتاح المشروع
/// المثبّت بحروف لاتينية (الاسم الأول + ذيل المعرّف).
///
/// الشرطة والمسافات تُحذف لأن معرّف الحزمة لا يقبلها.
String appIdFor(Project p) {
  // من مفتاح المشروع المثبّت عند إنشائه (الاسم + ذيل معرّفه)، لا من
  // العنوان الحالي: إعادة التسمية لا تمنع الترقية، ومشروعان بنفس
  // الاسم لا يتصادمان على معرّف واحد.
  var seg = p.repoSlug.replaceAll(RegExp(r'[^a-z0-9]+'), '');
  if (seg.isEmpty) seg = 'a${_base36(p.id)}';
  if (RegExp(r'^[0-9]').hasMatch(seg)) seg = 'a$seg';
  return '${androidPrefixFor(p.type)}.$seg';
}

/// اسم حزمة Dart للمشروع المولَّد: حروف صغيرة وأرقام وشرطة سفلية.
String dartPackageFor(Project p) => 'app_a${_base36(p.id)}';

String _base36(String id) {
  final n = int.tryParse(id);
  if (n == null || n <= 0) {
    // معرّف غير رقمي (مشروع مستورد) — بصمة ثابتة بدل رقم.
    var h = 0;
    for (final c in id.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return h.toRadixString(36);
  }
  return n.toRadixString(36);
}

/// هوية المشروع كما تُكتب في المستودع، ليقرأها سير البناء.
String identityJsonFor(Project p, String slug) => jsonEncode({
      'slug': slug,
      'appId': appIdFor(p),
      'projectName': dartPackageFor(p),
      'label': p.title.trim().isEmpty ? slug : p.title.trim(),
    });

/// يضبط هوية المشروع على أندرويد داخل سير البناء. يكتب بالإنكليزي لأنه ملف
/// يُقرأ في السجل، ويفشل بصوت عالٍ إذا ما لقى applicationId بدل ما يبني بهوية خاطئة.
// l10n:content
const String identityScript = r'''
import json, os, re, sys

path = 'tool/identity.json'
if not os.path.exists(path):
    print('identity: no tool/identity.json — leaving the template identity as is')
    sys.exit(0)

ident = json.load(open(path, encoding='utf-8'))
app_id = ident['appId']
label = ident.get('label') or ident.get('slug') or app_id

patched = False
for gradle in ('android/app/build.gradle.kts', 'android/app/build.gradle'):
    if not os.path.exists(gradle):
        continue
    src = open(gradle, encoding='utf-8').read()
    out, n = re.subn(r'applicationId(\s*=\s*|\s+)"[^"]*"',
                     lambda m: 'applicationId%s"%s"' % (m.group(1), app_id),
                     src, count=1)
    if n:
        open(gradle, 'w', encoding='utf-8').write(out)
        patched = True
        print('identity: applicationId -> %s (%s)' % (app_id, gradle))

if not patched:
    sys.exit('identity: could not find applicationId in android/app/build.gradle*')

manifest = 'android/app/src/main/AndroidManifest.xml'
if os.path.exists(manifest):
    src = open(manifest, encoding='utf-8').read()
    safe = (label.replace('&', '&amp;').replace('"', '&quot;')
                 .replace('<', '&lt;').replace('>', '&gt;'))
    out, n = re.subn(r'android:label="[^"]*"', 'android:label="%s"' % safe, src, count=1)
    if n:
        open(manifest, 'w', encoding='utf-8').write(out)
        print('identity: label -> %s' % safe)
''';

/// هل يستعمل الكود المولَّد الإنترنت فعلًا؟ من الكود والحزم، لا تخمينًا:
/// عميل شبكة، أو حزمة شبكة، أو إذن INTERNET صريح.
bool codeUsesInternet(Map<String, String> files) {
  final net = RegExp(
      r'\b(HttpClient|WebSocket|Socket\.connect|http\.(get|post|put|delete|read)|Dio\s*\(|dio\.(get|post))\b|package:(http|dio|web_socket_channel|graphql|chopper)/|android\.permission\.INTERNET');
  for (final e in files.entries) {
    if (e.key.endsWith('.dart') && net.hasMatch(e.value)) return true;
    if (e.key.endsWith('pubspec.yaml') &&
        RegExp(r'^\s{2}(http|dio|web_socket_channel|graphql|chopper)\s*:',
                multiLine: true)
            .hasMatch(e.value)) {
      return true;
    }
    if (e.key.endsWith('AndroidManifest.xml') &&
        e.value.contains('android.permission.INTERNET')) {
      return true;
    }
  }
  return false;
}

/// سياسة خصوصية للعبة، مبنية على ما تفعله فعلًا: إن كانت تستعمل
/// الإنترنت قالت ذلك صراحة، ولا تدّعي «بلا إنترنت» أبدًا على خلافه.
/// استضافة الصفحة قرار صاحب المشروع — هنا النص وحده.
String privacyPolicyHtml(String gameName, List<String> permissions,
    {bool usesInternet = false}) {
  final safeName = gameName.replaceAll('<', '').replaceAll('>', '');
  final hasPerms = permissions.isNotEmpty;
  final permList = permissions.map((p) => '<li>$p</li>').join();
  // l10n:content
  return '''
<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>سياسة الخصوصية — $safeName</title>
<style>
 body{background:#0B0F14;color:#E6EDF3;font-family:system-ui,-apple-system,"Segoe UI",sans-serif;line-height:1.8;margin:0}
 main{max-width:720px;margin:0 auto;padding:32px 20px 64px}
 h1{font-size:24px;margin:0 0 4px} h2{font-size:17px;margin:28px 0 8px;color:#E3B341}
 p,li{font-size:15px;color:#C9D1D9} .dim{color:#8B98A5;font-size:13px}
 ul{padding-inline-start:20px} .en{direction:ltr;text-align:left;border-top:1px solid #202934;margin-top:36px;padding-top:20px}
</style>
</head>
<body>
<main>
<h1>سياسة الخصوصية — $safeName</h1>
<p class="dim">آخر تحديث: 2026</p>

<h2>ما نجمعه</h2>
<p>لا تجمع اللعبة بيانات شخصية، ولا تطلب حسابًا، ولا تحتوي إعلانات ولا تحليلات ولا تتبّعًا.</p>
${usesInternet ? '<p>تتصل اللعبة بالإنترنت لتشغيل وظيفتها. ما يُرسل هو ما تتطلبه تلك الوظيفة وحدها، ولا يُستعمل للإعلانات أو التتبّع.</p>' : ''}

<h2>الأذونات</h2>
${hasPerms ? '<p>تطلب اللعبة الأذونات التالية فقط:</p><ul>$permList</ul>' : usesInternet ? '<p>لا تطلب اللعبة إذن كاميرا ولا موقع ولا جهات اتصال ولا تخزين خارجي. وتستعمل اتصال الإنترنت كما هو موضّح أعلاه.</p>' : '<p>لا تطلب اللعبة أي إذن من الجهاز: لا كاميرا، ولا موقع، ولا جهات اتصال، ولا تخزين خارجي، ولا إنترنت.</p>'}

<h2>البيانات على جهازك</h2>
<p>${usesInternet ? 'يُحفظ أي تقدّم أو إعدادات على جهازك، إلا ما ترسله الوظيفة المتصلة بالإنترنت كما هو موضّح أعلاه.' : 'يُحفظ أي تقدّم أو إعدادات على جهازك فقط. لا يخرج إلى أي خادم، ولا يمكننا الوصول إليه.'}</p>

<h2>الأطفال</h2>
<p>لا تجمع اللعبة بيانات من أي شخص، ومن ثمّ لا تجمع بيانات من الأطفال.</p>

<h2>التغييرات</h2>
<p>إذا تغيّر شيء في هذه السياسة، يُحدَّث الرابط نفسه.</p>

<h2>التواصل</h2>
<p>للأسئلة عن الخصوصية، استخدم صفحة اللعبة على Google Play.</p>

<div class="en">
<h1>Privacy Policy — $safeName</h1>
<p>This game collects no personal data. There are no accounts, no ads, no analytics and no tracking.</p>
${usesInternet ? '<p>The game connects to the internet to provide its function. Only what that function requires is sent, and it is not used for ads or tracking.</p>' : ''}
<p>${hasPerms ? 'The game requests only these device permissions: ' + permissions.join(', ') + '.' : usesInternet ? 'The game requests no camera, location, contacts or external storage permission. It uses an internet connection as described above.' : 'The game requests no device permissions at all: no camera, no location, no contacts, no external storage and no internet access.'}</p>
<p>${usesInternet ? 'Progress and settings stay on your device, except what the connected function sends as described above.' : 'Any progress or settings stay on your device. Nothing is sent to a server.'}</p>
<p>No data is collected from anyone, including children.</p>
<p>Questions: use the game's page on Google Play.</p>
</div>
</main>
</body>
</html>
''';
}

/// حزمة رفع Play لكل لعبة. كل سطر مبني على مستند Google، ومكتوب جنبه
/// إذا كان شرطياً أو قراره له هو.
/// المصادر: support.google.com/googleplay/android-developer/answer/9859152 (حدود النصوص)
/// و 9866151 (الأصول) و 9859455 (صفحة App content).
// l10n:content — نصوص تُكتب في ملفات المستودع، ليست نصوص واجهة.
// l10n:content
/// حزمة الرفع بضغطة: كل ما يحتاجه رفع واحد على Play في مجلد واحد، بلا وعود.
///
// l10n:content
/// التطبيق لا يرفع إلى Play Console بنفسه — لا يوجد تكامل مع Play Developer API.
// l10n:content
/// ما يفعله: يجمع الحزمة (AAB) والنصوص والصور في مكان واحد، ويفتح صفحة الرفع.
Map<String, String> playUploadFiles({
  required String slug,
  required String name,
  required String storeTextAr,
  required String storeTextEn,
  required List<String> screenshots,
  required String aabUrl,
  required String releaseUrl,
  String privacyUrl = '',
}) {
  final shots = screenshots.isEmpty
      // l10n:content
      ? '- لا توجد صور بعد. تُصوَّر تلقائيًا مع كل بناء وتُرفع في مجلد screenshots.'
      : screenshots.map((s) => '- $s').join('\n');

  final listing = StringBuffer()
    // l10n:content
    ..writeln('# نص صفحة المتجر — $name')
    ..writeln()
    // l10n:content
    ..writeln('## بالعربية')
    ..writeln()
    ..writeln(storeTextAr.trim().isEmpty
        // l10n:content
        ? 'لم يكتب قسم الجودة نص المتجر بعد. شغّل القسم الخامس ثم أعد تجهيز الحزمة.'
        : storeTextAr.trim())
    ..writeln()
    ..writeln('## In English')
    ..writeln()
    ..writeln(storeTextEn.trim().isEmpty
        ? 'The quality department has not written the store text yet. Run it, then rebuild the pack.'
        : storeTextEn.trim());

  final readme = StringBuffer();
  // l10n:content
  readme.writeln('# رفع $name على Google Play — حزمة واحدة');
  readme.writeln();
  readme.writeln(
      // l10n:content
      'كل ما تحتاجه للرفع هنا. التطبيق لا يرفع إلى Play بنفسه؛ يجهّز الملفات ويفتح صفحة الرفع.');
  readme.writeln();
  // l10n:content
  readme.writeln('## ١) الملفات');
  readme.writeln(
      // l10n:content
      '- حزمة التطبيق (AAB): ${aabUrl.isEmpty ? 'لسه ما انبنى — ابنِ من صفحة المشروع أولًا.' : aabUrl}');
  readme.writeln(
      // l10n:content
      '- صفحة الإصدار: ${releaseUrl.isEmpty ? 'لا يوجد إصدار بعد.' : releaseUrl}');
  // l10n:content
  readme.writeln('- نص المتجر: listing.md في هذا المجلد');
  readme.writeln(
      // l10n:content
      '- الصور: ${screenshots.isEmpty ? 'لا توجد' : '${screenshots.length} صورة، بأسماء ملفاتها أدناه'}');
  if (privacyUrl.isNotEmpty) {
    // l10n:content
    readme.writeln('- سياسة الخصوصية: $privacyUrl');
  }
  readme.writeln();
  // l10n:content
  readme.writeln('## ٢) الصور');
  readme.writeln(shots);
  readme.writeln();
  // l10n:content
  readme.writeln('## ٣) خطوات الرفع');
  // l10n:content
  readme.writeln('1. افتح Play Console ← تطبيقك ← Production ← Create new release.');
  // l10n:content
  readme.writeln('2. ارفع ملف AAB من الرابط أعلاه.');
  // l10n:content
  readme.writeln('3. الصق نص المتجر من listing.md.');
  // l10n:content
  readme.writeln('4. ارفع الصور من مجلد screenshots في المستودع.');
  // l10n:content
  readme.writeln('5. أكمل Data safety وContent rating، ثم أرسل للمراجعة.');

  return {
    'play/$slug/README.md': readme.toString(),
    'play/$slug/listing.md': listing.toString(),
  };
}

String playPackReadme(String slug, String title, String privacyUrl,
    {String appId = '', bool usesInternet = false}) {
  final name = title.trim().isEmpty ? slug : title.trim();
  // l10n:content
  final short = '$name — جولة قصيرة، وهدف واضح، بلا تعقيد.';
  // l10n:content
  final full = '''
$name لعبة قصيرة على الجوال: جولة بعد جولة، وهدف واحد واضح، وتقدّم تلمسه من أول دقيقة.

ما تحتويه:
• حلقة لعب بسيطة: اضغط، اجمع، رقّي.
• تقدّم محفوظ على جهازك.
• بلا حساب، بلا إعلانات، بلا تتبّع.

لا تجمع اللعبة أي بيانات شخصية.${usesInternet ? ' وتتصل بالإنترنت لتشغيل وظيفتها.' : ' ولا تطلب أي إذن من جهازك.'}''';

  final shortCut = short.length > 80 ? short.substring(0, 80) : short;
  final fullCut = full.length > 4000 ? full.substring(0, 4000) : full;

  // l10n:content
  return '''
# حزمة رفع Google Play — $name

تُجهّز هذه الحزمة كل ما تطلبه Google عند الرفع. وما كُتب عليه «قرارك» لا يستطيع أحد أن يقرّره عنك.

## ١) صفحة المتجر (Store listing)
حدود الحروف من مستند Google «Create and set up your app» (answer/9859152): الاسم ٣٠، الوصف القصير ٨٠، الكامل ٤٠٠٠.

- **اسم التطبيق (٣٠ حرفاً):** $name
- **الوصف القصير (٨٠ حرفاً):** $shortCut
- **الوصف الكامل (٤٠٠٠ حرف):**
\`\`\`
$fullCut
\`\`\`
- **التصنيف:** قرارك — ألعاب (Games) أو أي تصنيف تختاره.
- **الوسوم:** قرارك.
- **بريد التواصل:** قرارك — يلزم بريد عام، لا بريدك الشخصي إن لم ترغب.
- **الدول والتسعير:** قرارك — مجاني أو مدفوع، وأي دول.

## ٢) الأصول (Assets) — من مستند Google «Add preview assets» (answer/9866151)
- **الأيقونة:** 512×512، PNG 32-bit بخلفية شفافة، أقل من ١٠٢٤ كيلوبايت. — يحتاج توليد
- **الرسم البارز (Feature graphic):** 1024×500، JPEG أو PNG 24-bit بلا شفافية. — يحتاج توليد
- **لقطات الشاشة:** من ٢ إلى ٨ لقطات للجوال، PNG أو JPEG، كل ضلع بين ٣٢٠ و٣٨٤٠ بكسل، بنسبة 9:16 عمودي. — تحتاج تصوير من اللعبة نفسها
- **حساب Play (اختياري):** ٧٦٨×١٠٢٤ (شرطي، فقط إذا أردت اللعبة على الأجهزة اللوحية).

## ٣) صفحة App content (من مستند Google «Prepare your app for review» — answer/9859455)
- **سياسة الخصوصية:** $privacyUrl — إلزامية حتى لو كانت اللعبة لا تجمع بيانات.
- **إعلانات:** لا، فاللعبة لا تحتوي إعلانات.
- **وصول التطبيق (App access):** لا يوجد تسجيل دخول — كل المحتوى متاح بلا حساب.
- **تصنيف المحتوى (IARC):** استبيان، والقرار لك في كل سؤال؛ واللعبة بلا عنف ولا محتوى حساس.
- **الجمهور المستهدف:** قرارك — والفئة ١٣+ أنسب إن لم ترغب في سياسات الأطفال.
- **أمان البيانات (Data safety):** لا جمع، ولا مشاركة، ولا حذف مطلوب — لعدم وجود بيانات.
- **الأذونات الحساسة:** ولا واحد.${usesInternet ? ' اللعبة تستعمل الإنترنت لوظيفتها — صرّح بذلك في Data safety كما في سياسة الخصوصية.' : ' فاللعبة لا تطلب أي إذن ولا تستعمل الإنترنت.'}

## ٤) الملفات
- **اسم الحزمة:** ${appId.isEmpty ? 'يُقرأ من tool/identity.json في المستودع' : appId} — ثابت لهذا المشروع، لا يتبع إعادة التسمية.
- **versionCode / versionName:** 1 / 1.0.0 من pubspec.yaml.
- **AAB:** app-release.aab من نفس الإصدار على GitHub.
- **مفتاح التوقيع:** مفتاح تجريبي من سير البناء. لأول نشر على Play يلزم مفتاح توقيع دائم، ويُحفظ عندك — Google ترفض فقدانه.

## ٥) ما الذي يجب أن تفعله أنت
1. ولّد الأيقونة والرسم البارز بالمقاسات فوق.
2. صوّر اللعبة من هاتفك (لقطتين على الأقل).
3. قرّر التصنيف والوسوم والبريد والدول والسعر.
4. ارفع الـAAB أولًا، ثم اعبأ الصفحات.
''';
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

dev_dependencies:
  flutter_test:
    sdk: flutter

flutter:
  uses-material-design: true
''';

/// فحص القالب الحاجب يشغّل `flutter test` داخل مشروع اللعبة المولّدة،
/// وflutter test يرفض العمل بلا اعتماد flutter_test في pubspec المشروع
/// نفسه (خطأ ظهر على هاتف إبراهيم في studio-78). نضمن الاعتماد حتمياً
/// في أي pubspec مولّد، سواء كتبه النموذج أم الافتراضي، دون تكراره إن وُجد.
String ensureFlutterTestDependency(String pubspec) {
  if (pubspec.contains('flutter_test:')) return pubspec;
  const entry = '  flutter_test:\n    sdk: flutter\n';
  final dev = RegExp(r'^dev_dependencies:[^\n]*\n', multiLine: true)
      .firstMatch(pubspec);
  if (dev != null) {
    return pubspec.replaceRange(dev.end, dev.end, entry);
  }
  final section = '\ndev_dependencies:\n$entry';
  final flutterAt = pubspec.indexOf('\nflutter:');
  if (flutterAt >= 0) {
    return pubspec.replaceRange(flutterAt, flutterAt, section);
  }
  final trimmed = pubspec.endsWith('\n') ? pubspec : '$pubspec\n';
  return '$trimmed$section';
}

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
/// سكربت الصور: يفتح التطبيق المبني للويب في كروم بلا واجهة، ويصوّره بمقاس
/// تلفون حقيقي (1080×2400). صور حقيقية من التطبيق نفسه، لا رسم يدوي.
// l10n:content — سكربت JS يُسلَّم مع المشروع، وليس نص واجهة.
const String screenshotScript = r"""
import puppeteer from 'puppeteer-core';
import { mkdirSync } from 'fs';

const url = process.argv[2] || 'http://localhost:8080';
const out = process.argv[3] || 'screenshots';
mkdirSync(out, { recursive: true });

const chrome = process.env.CHROME_PATH || '/usr/bin/google-chrome';
const browser = await puppeteer.launch({
  executablePath: chrome,
  args: ['--no-sandbox', '--disable-dev-shm-usage', '--hide-scrollbars'],
});
const page = await browser.newPage();
await page.setViewport({ width: 360, height: 800, deviceScaleFactor: 3 });

const errors = [];
page.on('pageerror', (e) => errors.push(String(e)));
page.on('console', (m) => {
  if (m.type() === 'error') errors.push(m.text());
});

await page.goto(url, { waitUntil: 'networkidle0', timeout: 90000 });
await new Promise((r) => setTimeout(r, 2500));
await page.screenshot({ path: `${out}/phone-1.png` });

// لمسة في وسط الشاشة: نشوف استجابة اللعبة الحقيقية، ثم ننتظر ونصوّر.
await page.mouse.click(180, 400);
await new Promise((r) => setTimeout(r, 1200));
await page.screenshot({ path: `${out}/phone-2.png` });

await new Promise((r) => setTimeout(r, 2500));
await page.screenshot({ path: `${out}/phone-3.png` });

await browser.close();

if (errors.length) {
  console.error('أخطاء في صفحة اللعبة أثناء التصوير:');
  for (const e of errors.slice(0, 10)) console.error(' - ' + e);
  process.exit(2);
}
console.log('صور حقيقية: ' + out);
""";

/// ملف واحد من مخرج قسم البرمجة: مساره ومحتواه.
class CodeFile {
  final String path;
  final String body;
  const CodeFile(this.path, this.body);
}

final RegExp _pathToken = RegExp(r'(lib/[A-Za-z0-9_./-]+\.dart)');
final RegExp _fence = RegExp(r'```([a-zA-Z0-9_+-]*)([^\n]*)\n([\s\S]*?)```');

/// مسار آمن داخل lib/ فقط: بلا «..»، بلا مسار مطلق، وبامتداد .dart.
String? safeCodePath(String raw) {
  var p = raw.trim().replaceAll('`', '').replaceAll('\\', '/');
  while (p.startsWith('./')) {
    p = p.substring(2);
  }
  if (p.isEmpty || p.startsWith('/') || p.contains('..')) return null;
  if (!p.startsWith('lib/') || !p.endsWith('.dart')) return null;
  if (!RegExp(r'^lib/[A-Za-z0-9_./-]+\.dart$').hasMatch(p)) return null;
  return p;
}

/// يقرأ مخرج قسم البرمجة كملفات: المسار يُكتب فوق البلوك (### lib/main.dart)
/// أو في سطر البلوك نفسه (```dart lib/main.dart). البلوك بلا مسار لا يُعتبر
/// ملفًا، فيرجع للسلوك القديم: أكبر بلوك = main.dart.
List<CodeFile> parseCodeFiles(String text) {
  final out = <String, String>{};
  for (final m in _fence.allMatches(text)) {
    final info = (m.group(2) ?? '').trim();
    final body = m.group(3) ?? '';
    if (body.trim().isEmpty) continue;
    String? path;
    final inInfo = _pathToken.firstMatch(info);
    if (inInfo != null) path = safeCodePath(inInfo.group(1)!);
    if (path == null) {
      // السطر غير الفارغ الوحيد فوق البلوك — هو عنوان الملف إن كان مسارًا.
      final before = text.substring(0, m.start).split('\n');
      for (var i = before.length - 1; i >= 0; i--) {
        final line = before[i].trim();
        if (line.isEmpty) continue;
        final hit = _pathToken.firstMatch(line);
        if (hit != null && line.length <= hit.group(1)!.length + 12) {
          path = safeCodePath(hit.group(1)!);
        }
        break;
      }
    }
    if (path == null) continue;
    out[path] = body; // آخر بلوك لنفس المسار يفوز
  }
  return [for (final e in out.entries) CodeFile(e.key, e.value)];
}

/// ملف المشروع الذي يُكتب على GitHub: يُعاد ترميزه دائمًا بلا أسرار،
/// ولو مرّره المستدعي نصًا جاهزًا فيه مفاتيح احتياطي من نسخة قديمة.
/// نص لا يُقرأ مشروعًا يُحذف بدل أن يُكتب كما هو.
String safeProjectJson(String projectJson, Project? project) {
  if (project != null) return project.encode();
  if (projectJson.trim().isEmpty) return '';
  try {
    return Project.decode(projectJson).encode();
  } catch (_) {
    return '';
  }
}

/// كل ما كتبه صاحب المشروع عن هويته: العنوان والفكرة وتوجيه كل قسم
/// وورقة الأسلوب — إنقاذ الهوية يراه كله، لا الفكرة وحدها.
String identityHintFor(Project p) => [
      p.title,
      p.idea,
      for (final e in p.directions.entries) e.value,
      p.styleSheet,
    ].where((s) => s.trim().isNotEmpty).join(' ');

String _stageOutput(Project p, String deptId) {
  for (final s in p.stages) {
    if (s.deptId == deptId) return s.output;
  }
  return '';
}

/// ألوان لوحة قسم الفن كما كتبها بحقولها التسعة (#RRGGBB) — خانته هو،
/// والبرمجة كتبت قبلها، فتُحدَّث هويتها منها عند التركيب.
Map<String, String> artColorsFor(Project p) {
  final out = <String, String>{};
  final text = _stageOutput(p, 'art');
  for (final field in flagshipColorFields) {
    final m = RegExp('$field\\s*[:=]\\s*"?(#[0-9A-Fa-f]{6})')
        .firstMatch(text);
    if (m != null) out[field] = m.group(1)!.toUpperCase();
  }
  return out;
}

/// حزمة صوت قسم الصوت إن سمّاها صراحة (soundPack: arcade أو
/// «حزمة الصوت: arcade») — لا تخمين من كلمة عابرة في نثره.
String? audioSoundPackFor(Project p) {
  final text = _stageOutput(p, 'audio');
  final m = RegExp(
          r'(?:soundPack|حزمة الصوت|حزمه الصوت)\s*[:=]?\s*`?(none|soft|arcade)\b',
          caseSensitive: false)
      .firstMatch(text);
  return m?.group(1)?.toLowerCase();
}

/// إنقاذ هوية أساسي لمشروع غير قالب، حيث يثبت غيابها بلا مخاطرة:
/// عنوان MaterialApp عام يُستبدل بعنوان المشروع، وlocale مخالفة للغة
/// المشروع تُصحَّح، وseedColor/primaryColor يأخذان لوناً سمّاه صاحب
/// الفكرة صراحة. لا يُحقن كود جديد ولا تُلمس ألوان غير مسمّاة.
Map<String, String> rescueNonTemplateIdentity(
    Map<String, String> files, Project p) {
  final hint = identityHintFor(p);
  final namedTitle = explicitIdeaTitle(hint);
  final title = (namedTitle != null && !isGenericTitle(namedTitle))
      ? namedTitle
      : p.title.trim();
  final colorHex = ideaPrimaryColorHex(hint);
  final wantLocale = p.arabicUi ? 'ar' : 'en';
  String dartString(String s) =>
      jsonEncode(s).replaceAll(r'$', r'\$');
  final out = <String, String>{};
  for (final e in files.entries) {
    var code = e.value;
    if (e.key.endsWith('.dart')) {
      // عنوان عام داخل MaterialApp وحده، لا عناوين الشاشات.
      final appAt = code.indexOf('MaterialApp(');
      if (appAt >= 0 && title.isNotEmpty && !isGenericTitle(title)) {
        final windowEnd =
            (appAt + 800).clamp(0, code.length);
        final window = code.substring(appAt, windowEnd);
        final m = RegExp(r'''title:\s*(['"])((?:(?!\1).)*)\1''')
            .firstMatch(window);
        if (m != null && isGenericTitle(m.group(2)!)) {
          code = code.replaceRange(appAt + m.start, appAt + m.end,
              'title: ${dartString(title)}');
        }
      }
      // locale صريحة مخالفة للغة المشروع.
      code = code.replaceAllMapped(
        RegExp(r"""locale:\s*(?:const\s+)?Locale\(\s*(['"])([a-z]{2})(?:[_-][A-Z]{2})?\1\s*\)"""),
        (m) => m.group(2) == wantLocale
            ? m.group(0)!
            : "locale: Locale('$wantLocale')",
      );
      // لون سمّاه صاحب الفكرة يفوز على بذرة لون عامة.
      if (colorHex != null) {
        final argb = '0xFF${colorHex.substring(1).toUpperCase()}';
        code = code.replaceAllMapped(
          RegExp(
              r'(seedColor|primaryColor):\s*(?:Colors\.[A-Za-z]+|Color\(0x[0-9A-Fa-f]{8}\))'),
          (m) => '${m.group(1)}: const Color($argb)',
        );
      }
    }
    out[e.key] = code;
  }
  return out;
}

BuildPlan planRepoFiles(String codeOutput, String slug,
    {String projectJson = '', Project? project}) {
  projectJson = safeProjectJson(projectJson, project);
  // لعبة منصات بلمسة واحدة: المحرك من قالب «قفزة النجم» المختبر، ومخرج
  // قسم البرمجة محتوى GameContent فقط. المدقق يرفض المستحيل هنا، قبل
  // أي كتابة على GitHub، فلا يصل بناء مكسور إلى مرحلة الرفع أصلاً.
  final flagshipProject = project != null &&
      flagshipIntent(
        isGame: project.type == ProjectType.game,
        idea: project.idea,
        title: project.title,
        blueprintText:
            (project.blueprintApproved && project.blueprint != null)
                ? '${project.blueprint!.summary} '
                    '${project.blueprint!.screens.map((sc) => '${sc.name} ${sc.purpose}').join(' ')}'
                : '',
      );
  if (flagshipProject || looksLikeFlagshipContent(codeOutput)) {
    final arabicUi = project?.arabicUi ?? true;
    // الإنقاذ يرى الفكرة والتوجيه وورقة الأسلوب، لا الفكرة وحدها؛
    // والبذرة من العنوان والفكرة فقط حتى تثبت بتغيّر التوجيه.
    // ألوان الفن وحزمة صوت الصوت تُدمج هنا لأن البرمجة كتبت قبلهما.
    final parsed = parseFlagshipContent(codeOutput,
        arabic: arabicUi,
        ideaHint: project == null ? '' : identityHintFor(project),
        seedHint:
            project == null ? '' : '${project.title} ${project.idea}',
        projectTitle: project?.title ?? '',
        deptColors: project == null ? const {} : artColorsFor(project),
        deptSoundPack: project == null ? null : audioSoundPackFor(project));
    if (!parsed.ok) {
      return BuildPlan(
        files: const {},
        slug: slug,
        error: parsed.issues.join('\n'),
      );
    }
    final rendered = renderFlagshipFiles(
      parsed.content!,
      arabicUi: arabicUi,
      useBlueprintTheme:
          project != null && project.blueprintApproved && project.blueprint != null,
    );
    final base = 'games/$slug';
    final workflowPath = '.github/workflows/build-game-$slug.yml';
    return BuildPlan(
      files: {
        '$base/pubspec.yaml': _defaultPubspec,
        for (final e in rendered.entries)
          '$base/${e.key}': e.key.endsWith('.dart')
              ? fixDeprecatedApis(e.value)
              : e.value,
        '$base/README.md':
            // l10n:content
            '# $slug\n\nبُنيت هذه اللعبة من قالب «قفزة النجم» المختبر في استوديو الألعاب: المحرك ثابت، والمحتوى من أقسام الاستوديو ضمن مدىات آمنة، وتُبنى تلقائيًّا على GitHub Actions.\n',
        '$base/.gitignore':
            'build/\n.dart_tool/\n*.iml\nkey.properties\n*.jks\n*.keystore\n',
        '$base/tool/screenshot.mjs': screenshotScript,
        '$base/tool/apply_signing.py': applySigningScript,
        if (project != null &&
            project.blueprintApproved &&
            project.blueprint != null)
          '$base/lib/theme/app_theme.dart': project.blueprint!.themeFile(),
        if (project != null)
          '$base/tool/identity.json': identityJsonFor(project, slug),
        if (project != null) '$base/tool/identity.py': identityScript,
        workflowPath: gameWorkflow(slug),
        if (projectJson.isNotEmpty) 'projects/$slug.json': projectJson,
        'privacy/$slug.html': privacyPolicyHtml(slug, const [],
            usesInternet: codeUsesInternet(rendered)),
        'play/README.md': playPackReadme(
            slug,
            slug,
            'https://github.com/OWNER/REPO/blob/main/privacy/$slug.html',
            appId: project == null ? '' : appIdFor(project),
            usesInternet: codeUsesInternet(rendered)),
      },
      slug: slug,
      workflowPath: workflowPath,
    );
  }
  // عدة ملفات إذا كتب مساراتها، وإلا أكبر بلوك واحد كما كان.
  final parsed = parseCodeFiles(codeOutput);
  final Map<String, String> codeFiles;
  if (parsed.isEmpty) {
    final dart = extractBlock(codeOutput, ['dart']);
    if (dart == null || dart.trim().length < 20) {
      return BuildPlan(
        files: {},
        error:
            tr('لم يُرجع قسم البرمجة بلوك ```dart فيه كود main.dart. أعد تشغيله أو اطلب منه كودًا كاملًا.'),
      );
    }
    codeFiles = {'lib/main.dart': dart};
  } else {
    codeFiles = {for (final f in parsed) f.path: f.body};
    if (!codeFiles.containsKey('lib/main.dart')) {
      if (codeFiles.length == 1) {
        codeFiles['lib/main.dart'] = codeFiles.values.first;
        codeFiles.removeWhere((k, v) => k != 'lib/main.dart');
      } else {
        return BuildPlan(
          files: {},
          error: tr('قسم البرمجة رجّع ${codeFiles.length} ملفات بلا lib/main.dart. '
              'أعد تشغيله واطلب lib/main.dart مع بقية الملفات.'),
        );
      }
    }
    if ((codeFiles['lib/main.dart'] ?? '').trim().length < 10) {
      return BuildPlan(
        files: {},
        error: tr('ملف lib/main.dart رجع فارغًا أو ناقصًا. أعد تشغيل قسم البرمجة.'),
      );
    }
  }
  // غير القالب: إنقاذ هوية أساسي (عنوان/لغة/لون مسمّى) قبل البناء.
  final rescuedFiles =
      project == null ? codeFiles : rescueNonTemplateIdentity(codeFiles, project);
  final yaml = extractBlock(codeOutput, ['yaml', 'yml']);
  final pubspec = ensureFlutterTestDependency(
      (yaml != null && yaml.contains('dependencies:')) ? yaml : _defaultPubspec);
  final base = 'games/$slug';
  final workflowPath = '.github/workflows/build-game-$slug.yml';
  return BuildPlan(
    files: {
      '$base/pubspec.yaml': pubspec,
      // إصلاح حتمي لواجهات مهجورة (primary: في styleFrom) قبل أي بناء.
      for (final e in rescuedFiles.entries)
        '$base/${e.key}': fixDeprecatedApis(e.value),
      '$base/README.md':
          // l10n:content
          '# $slug\n\nبُنيت هذه اللعبة من مخرجات قسم البرمجة، وتُبنى تلقائيًّا على GitHub Actions.\n',
      '$base/.gitignore': 'build/\n.dart_tool/\n*.iml\nkey.properties\n*.jks\n*.keystore\n',
      '$base/tool/screenshot.mjs': screenshotScript,
      '$base/tool/apply_signing.py': applySigningScript,
      if (project != null && project.blueprintApproved && project.blueprint != null)
        '$base/lib/theme/app_theme.dart': project.blueprint!.themeFile(),
      if (project != null) '$base/tool/identity.json': identityJsonFor(project, slug),
      if (project != null) '$base/tool/identity.py': identityScript,
      workflowPath: gameWorkflow(slug),
      if (projectJson.isNotEmpty) 'projects/$slug.json': projectJson,
      'privacy/$slug.html': privacyPolicyHtml(slug, const [],
          usesInternet:
              codeUsesInternet({...rescuedFiles, 'pubspec.yaml': pubspec})),
      'play/README.md': playPackReadme(
          slug,
          slug,
          'https://github.com/OWNER/REPO/blob/main/privacy/$slug.html',
          appId: project == null ? '' : appIdFor(project),
          usesInternet:
              codeUsesInternet({...rescuedFiles, 'pubspec.yaml': pubspec})),
    },
    slug: slug,
    workflowPath: workflowPath,
  );
}

/// رابط سياسة الخصوصية المتوقع بعد ما ينشرها سير العمل على GitHub Pages.
/// رابط سياسة الخصوصية: صفحة الملف داخل المستودع — بتفتح بلا إعدادات إضافية.
/// (GitHub Pages بيحتاج تفعيل من إعدادات المستودع مرة وحدة، فما بنعتمد عليه.)
String privacyUrlFor(String owner, String repo, String slug) =>
    'https://github.com/$owner/$repo/blob/main/privacy/$slug.html';

/// رابط ملف المصدر داخل الإصدار.
String releasePageUrl(String repo, String tag) =>
    'https://github.com/$repo/releases/tag/$tag';

String sourceZipUrl(String owner, String repo, String tag, String slug) =>
    'https://github.com/$owner/$repo/releases/download/$tag/$slug-source.zip';
