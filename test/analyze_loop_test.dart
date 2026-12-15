// dart analyze قبل البناء: أخطاؤه ترجع ملاحظة إصلاح تلقائية لقسم البرمجة.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

const _log = '''
2026-12-15T05:01:11.0000000Z ##[group]Run dart analyze
2026-12-15T05:01:19.0000000Z Analyzing lib...
2026-12-15T05:01:19.0000000Z   error • Undefined name 'GameState' • lib/main.dart:7:9 • undefined_identifier
2026-12-15T05:01:19.0000000Z   error • The method 'collect' isn't defined for the type 'int' • lib/ui/hud.dart:21:14 • undefined_method
2026-12-15T05:01:19.0000000Z 2 issues found.
2026-12-15T05:01:20.0000000Z ##[error]Process completed with exit code 3.
''';

class Fix2 implements Transport {
  final List<String> bodies = [];
  @override
  Future<HttpResult> post(String u, Map<String, String> h, String b) async {
    bodies.add(b);
    const reply = '''
### lib/main.dart
```dart
import 'game_state.dart';

void main() { final g = GameState(); g.collect(); }
```

### lib/game_state.dart
```dart
class GameState { int relics = 0; void collect() => relics++; }
```
''';
    if (u.contains('anthropic')) {
      return HttpResult(
          200, '{"content":[{"type":"text","text":${jsonEncode(reply)}}]}');
    }
    return HttpResult(
        200, '{"choices":[{"message":{"content":${jsonEncode(reply)}}}]}');
  }

  @override
  Future<HttpResult> get(String u, Map<String, String> h) async =>
      const HttpResult(200, '{}');
  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      const HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async =>
      const HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async =>
      const HttpResult(200, '{}');
}

StudioSettings _keys() {
  final s = StudioSettings.defaults();
  return s.copyWith(providers: {
    for (final k in ProviderKind.values)
      k: ProviderConfig(
          kind: k, apiKey: 'sk-test-1234567890', model: 'm-1', baseUrl: ''),
  });
}

void main() {
  test('سير العمل يشغّل dart analyze قبل البناء ويوقف البناء على خطئه', () {
    final plan = planRepoFiles(
        '```dart\nvoid main() => runApp(const App());\n```', 'probe');
    final wf = plan.files[plan.workflowPath]!;
    expect(wf, contains('dart analyze --no-fatal-warnings lib'));
    expect(wf, isNot(contains('--fatal-infos=')),
        reason: 'dart analyze لا يقبل قيمة لـ--fatal-infos؛ قيمة تُفشل الخطوة بالكود 64 قبل أي تحليل');
    expect(wf, contains('needs: analyze'));
    expect(wf.indexOf('dart analyze'), lessThan(wf.indexOf('flutter build apk')));
  });

  test('أخطاء المحلّل تُقرأ من سجل GitHub كملاحظة إصلاح', () {
    final note = analyzeNoteFromLog(_log);
    expect(note, contains('lib/main.dart:7:9'));
    expect(note, contains('Undefined name'));
    expect(note, contains('lib/ui/hud.dart:21:14'));
    expect(note, contains('أصلح كل خطأ'));
    expect(note, isNot(contains('2026-12-15T')));
  });

  test('سجل فشل ليس من المحلّل لا يولّد ملاحظة كاذبة', () {
    const other = '''
2026-12-15T05:00:00.0000000Z ##[error]Process completed with exit code 1.
2026-12-15T05:00:00.0000000Z Gradle task assembleRelease failed.
''';
    expect(analyzeNoteFromLog(other), isEmpty);
    expect(analyzeNoteFromLog(''), isEmpty);
  });

  test('قسم البرمجة يعيد الكتابة على أخطاء المحلّل ويحفظ الملفات', () async {
    final rec = Fix2();
    var p = Project.create('لعبة', 'فكرة');
    p = p.withStage(const StageRun(
        deptId: 'code',
        status: StageStatus.done,
        output: '### lib/main.dart\n```dart\nvoid main() {}\n```'));
    final note = analyzeNoteFromLog(_log);
    final out = await StudioEngine(rec)
        .reviseWithNote(p, _keys(), 'code', note);
    expect(rec.bodies.length, 1);
    expect(rec.bodies.first, contains('Undefined name'));
    expect(rec.bodies.first, contains('### lib/main.dart'));
    final code = out.stages.firstWhere((s) => s.deptId == 'code');
    expect(code.status, StageStatus.done);
    expect(code.output, contains('class GameState'));
  });

  test('حلقة الإصلاح تستمر حتى صفر أخطاء، وتتوقف بسقف ورسالة واضحة', () {
    const note = 'main.dart:128:33 - The argument type num can not be assigned';
    expect(shouldAutoFixAgain(0, note), isTrue);
    expect(shouldAutoFixAgain(autoFixMaxPasses - 1, note), isTrue);
    expect(shouldAutoFixAgain(autoFixMaxPasses, note), isFalse,
        reason: 'بعد السقف نتوقف ونطلب تدخّلًا');
    expect(shouldAutoFixAgain(0, '   '), isFalse,
        reason: 'سجل فشل بلا أخطاء محلّل لا يولّد إصلاحًا');

    final msg = autoFixExhaustedMessage(note);
    expect(msg, contains('$autoFixMaxPasses'));
    expect(msg, contains('128:33'));
    expect(msg, contains('حلّل الفشل'));
  });
}
