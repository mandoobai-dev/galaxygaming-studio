import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/ui/project_page.dart';

import 'ui_harness.dart';

class CountingTransport implements Transport {
  int posts = 0;
  String _reply(String url) {
    if (url.contains('anthropic')) {
      return '{"content":[{"type":"text","text":"مخرج"}]}';
    }
    if (url.contains('generativelanguage')) {
      return '{"candidates":[{"content":{"parts":[{"text":"مخرج"}]}}]}';
    }
    return '{"choices":[{"message":{"content":"مخرج"}}]}';
  }

  @override
  Future<HttpResult> post(String url, Map<String, String> headers, String body) async {
    posts++;
    return HttpResult(200, _reply(url));
  }

  @override
  Future<HttpResult> get(String url, Map<String, String> headers) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String url, Map<String, String> headers, String body) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String url, Map<String, String> headers, String body) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> getOnce(String url, Map<String, String> headers) async =>
      HttpResult(200, '{}');
}

StudioSettings _ready() => StudioSettings.defaults().copyWith(
      providers: {
        for (final k in ProviderKind.values)
          k: ProviderConfig(
            kind: k,
            apiKey: 'demo',
            model: 'demo-model',
            baseUrl: k == ProviderKind.custom
                ? 'https://api.example.com/v1'
                : '',
          ),
      },
    );

void main() {
  test('الوقف بين الأقسام يمنع أي طلب جديد', () async {
    final t = CountingTransport();
    final engine = StudioEngine(t);
    final p = Project.create('برج الأرقام', 'لعبة قصيرة بجولة واحدة.');
    var seen = 0;
    final out = await engine.run(p, _ready(),
        shouldStop: () => seen >= 1,
        onCall: (k, e) {
      if (e == null) seen++;
    });
    expect(t.posts, 1, reason: 'قسم واحد فقط ينصرف، والباقي ما ينلمس');
    expect(out.stages.where((s) => s.status == StageStatus.done).length, 1);
    expect(out.stages.where((s) => s.status == StageStatus.pending).length, 4);
  });

  test('بلا وقف يمشي على كل الأقسام', () async {
    final t = CountingTransport();
    final engine = StudioEngine(t);
    final out = await engine.run(
        Project.create('برج الأرقام', 'لعبة قصيرة.'), _ready());
    expect(t.posts, departments.length);
    expect(out.stages.every((s) => s.status == StageStatus.done), isTrue);
  });

  testWidgets('زر «وقف» يظهر أثناء التشغيل ويطلب الوقف', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 1400);
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    final p = Project.create('برج الأرقام', 'لعبة قصيرة.');
    await tester.pumpWidget(
        renderWrap(state, ProjectPage(project: p, debugRunning: true)));
    await tester.pump(const Duration(milliseconds: 200));
    final stop = find.widgetWithText(OutlinedButton, 'وقف');
    expect(stop, findsOneWidget);
    await tester.tap(stop);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('سيتوقّف بعد القسم الحالي…'), findsOneWidget);
  });
}
