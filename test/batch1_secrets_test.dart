// اختبارات بذرة الدفعة ١ (أسرار وبيانات) من مراجعة 2026-12-18:
// مفاتيح الاحتياطي لا تسافر، فحص خصوصية قبل الحفظ على GitHub، مسح كلي
// حقيقي، عزل البيانات التالفة، إخفاء أسرار كامل، HTTPS لكل الأفعال،
// ومفتاح Gemini في الترويسة لا في الرابط. كل القيم هنا وهمية.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart' show buildLogForDisplay;
import 'package:game_studio/github.dart';
import 'package:game_studio/lock.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';
import 'package:game_studio/apk_to_phone.dart' show downloadToFile;
import 'package:game_studio/report.dart';
import 'package:game_studio/security.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/ui/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _fakeCf = 'FAKE-CF-SECRET-0123456789abcdef';
const _fakeZai = 'FAKE-ZAI-SECRET-0123456789abcdef';
const _fakeGh = 'FAKE-GH-SECRET-0123456789abcdef';

Project _projectWithFallbackKeys() {
  final base = Project.create('لعبة', 'فكرة');
  return Project(
    id: base.id,
    title: base.title,
    idea: base.idea,
    createdAt: base.createdAt,
    stages: base.stages,
    fallbacks: const [
      FallbackProvider(
          name: 'Cloudflare Workers AI',
          baseUrl: 'https://api.cloudflare.com/client/v4/accounts/X/ai/v1',
          model: 'm',
          apiKey: _fakeCf),
      FallbackProvider(
          name: 'Z.AI GLM',
          baseUrl: 'https://api.z.ai/api/paas/v4',
          model: 'm',
          apiKey: _fakeZai),
    ],
  );
}

class _GhPublic implements Transport {
  final List<String> writes = [];
  @override
  Future<HttpResult> get(String url, Map<String, String> h) async =>
      HttpResult(200, '{"private": false}');
  @override
  Future<HttpResult> post(String url, Map<String, String> h, String b) async {
    writes.add(url);
    return HttpResult(201, '{}');
  }

  @override
  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async {
    writes.add(u);
    return HttpResult(200, '{}');
  }

  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async {
    writes.add(u);
    return HttpResult(200, '{}');
  }
}

