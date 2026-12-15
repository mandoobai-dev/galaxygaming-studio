// حماية المسار والملف: عنوان المشروع وبياناته ما بيوصلوا كودًا تنفيذيًّا،
// والنص الأصلي من المزوّد ما بيعرض مفتاحًا.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/security.dart';

const String _hostile = r'''a"; rm -rf / #$(whoami) `id` ${HOME} &
name: injected
on: push''';

void main() {
  group('عنوان المشروع ما بيوصل كودًا تنفيذيًّا', () {
    test('مفتاح المشروع ما فيه إلا حروف وأرقام و- _ .', () {
      final p = Project.create(_hostile, 'فكرة');
      expect(RegExp(r'^[a-z0-9._-]+$').hasMatch(p.repoSlug), isTrue,
          reason: p.repoSlug);
      expect(p.repoSlug.contains(';'), isFalse);
      expect(p.repoSlug.contains(r'$'), isFalse);
      expect(p.repoSlug.contains('\n'), isFalse);
    });

    test('مفتاح محفوظ بشكل خبيث بينظّف قبل الاستخدام', () {
      final p = Project(
        id: '1700000000000001',
        title: 'x',
        idea: 'y',
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
        stages: [for (final d in departmentOrder) StageRun(deptId: d)],
        slug: 'evil; rm -rf / #',
      );
      expect(RegExp(r'^[a-z0-9._-]+$').hasMatch(p.repoSlug), isTrue,
          reason: p.repoSlug);
    });

    test('سير البناء ما فيه نص العنوان ولا أوامر مدسوسة', () {
      final p = Project.create(_hostile, 'فكرة');
      final wf = gameWorkflow(p.repoSlug);
      expect(wf.contains('rm -rf'), isFalse);
      expect(wf.contains(p.title), isFalse, reason: 'العنوان ما بينكتب بالسير');
      expect(wf.contains('name: injected'), isFalse);
      // الكلمات قد تبقى داخل المفتاح كحروف، وهذا آمن: المفتاح معرّف لا أمر.
      expect(wf.contains('name: build-game-'), isTrue);
    });

    test('identity.json بيحمل العنوان كنص، وبيرجع كما هو عند القراءة', () {
      final p = Project.create(_hostile, 'فكرة');
      final raw = identityJsonFor(p, p.repoSlug);
      final j = jsonDecode(raw) as Map;
      expect(j['label'], p.title);
      expect(raw.contains('\n'), isFalse, reason: 'JSON في سطر واحد');
    });

    test('عنوان فيه شرطة مائلة أو نقطتان ما بيدخل مسار الملفات', () {
      final p = Project.create('../../etc/passwd', 'فكرة');
      expect(p.repoSlug.contains('..'), isFalse);
      expect(p.repoSlug.contains('/'), isFalse);
    });
  });

  group('identity.py على شجرة أندرويد حقيقية', () {
    test('بيضبط applicationId والعنوان الظاهر، والعنوان ما بيكسر XML', () async {
      final py = Platform.resolvedExecutable;
      if (!File('/usr/bin/python3').existsSync() && !File(py).existsSync()) {
        markTestSkipped('no python3 on this machine');
        return;
      }
      final dir = Directory.systemTemp.createTempSync('identity');
      addTearDown(() => dir.deleteSync(recursive: true));
      Directory('${dir.path}/tool').createSync(recursive: true);
      Directory('${dir.path}/android/app/src/main').createSync(recursive: true);
      final p = Project.create('Calc "&" <tag>', 'آلة');
      File('${dir.path}/tool/identity.json')
          .writeAsStringSync(identityJsonFor(p, p.repoSlug));
      File('${dir.path}/tool/identity.py').writeAsStringSync(identityScript);
      File('${dir.path}/android/app/build.gradle.kts').writeAsStringSync(
          'android {\n    applicationId = "com.example.game"\n}\n');
      File('${dir.path}/android/app/src/main/AndroidManifest.xml')
          .writeAsStringSync(
              '<manifest><application android:label="game"></application></manifest>');

      final r = await Process.run(
          'python3', ['tool/identity.py'], workingDirectory: dir.path);
      expect(r.exitCode, 0, reason: '${r.stdout}\n${r.stderr}');

      final gradle =
          File('${dir.path}/android/app/build.gradle.kts').readAsStringSync();
      expect(gradle.contains('applicationId = "${appIdFor(p)}"'), isTrue);
      expect(gradle.contains('com.example.game'), isFalse);

      final manifest = File('${dir.path}/android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(
          manifest.contains('android:label="Calc &quot;&amp;&quot; &lt;tag&gt;"'),
          isTrue,
          reason: manifest);
    });

    test('بلا applicationId: بيفشل بصوت عالٍ بدل ما يبني بهوية القالب', () async {
      if (!File('/usr/bin/python3').existsSync()) {
        markTestSkipped('no python3 on this machine');
        return;
      }
      final dir = Directory.systemTemp.createTempSync('identity');
      addTearDown(() => dir.deleteSync(recursive: true));
      Directory('${dir.path}/tool').createSync(recursive: true);
      Directory('${dir.path}/android/app').createSync(recursive: true);
      final p = Project.create('Calc', 'آلة');
      File('${dir.path}/tool/identity.json')
          .writeAsStringSync(identityJsonFor(p, p.repoSlug));
      File('${dir.path}/tool/identity.py').writeAsStringSync(identityScript);
      File('${dir.path}/android/app/build.gradle.kts')
          .writeAsStringSync('android {\n}\n');

      final r = await Process.run(
          'python3', ['tool/identity.py'], workingDirectory: dir.path);
      expect(r.exitCode, isNot(0));
      expect(r.stderr.toString(), contains('could not find applicationId'));
    });
  });

  group('التحقق من الهوية في سير البناء', () {
    test('ما بيعدّي بناءً غير متحقَّق منه', () {
      final wf = gameWorkflow('calc-1');
      expect(wf.contains('refusing to publish an unverified build'), isTrue);
      expect(wf.contains('identity check skipped'), isFalse);
      expect(wf.contains('aapt2'), isTrue);
    });

    test('ما بيعرض تحذيرًا بدل الفشل عند غياب الـmanifest', () {
      final wf = gameWorkflow('calc-1');
      final verify = wf.substring(
          wf.indexOf('Verify the APK carries'), wf.indexOf('Name the artifacts'));
      expect(verify.contains('::warning::'), isFalse);
      expect(verify.contains('exit 1'), isTrue);
    });

    test('اسم الملف ما بينكتب لو المفتاح فاضي', () {
      final wf = gameWorkflow('calc-1');
      expect(wf.contains('has no usable slug'), isTrue);
    });
  });

  group('إخفاء المفاتيح من النص الأصلي', () {
    test('مفتاح المزوّد المضبوط بينحجب', () {
      final out = redactSecrets('Incorrect API key provided: sk-live-1234567890abcdef',
          secrets: ['sk-live-1234567890abcdef']);
      expect(out.contains('sk-live-1234567890abcdef'), isFalse);
      expect(out, contains('•••'));
    });

    test('أنماط المفاتيح المعروفة بتنحجب حتى بلا قائمة', () {
      const raw = 'key=sk-proj-abcdefghijklmnop Authorization: Bearer abcdefghijklmnop '
          'gem=AIzaSyA1234567890abcdefghijklmnopqrstu token=ghp_abcdefghijklmnopqrstuvwxyz';
      final out = redactSecrets(raw);
      expect(out.contains('sk-proj-abcdefghijklmnop'), isFalse);
      expect(out.contains('abcdefghijklmnop'), isFalse);
      expect(out.contains('AIzaSyA1234567890'), isFalse);
      expect(out.contains('ghp_abcdefghijklmnop'), isFalse);
    });

    test('نص عادي ما بينلمس', () {
      const raw = 'HTTP 429 — Rate limit reached. Please try again in 32s.';
      expect(redactSecrets(raw), raw);
    });
  });
}
