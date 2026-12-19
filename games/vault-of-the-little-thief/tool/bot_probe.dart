// Headless playtester probe: `dart run tool/bot_probe.dart [from] [to]`
// Prints one line per level and a summary. Exit code 1 on any failure
// (incomplete, death, or missed treasure).
// ignore_for_file: avoid_relative_lib_imports, avoid_print
import 'dart:io';

import '../lib/engine/level_generator.dart';
import '../lib/engine/levels.dart';
import '../test/support/bot.dart';

void main(List<String> args) {
  final from = args.isNotEmpty ? int.parse(args[0]) : 1;
  final to = args.length > 1 ? int.parse(args[1]) : 200;
  final verbose = args.contains('-v');
  var failures = 0;
  var totalSeconds = 0.0;
  var maxSeconds = 0.0;
  var minGoldRatio = 1.0;
  for (var id = from; id <= to; id++) {
    final level = allLevels[id - 1];
    final result = runBotOn(level);
    totalSeconds += result.seconds;
    if (result.seconds > maxSeconds) maxSeconds = result.seconds;
    final ratio = result.gold / level.totalGold;
    if (ratio < minGoldRatio) minGoldRatio = ratio;
    final ok = result.completed &&
        result.deaths == 0 &&
        result.treasures == level.totalTreasures;
    if (!ok) failures++;
    if (verbose || !ok) {
      final gen = id >= 4 ? generateLevel(id) : null;
      print('L$id "${level.name}" ${gen?.archetype ?? 'hand'}'
          '${gen?.mirrored == true ? ' mirrored' : ''} '
          'attempts=${gen?.attempts ?? '-'}: $result '
          'gold ${result.gold}/${level.totalGold} '
          'treasures ${result.treasures}/${level.totalTreasures}');
      if (!ok && verbose) print(result.trace.join('\n'));
    }
  }
  print('--- ${to - from + 1} levels, failures=$failures, '
      'avg ${totalSeconds / (to - from + 1)}s, max ${maxSeconds}s, '
      'min gold ratio ${minGoldRatio.toStringAsFixed(2)}');
  if (failures > 0) exitCode = 1;
}
