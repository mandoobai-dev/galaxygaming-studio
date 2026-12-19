// ignore_for_file: avoid_relative_lib_imports, avoid_print
// Headless bot probe: `dart run tool/bot_probe.dart [levelId]`
// Prints the result and, on failure, the last trace lines.
import '../lib/engine/levels.dart';
import '../test/support/bot.dart';

void main(List<String> args) {
  final only = args.isEmpty ? null : int.tryParse(args.first);
  for (final level in allLevels) {
    if (only != null && level.id != only) continue;
    final r = runBotOn(level);
    print('Level ${level.id} "${level.name}": $r '
        '(gold ${r.gold}/${level.totalGold}, '
        'treasures ${r.treasures}/${level.totalTreasures})');
    if (!r.completed) {
      for (final line in r.trace) {
        print('  $line');
      }
    }
  }
}
