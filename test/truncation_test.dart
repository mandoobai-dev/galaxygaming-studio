// الرد المقطوع: نكتشفه، نكمله، وإن لم يكتمل نفشل بدل أن نخزّن ملفًا ناقصًا.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class _Fake implements Transport {
  _Fake(this.replies);
  final List<String> replies;
  int calls = 0;

  @override
  Future<HttpResult> post(String url, Map<String, String> headers, String body) async {
    final r = replies[calls < replies.length ? calls : replies.length - 1];
    calls++;
    return HttpResult(200, jsonEncode({
      'choices': [
        {
          'message': {'content': r}
        }
      ]
    }));
  }

  @override
  Future<HttpResult> get(String u, Map<String, String> h) async =>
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

ProviderConfig _cfg() => const ProviderConfig(
      kind: ProviderKind.custom,
      apiKey: 'test',
      model: 'test-model',
      baseUrl: 'https://example.invalid/v1',
    );

void main() {
  test('بلوك كود غير مغلق = رد مقطوع', () {
    expect(looksTruncated('قبل\n```dart\nvoid main() {}\n'), isTrue);
  });

  test('أقواس غير متوازنة داخل بلوك مغلق = رد مقطوع', () {
    expect(looksTruncated('```dart\nvoid main() {\n  if (x) {\n```'), isTrue);
  });

  test('رد كامل ومتوازن ليس مقطوعًا', () {
    const ok = '```dart\nvoid main() {\n  run();\n}\n```\nتم.';
    expect(looksTruncated(ok), isFalse);
  });

  test('الرد المقطوع يُكمَل ويُحسب عدد المرات', () async {
    final t = _Fake([
      '```dart\nvoid main() {\n  run();',
      '\n}\n```',
    ]);
    final res = await completeLong(t, _cfg(), 'sys', 'user');
    expect(res.complete, isTrue);
    expect(res.passes, 2);
    expect(res.text.contains('run();'), isTrue);
    expect(res.text.trim().endsWith('```'), isTrue);
    expect(t.calls, 2);
  });

  test('رد يبقى مقطوعًا بعد المحاولات = complete=false', () async {
    final t = _Fake(['```dart\nvoid main() {']);
    final res = await completeLong(t, _cfg(), 'sys', 'user', maxPasses: 3);
    expect(res.complete, isFalse);
    expect(res.passes, 3);
    expect(t.calls, 3);
  });

  test('رد كامل من أول مرة = pass واحدة وبلا طلب إضافي', () async {
    final t = _Fake(['```dart\nvoid main() {}\n```']);
    final res = await completeLong(t, _cfg(), 'sys', 'user');
    expect(res.complete, isTrue);
    expect(res.passes, 1);
    expect(t.calls, 1);
  });
}
