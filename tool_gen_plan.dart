import 'dart:io';
import 'package:game_studio/github.dart';

void main() {
  final code = '```dart\n${File('/tmp/shotdemo/main.dart').readAsStringSync()}\n```';
  final plan = planRepoFiles(code, 'shotdemo');
  if (!plan.ok) {
    stderr.writeln('plan failed: ${plan.error}');
    exit(1);
  }
  for (final e in plan.files.entries) {
    final f = File('/tmp/shotplan/${e.key}');
    f.parent.createSync(recursive: true);
    f.writeAsStringSync(e.value);
  }
  stdout.writeln('files: ${plan.files.keys.join(', ')}');
}