void main() {
  group('مفاتيح الاحتياطي لا تسافر داخل ملف المشروع', () {
    test('encode (GitHub/تصدير/حافظة) بلا مفاتيح، والحفظ المحلي كامل', () {
      final p = _projectWithFallbackKeys();
      final external = p.encode();
      expect(external.contains(_fakeCf), isFalse);
      expect(external.contains(_fakeZai), isFalse);
      // بنية الاحتياطي تبقى (الاسم/العنوان/الموديل) والمفتاح فارغ.
      final back = Project.decode(external);
      expect(back.fallbacks.length, 2);
      expect(back.fallbacks.every((f) => f.apiKey.isEmpty), isTrue);
      // الحفظ المحلي داخل الهاتف لا يفقد شيئًا.
      expect(jsonEncode(p.toJson()).contains(_fakeCf), isTrue);
    });

    test('استيراد ملف قديم فيه مفاتيح: تُصفَّر ولا تُحيا', () {
      final oldExport = jsonEncode(_projectWithFallbackKeys().toJson());
      expect(oldExport.contains(_fakeCf), isTrue);
      final imported = Project.decode(oldExport);
      expect(imported.fallbacks.every((f) => f.apiKey.isEmpty), isTrue);
      expect(imported.encode().contains(_fakeCf), isFalse);
    });

    test('خطة البناء تعقّم ملف المشروع ولو مُرّر نصًا جاهزًا بمفاتيح', () {
      final p = _projectWithFallbackKeys();
      const code = '```dart\nvoid main() { runApp(Container()); }\n```';
      final fromString = planRepoFiles(code, 'demo',
          projectJson: jsonEncode(p.toJson()));
      expect(fromString.files['projects/demo.json']!.contains(_fakeCf),
          isFalse);
      final fromProject = planRepoFiles(code, 'demo',
          projectJson: jsonEncode(p.toJson()), project: p);
      expect(fromProject.files['projects/demo.json']!.contains(_fakeZai),
          isFalse);
      // نص لا يُقرأ مشروعًا لا يُكتب كما هو.
      final garbage = planRepoFiles(code, 'demo', projectJson: 'not json $_fakeCf');
      expect(garbage.files.containsKey('projects/demo.json'), isFalse);
    });
  });

  group('فحص خصوصية المستودع قبل الحفظ على GitHub', () {
    test('مستودع عام: رفض واضح ولا كتابة', () async {
      final t = _GhPublic();
      await expectLater(
        GitHubClient(t, 'tok').resolveWorkRepo('me/games'),
        throwsA(predicate(
            (e) => e.toString().contains('عام') && e.toString().contains('me/games'))),
      );
      expect(t.writes, isEmpty);
    });
  });

  group('مسح كل البيانات يمسح فعلًا كل شيء', () {
    test('قفل وبلاغات وملفات وإعدادات ومشاريع ومفاتيح ونسخ معزولة',
        () async {
      SharedPreferences.setMockInitialValues({});
      final docs = await Directory.systemTemp.createTemp('batch1_wipe_');
      addTearDown(() async {
        if (await docs.exists()) await docs.delete(recursive: true);
      });
      final uploaded = File('${docs.path}/files/p1/note.txt');
      await uploaded.create(recursive: true);
      await uploaded.writeAsString('سر');
      final pack = File('${docs.path}/play/game/pack.zip');
      await pack.create(recursive: true);
      await pack.writeAsString('x');

      final app = AppState(StudioStore());
      await app.load();
      await app.upsertProject(Project.create('لعبة', 'فكرة'));
      await app.saveSettings(StudioSettings.defaults()
          .copyWith(cfToken: _fakeCf, zaiKey: _fakeZai));
      await LockStore().setPin('1234', biometric: true);
      await ReportStore().add(ReportRecord(
          id: 'r1',
          projectId: 'p1',
          projectTitle: 'لعبة',
          deptId: 'code',
          reason: 'سبب آخر',
          note: '',
          excerpt: 'x',
          at: DateTime(2026)));
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
          'studio.settings.v1.corrupt-backup', 'نسخة معزولة');

      await app.deleteAll(docsDir: docs);

      expect(app.projects, isEmpty);
      expect(app.settings.cfToken, isEmpty);
      expect(app.settings.zaiKey, isEmpty);
      expect(await LockStore().isEnabled(), isFalse);
      expect(await LockStore().verifyPin('1234'), isFalse);
      expect(await ReportStore().load(), isEmpty);
      expect(sp.getKeys(), isEmpty);
      expect(await Directory('${docs.path}/files').exists(), isFalse);
      expect(await Directory('${docs.path}/play').exists(), isFalse);
    });

    testWidgets('صفحة إعدادات حيّة لا تُحيي المفاتيح بعد المسح',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final app = AppState(StudioStore());
      await app.load();
      await app.saveSettings(
          StudioSettings.defaults().copyWith(cfToken: _fakeCf));
      await tester.pumpWidget(AppScope(
        state: app,
        child: const MaterialApp(
            home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(body: SettingsPage()))),
      ));
      await tester.pump();
      await tester.tap(find.text('التطبيق'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('امسح كل البيانات'), 300,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('امسح كل البيانات'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('امسح'));
      await tester.pumpAndSettle();
      expect(app.settings.cfToken, isEmpty);
      final sp = await SharedPreferences.getInstance();
      expect(sp.getString('studio.settings.v1'), isNull);
      // لا شريط حفظ «متسخ» يحمل القيم القديمة، والحقول أُعيد تحميلها فارغة:
      // أي حفظ لاحق يكتب الحالة الممسوحة لا المفاتيح القديمة.
      expect(find.text('تغييرات غير محفوظة'), findsNothing);
      final editors = tester
          .widgetList<EditableText>(find.byType(EditableText))
          .map((e) => e.controller.text);
      expect(editors.any((t) => t.contains(_fakeCf)), isFalse);
    });
  });

  group('بيانات تالفة لا تُمحى بصمت', () {
    test('إعدادات تالفة: عزل + رسالة + أول حفظ لا يمحو النسخة المعزولة',
        () async {
      const corrupt = '{"providers": "broken", "lang": "en"}';
      SharedPreferences.setMockInitialValues(
          {'studio.settings.v1': corrupt});
      final store = StudioStore();
      final app = AppState(store);
      await app.load();
      expect(app.dataNotice, isNotEmpty);
      expect(app.settings.language, 'en',
          reason: 'الحقول السليمة تُنقَذ');
      final sp = await SharedPreferences.getInstance();
      expect(sp.getString('studio.settings.v1.corrupt-backup'), corrupt);
      // أول حفظ لاحق لا يثبّت الضياع: النسخة المعزولة باقية.
      await app.saveSettings(StudioSettings.defaults());
      expect(sp.getString('studio.settings.v1.corrupt-backup'), corrupt);
    });

    test('مشروع تالف بين سليمين: السليم يبقى والأصل يُعزل', () async {
      final good = Project.create('سليمة', 'فكرة').toJson();
      final raw = jsonEncode([good, {'id': 42, 'stages': 'broken'}, 'x']);
      SharedPreferences.setMockInitialValues({'studio.projects.v1': raw});
      final store = StudioStore();
      final projects = await store.loadProjects();
      expect(projects.map((p) => p.title), ['سليمة']);
      expect(store.loadNotice, isNotEmpty);
      final sp = await SharedPreferences.getInstance();
      expect(sp.getString('studio.projects.v1.corrupt-backup'), raw);
    });

    test('مشاريع تالفة كليًا: قائمة فارغة مع عزل ورسالة، لا صمت', () async {
      SharedPreferences.setMockInitialValues(
          {'studio.projects.v1': '{not json'});
      final store = StudioStore();
      expect(await store.loadProjects(), isEmpty);
      expect(store.loadNotice, isNotEmpty);
      final sp = await SharedPreferences.getInstance();
      expect(sp.getString('studio.projects.v1.corrupt-backup'), '{not json');
    });
  });

  group('إخفاء الأسرار كامل', () {
    test('أنماط Cloudflare/Z.AI/GitHub والمخصصات والروابط وJSON', () {
      const zaiShape = '0123456789abcdef0123456789abcdef.FAKEsecret1234';
      final raw = 'cf=$_fakeCf zai=$zaiShape gh=github_pat_FAKE0123456789abcdef '
          'url=https://api.example.com/v1?key=$_fakeGh&x=1 '
          'hdr x-api-key: $_fakeCf x-goog-api-key: $_fakeZai '
          'json {"apiKey":"$_fakeCf","token":"$_fakeGh"} '
          'basic https://user:$_fakeGh@example.com/path';
      final out = redactSecrets(raw, secrets: [_fakeCf, _fakeZai, _fakeGh]);
      expect(out.contains(_fakeCf), isFalse);
      expect(out.contains(_fakeZai), isFalse);
      expect(out.contains(_fakeGh), isFalse);
      expect(out.contains(zaiShape), isFalse);
      expect(out.contains('github_pat_FAKE'), isFalse);
      expect(out, contains('•••'));
    });

    test('allSecrets يجمع المزوّدين والمخصصات والاحتياطي وتوكن GitHub', () {
      final s = StudioSettings.defaults().copyWith(
        cfToken: _fakeCf,
        zaiKey: _fakeZai,
        github: const GitHubConfig(token: _fakeGh, repo: 'me/games'),
        customs: const [
          CustomProvider(
              id: 'c1',
              name: 'X',
              baseUrl: 'https://api.example.com/v1',
              apiKey: 'FAKE-CUSTOM-SECRET-0123456789',
              model: 'm')
        ],
      );
      expect(s.allSecrets,
          containsAll([_fakeCf, _fakeZai, _fakeGh, 'FAKE-CUSTOM-SECRET-0123456789']));
      final shown = redactSecrets('فشل $_fakeCf و$_fakeGh',
          secrets: s.allSecrets);
      expect(shown.contains(_fakeCf), isFalse);
      expect(shown.contains(_fakeGh), isFalse);
    });

    test('ApiException وسجل البناء المعروض يُخفيان عند المصدر', () {
      final e = ApiException('رفض المفتاح $_fakeCf',
          raw: 'key=$_fakeGh Authorization: Bearer $_fakeCf');
      // الأنماط وحدها تخفي key=/Bearer؛ القيمة المضبوطة تُخفى عند العرض.
      expect(e.raw.contains(_fakeGh), isFalse);
      final log = buildLogForDisplay(
          'Error: token $_fakeGh failed\nline2',
          secrets: [_fakeGh]);
      expect(log.contains(_fakeGh), isFalse);
    });
  });

  group('HTTPS مفروض في كل الطلبات', () {
    test('كل الأفعال ترفض http قبل أي اتصال', () async {
      final t = IoTransport();
      const url = 'http://api.example.com/v1';
      await expectLater(t.get(url, const {}), throwsA(isA<ApiException>()));
      await expectLater(
          t.getOnce(url, const {}), throwsA(isA<ApiException>()));
      await expectLater(t.post(url, const {}, '{}'),
          throwsA(isA<ApiException>()));
      await expectLater(t.patch(url, const {}, '{}'),
          throwsA(isA<ApiException>()));
      await expectLater(
          t.put(url, const {}, '{}'), throwsA(isA<ApiException>()));
      expect(
          await downloadToFile(
              'http://example.com/a.png', File('/tmp/b4-http-refused.bin')),
          isFalse);
    });

    test('مفتاح Gemini في الترويسة لا في رابط الطلب', () {
      const cfg = ProviderConfig(
          kind: ProviderKind.gemini,
          apiKey: 'FAKE-GEMINI-KEY-0123456789',
          model: 'gemini-2.5-flash');
      final chat = buildChatRequest(cfg, 'نظام', 'سؤال');
      expect(chat.url.contains('FAKE-GEMINI'), isFalse);
      expect(chat.url.contains('key='), isFalse);
      expect(chat.headers['x-goog-api-key'], 'FAKE-GEMINI-KEY-0123456789');
      final models = buildModelsRequest(cfg);
      expect(models.url.contains('FAKE-GEMINI'), isFalse);
      expect(models.headers['x-goog-api-key'], 'FAKE-GEMINI-KEY-0123456789');
    });
  });
}
