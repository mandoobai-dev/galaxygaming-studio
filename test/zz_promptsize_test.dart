import "dart:io";
import 'package:game_studio/engine.dart';
import 'package:game_studio/kind.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/l10n.dart';

void main() {
  // ignore: avoid_print
  appLanguage = 'en';
  final p = Project.create('Scientific Calculator', 'A full scientific calculator with history and memory.', type: ProjectType.app);
  final dept = departmentFor(ProjectType.app, 'code')!;
  final sys = dept.systemPrompt;
  final user = buildUserPrompt(dept, p, const []);
  stdout.writeln('system_chars=${sys.length} user_chars=${user.length} total_chars=${sys.length + user.length}');
  stdout.writeln('approx_tokens_total=${((sys.length + user.length) / 4).round()}');
}
