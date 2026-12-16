// فحص التحديث والسطر اللي بيبيّن رقم البناء: نفس الإصدار، أحدث، ومجهول.
//
// الخطأ اللي منعكس: الوسم studio-45 هو رقم تشغيل GitHub، والتطبيق كان يقارنه
// برقم مكتوب في الكود (٢٦) فيطلّع «في نسخة أحدث» وهو على أحدث نسخة. الحل:
// الرقم الظاهر والمقارن هو الرقم اللي انبنى فيه الـAPK فعلًا.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/l10n.dart';
import 'package:game_studio/main.dart';
import 'package:game_studio/net.dart';
import 'package:game_studio/update.dart';

class _Releases implements Transport {
  _Releases(this.res);
  final HttpResult res;

  @override
  Future<HttpResult> get(String url, Map<String, String> headers) async => res;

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

String _list(List<Map<String, Object>> releases) => jsonEncode(releases);

Map<String, Object> _rel(String tag, {int n = 45}) => {
      'tag_name': tag,
      'html_url': 'https://github.com/mandroob/releases/tag/$tag',
      'id': n,
    };

void main() {
  group('فحص التحديث', () {
    test('نفس رقم البناء: ما في تنبيه', () async {
      final t = _Releases(HttpResult(200, _list([_rel('studio-45')])));
      final info = await checkForUpdate(t, currentBuild: 45);
      expect(info, isNull);
    });

    test('أحدث: تنبيه بالوسم والرابط', () async {
      final t = _Releases(HttpResult(200, _list([_rel('studio-46')])));
      final info = await checkForUpdate(t, currentBuild: 45);
      expect(info, isNotNull);
      expect(info!.tag, 'studio-46');
      expect(info.build, 46);
      expect(info.url, contains('studio-46'));
    });

    test('عدة إصدارات: بياخذ الأعلى', () async {
      final t = _Releases(
          HttpResult(200, _list([_rel('studio-46'), _rel('studio-49'), _rel('studio-45')])));
      final info = await checkForUpdate(t, currentBuild: 45);
      expect(info!.build, 49);
    });

    test('وسم بلا رقم: مجهول، وما في تنبيه', () async {
      final t = _Releases(
          HttpResult(200, _list([_rel('nightly'), _rel('studio-'), _rel('v2.0')])));
      expect(await checkForUpdate(t, currentBuild: 45), isNull);
    });

    test('رد مش JSON: مجهول، وما في تنبيه', () async {
      final t = _Releases(const HttpResult(200, '<html>oops</html>'));
      expect(await checkForUpdate(t, currentBuild: 45), isNull);
    });

    test('رد مش 200: مجهول، وما في تنبيه', () async {
      final t = _Releases(const HttpResult(500, '{}'));
      expect(await checkForUpdate(t, currentBuild: 45), isNull);
    });

    test('قائمة فارغة: ما في تنبيه', () async {
      final t = _Releases(const HttpResult(200, '[]'));
      expect(await checkForUpdate(t, currentBuild: 45), isNull);
    });

    test('رقم الوسم بيتقرأ من studio-<رقم>', () {
      expect(buildFromTag('studio-45'), 45);
      expect(buildFromTag('studio-0045'), 45);
      expect(buildFromTag('game-calc-3'), 0);
      expect(buildFromTag(''), 0);
    });
  });

  group('سطر البناء الظاهر', () {
    tearDown(() => appLanguage = 'ar');

    test('الرقم هو رقم البناء الحقيقي، مش رقم قديم مكتوب', () {
      expect(kCompiledBuild, kBuildNumber,
          reason: 'بلا --dart-define بيرجع رقم pubspec');
      expect(buildLine(), contains(numText(kBuildNumber)));
      expect(buildLine().contains('٢٥'), isFalse,
          reason: 'السطر القديم كان بيقول بناء ٢٥');
    });

    test('بالإنجليزي بيتحوّل', () {
      appLanguage = 'en';
      expect(buildLine(), startsWith('Build $kBuildNumber'));
      expect(buildLine(), contains('15 December 2026'));
    });

    test('رقم البناء الظاهر هو اللي بيتقارن مع الإصدارات', () async {
      // نفس رقم البناء الحقيقي = ما في تنبيه، حتى لو في إصدار برقم وسم أعلى
      // من رقم مكتوب بالكود.
      final t = _Releases(HttpResult(200, _list([_rel('studio-$kCompiledBuild')])));
      expect(await checkForUpdate(t, currentBuild: kCompiledBuild), isNull);
    });
  });
}
