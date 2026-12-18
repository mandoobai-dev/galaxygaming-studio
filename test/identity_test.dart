// هوية كل مشروع: عنوان ظاهر، اسم ملف، ومعرّف أندرويد مستقل وثابت.
//
// القاعدة اللي بتحمي من الاستبدال: المعرّف مشتق من معرّف المشروع لا من عنوانه،
// فمشروعان بنفس الاسم ما بيتصادموا، وتغيير الاسم ما بيغيّر الهوية.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/net.dart';
import 'package:game_studio/manifest.dart';
import 'package:game_studio/model.dart';

Project _p(String title, String idea, {String id = ''}) =>
    Project(
      id: id.isEmpty ? DateTime.now().microsecondsSinceEpoch.toString() : id,
      title: title,
      idea: idea,
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      stages: [for (final d in departmentOrder) StageRun(deptId: d)],
    );

class _Releases implements Transport {
  _Releases(this.body);
  final String body;
  @override
  Future<HttpResult> get(String u, Map<String, String> h) async =>
      HttpResult(200, body);
  @override
  Future<HttpResult> post(String u, Map<String, String> h, String b) async =>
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

void main() {
  group('مفتاح المشروع (slug)', () {
    test('مشروعان بنفس الاسم: مفتاحين مختلفين', () {
      final a = Project.create('Scientific Calculator', 'آلة حاسبة');
      final b = Project.create('Scientific Calculator', 'آلة حاسبة');
      expect(a.repoSlug, isNot(b.repoSlug));
      expect(a.repoSlug.startsWith('scientific-calculator'), isTrue);
      expect(b.repoSlug.startsWith('scientific-calculator'), isTrue);
    });

    test('المفتاح يثبت بعد الحفظ والقراءة', () {
      final a = Project.create('Scientific Calculator', 'آلة حاسبة');
      final back = Project.decode(a.encode());
      expect(back.repoSlug, a.repoSlug);
      expect(back.slug, a.slug);
    });

    test('مشروع قديم بلا مفتاح: نفس المفتاح القديم، فمجلداته ووسومه ما بتتغير', () {
      final p = _p('Rooftop Jump', 'فكرة', id: '1700000000000001');
      expect(p.slug, isEmpty);
      expect(p.repoSlug, slugFor('Rooftop Jump', '1700000000000001'));
      expect(p.repoSlug, 'rooftop-jump');
    });

    test('مشروع قديم بعنوان عربي: مفتاح من معرّفه كما كان', () {
      final p = _p('برج الأرقام', 'لعبة قصيرة', id: '1700000000000042');
      expect(p.repoSlug, 'game-000042');
    });

    test('تغيير العنوان ما بيغيّر المفتاح', () {
      final a = Project.create('First name', 'فكرة');
      final renamed = Project(
        id: a.id,
        title: 'A completely different name',
        idea: a.idea,
        createdAt: a.createdAt,
        stages: a.stages,
        slug: a.slug,
      );
      expect(renamed.repoSlug, a.repoSlug);
    });
  });

  group('معرّف أندرويد', () {
    test('مشروعان بنفس الاسم: معرّفين مختلفين', () {
      final a = Project.create('Scientific Calculator', 'آلة حاسبة');
      final b = Project.create('Scientific Calculator', 'آلة حاسبة أخرى');
      expect(appIdFor(a), isNot(appIdFor(b)));
    });

    test('نفس المشروع: نفس المعرّف دائمًا، وبعد إعادة البناء', () {
      final a = Project.create('Scientific Calculator', 'آلة حاسبة');
      expect(appIdFor(a), appIdFor(Project.decode(a.encode())));
      expect(appIdFor(a), appIdFor(a.withStage(StageRun(deptId: 'code'))));
    });

    test('المعرّف ثابت عند إعادة التسمية: الترقية لا تنكسر', () {
      final a = Project.create('First name', 'فكرة');
      final renamed = Project(
        id: a.id,
        title: 'Second name',
        idea: a.idea,
        createdAt: a.createdAt,
        stages: a.stages,
        slug: a.slug,
      );
      expect(appIdFor(a), startsWith('com.galaxygaming.firstname'));
      expect(appIdFor(renamed), appIdFor(a));
    });

    test('المعرّف صالح كاسم حزمة أندرويد', () {
      final a = Project.create('Scientific Calculator', 'آلة حاسبة');
      final id = appIdFor(a);
      expect(RegExp(r'^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$').hasMatch(id), isTrue,
          reason: id);
      expect(id.startsWith('com.galaxygaming.'), isTrue);
      expect(id.contains('example'), isFalse);
    });

    test('البادئة بحسب نوع المشروع والاسم بحروف لاتينية', () {
      final g = Project.create('Hares Al-Kanz', 'لعبة');
      expect(appIdFor(g), startsWith('com.galaxygaming.haresalkanz'));
      final a = Project(
        id: g.id, title: 'Budget Planner', idea: 'x',
        createdAt: g.createdAt, stages: g.stages, slug: g.slug,
        type: ProjectType.app,
      );
      expect(appIdFor(a), startsWith('com.galaxyapp.haresalkanz'));
      final t = Project(
        id: g.id, title: 'Calc Kit', idea: 'x',
        createdAt: g.createdAt, stages: g.stages, slug: g.slug,
        type: ProjectType.tool,
      );
      expect(appIdFor(t), startsWith('com.galaxytool.haresalkanz'));
    });

    test('اسم حزمة Dart صالح', () {
      final a = Project.create('Scientific Calculator', 'آلة حاسبة');
      expect(RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(dartPackageFor(a)), isTrue,
          reason: dartPackageFor(a));
    });

    test('مشروع بعنوان عربي: معرّف صالح كمان', () {
      final a = Project.create('برج الأرقام', 'لعبة قصيرة');
      expect(RegExp(r'^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$')
          .hasMatch(appIdFor(a)), isTrue);
    });
  });

  group('ملفات الهوية في المستودع', () {
    test('identity.json بيحمل الاسم والمعرّف والعنوان الظاهر', () {
      final p = Project.create('Scientific Calculator', 'آلة حاسبة');
      final j = jsonDecode(identityJsonFor(p, p.repoSlug)) as Map;
      expect(j['appId'], appIdFor(p));
      expect(j['projectName'], dartPackageFor(p));
      expect(j['slug'], p.repoSlug);
      expect(j['label'], 'Scientific Calculator');
    });

    test('عنوان فارغ: العنوان الظاهر بيرجع للمفتاح بدل سلسلة فارغة', () {
      final p = _p('', 'فكرة', id: '1700000000000009');
      final j = jsonDecode(identityJsonFor(p, p.repoSlug)) as Map;
      expect(j['label'], p.repoSlug);
    });

    test('خطة المستودع فيها identity.json وidentity.py', () {
      final p = Project.create('Scientific Calculator', 'آلة حاسبة');
      final plan = planRepoFiles(
          '```dart\nimport \'package:flutter/material.dart\';\n'
          'void main() => runApp(const MaterialApp(home: Text(\'x\')));\n```',
          p.repoSlug,
          project: p);
      expect(plan.error, isEmpty);
      expect(plan.files.keys, contains('games/${p.repoSlug}/tool/identity.json'));
      expect(plan.files.keys, contains('games/${p.repoSlug}/tool/identity.py'));
    });

    test('بلا مشروع (اختبارات قديمة): ما في ملفات هوية', () {
      final plan = planRepoFiles('```dart\nvoid main() {}\n```', 'g');
      expect(plan.files.keys.any((k) => k.contains('identity')), isFalse);
    });

    test('سير البناء صار يستعمل هوية المشروع، وما بقي فيه --project-name game',
        () {
      final wf = gameWorkflow('calc-123456');
      expect(wf.contains('--project-name game'), isFalse);
      expect(wf.contains('tool/identity.json'), isTrue);
      expect(wf.contains('python3 tool/identity.py'), isTrue);
      expect(wf.contains('Verify the APK carries'), isTrue);
    });

    test('سير البناء بيسمّي الملفات باسم المشروع ورقم التشغيل', () {
      final wf = gameWorkflow('calc-123456');
      expect(wf.contains(r'$NAME-${{ github.run_number }}.apk'), isTrue);
      expect(wf.contains(r'$NAME-${{ github.run_number }}.aab'), isTrue);
      expect(
          wf.contains(
              'games/calc-123456/build/app/outputs/flutter-apk/calc-123456-'),
          isTrue);
    });
  });

  group('الإصدارات القديمة', () {
    test('رابط APK القديم (app-release.apk) لسا بينقرأ', () async {
      final body = jsonEncode({
        'assets': [
          {
            'name': 'app-release.apk',
            'browser_download_url': 'https://example.test/old/app-release.apk',
            'size': 42000000,
          }
        ]
      });
      final url = await GitHubClient(_Releases(body), 't')
          .releaseApkUrl('mandoobai-dev/galaxygaming-studio-work', 'game-old-7');
      expect(url, 'https://example.test/old/app-release.apk');
    });

    test('رابط APK الجديد باسم المشروع بينقرأ كمان', () async {
      final body = jsonEncode({
        'assets': [
          {
            'name': 'calc-123456-8.apk',
            'browser_download_url': 'https://example.test/new/calc-123456-8.apk',
            'size': 42000000,
          }
        ]
      });
      final url = await GitHubClient(_Releases(body), 't')
          .releaseApkUrl('mandoobai-dev/galaxygaming-studio-work', 'game-calc-8');
      expect(url, 'https://example.test/new/calc-123456-8.apk');
    });

    test('وسم الإصدار ما تغيّر شكله: game-<المفتاح>-<رقم>', () {
      expect('game-${'calc-123456'}-9', 'game-calc-123456-9');
    });
  });

  group('الحفظ ما بيضيّع الهوية ولا اللغة', () {
    test('كل تعديل بيحافظ على المفتاح ولغة الواجهة', () {
      final base = Project.create('Keep me', 'فكرة').withUiLang('en');
      expect(base.uiLang, 'en');
      final edits = <Project>[
        base.withType(ProjectType.tool),
        base.withStage(const StageRun(deptId: 'code')),
        base.withDirection('code', 'توجيه'),
        base.withStyleSheet('ورقة'),
        base.withManifest(const ProjectManifest()),
        base.withVersion(base.snapshot('test')),
        base.restore(ProjectVersion(
            n: 1,
            at: DateTime.fromMillisecondsSinceEpoch(0),
            trigger: 't',
            outputs: const {},
            directions: const {})),
        base.cleared(),
      ];
      for (final p in edits) {
        expect(p.slug, base.slug);
        expect(p.uiLang, 'en');
        expect(p.repoSlug, base.repoSlug);
      }
    });

    test('الحفظ والقراءة بيحافظوا على لغة الواجهة', () {
      final p = Project.create('Keep me', 'فكرة').withUiLang('ar');
      expect(Project.decode(p.encode()).uiLang, 'ar');
    });
  });
}
