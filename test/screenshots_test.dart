import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/github.dart';

const _code = '''
هذا كود المشروع:

```dart
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: Text('x')));
```
''';

void main() {
  test('سير العمل يبني نسخة ويب ويصوّرها بكروم بلا واجهة', () {
    final plan = planRepoFiles(_code, 'burj');
    final wf = plan.files[plan.workflowPath]!;
    expect(wf, contains('flutter build web --release'));
    expect(wf, contains('--platforms=web'),
        reason: 'المشروع يبدأ بأندرويد فقط، فلازم نهيّئ الويب قبل البناء');
    expect(wf, contains('tool/screenshot.mjs'));
    expect(wf, contains('puppeteer-core'));
    expect(wf, contains('screenshots/*.png'), reason: 'الصور تنزل مع الإصدار');
    expect(wf, contains('git add screenshots'));
  });

  test('سكربت التصوير يُسلَّم مع المشروع ويصوّر بمقاس تلفون', () {
    final plan = planRepoFiles(_code, 'burj');
    final script = plan.files['games/burj/tool/screenshot.mjs'];
    expect(script, isNotNull);
    expect(script, contains('deviceScaleFactor: 3'));
    expect(script, contains('width: 360'));
    expect(script, contains('phone-1.png'));
    expect(script, contains('process.exit(2)'),
        reason: 'أي خطأ بصفحة اللعبة يفشل التصوير بدل صورة كاذبة');
  });

  test('كود ناقص لا يولّد سير عمل', () {
    final plan = planRepoFiles('لا يوجد كود هنا', 'burj');
    expect(plan.ok, isFalse);
  });
}
