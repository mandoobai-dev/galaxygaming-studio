// قسم البرمجة يرجّع عدة ملفات: التطبيق يكتبها كلها، والمسارات غير الآمنة تُرفض،
// والمخرج القديم (بلوك واحد) يبقى يعمل كما هو.
import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/model.dart';

const _multi = '''
هيكل المشروع:

### lib/main.dart
```dart
import 'package:flutter/material.dart';
import 'game_state.dart';

void main() => runApp(const App());
```

### lib/game_state.dart
```dart
class GameState {
  int relics = 0;
  void collect() => relics++;
}
```

### lib/ui/hud.dart
```dart
class Hud {
  const Hud();
}
```
''';

void main() {
  group('عدة ملفات', () {
    test('كل ملف مكتوب بمساره تحت مجلد اللعبة', () {
      final plan = planRepoFiles(_multi, 'rooftop');
      expect(plan.ok, isTrue);
      expect(plan.files['games/rooftop/lib/main.dart'], contains('runApp'));
      expect(plan.files['games/rooftop/lib/game_state.dart'],
          contains('class GameState'));
      expect(plan.files['games/rooftop/lib/ui/hud.dart'], contains('class Hud'));
    });

    test('المسار في سطر البلوك نفسه يُقبل أيضًا', () {
      const out = '```dart lib/main.dart\nvoid main() { }\n```\n'
          '```dart lib/level.dart\nclass Level {}\n```';
      final plan = planRepoFiles(out, 'g');
      expect(plan.ok, isTrue);
      expect(plan.files['games/g/lib/level.dart'], contains('class Level'));
    });

    test('مسارات غير آمنة تُرفض ولا تُكتب', () {
      expect(safeCodePath('../etc/x.dart'), isNull);
      expect(safeCodePath('/lib/x.dart'), isNull);
      expect(safeCodePath('lib/../../x.dart'), isNull);
      expect(safeCodePath('lib/x.txt'), isNull);
      expect(safeCodePath('main.dart'), isNull);
      expect(safeCodePath('lib/ui/hud.dart'), 'lib/ui/hud.dart');
    });

    test('بلوك واحد بلا مسار يبقى main.dart كما كان', () {
      const out = '```dart\nvoid main() => runApp(const App());\n```';
      final plan = planRepoFiles(out, 'g');
      expect(plan.ok, isTrue);
      expect(plan.files['games/g/lib/main.dart'], contains('runApp'));
    });

    test('عدة ملفات بلا main.dart: خطأ واضح لا كتابة ناقصة', () {
      const out = '### lib/a.dart\n```dart\nclass A {}\n```\n'
          '### lib/b.dart\n```dart\nclass B {}\n```';
      final plan = planRepoFiles(out, 'g');
      expect(plan.ok, isFalse);
      expect(plan.files, isEmpty);
      expect(plan.error, contains('main.dart'));
    });

    test('ملف واحد مسمّى غير main.dart يصير main.dart', () {
      const out = '### lib/game.dart\n```dart\nvoid main() { }\n```';
      final plan = planRepoFiles(out, 'g');
      expect(plan.ok, isTrue);
      expect(plan.files['games/g/lib/main.dart'], contains('void main'));
    });
  });

  group('المطالبة', () {
    test('قسم البرمجة يُطلب منه شكل الملفات المتعددة', () {
      final p = Project.create('لعبة', 'فكرة');
      final code = buildUserPrompt(departmentById('code')!, p, const []);
      expect(code, contains('### lib/main.dart'));
      expect(code, contains('عدة ملفات'));
    });

    test('بقية الأقسام ما تنطلب منها ملفات كود', () {
      final p = Project.create('لعبة', 'فكرة');
      final art = buildUserPrompt(departmentById('art')!, p, const []);
      expect(art, isNot(contains('### lib/main.dart')));
    });

    test('إعادة كتابة قسم البرمجة تحفظ نفس الصيغة', () {
      final p = Project.create('لعبة', 'فكرة');
      final rev = revisionPrompt(
          departmentById('code')!, p, '```dart\nvoid main(){}\n```', '- نقطة');
      expect(rev, contains('### lib/main.dart'));
    });
  });
}
