import 'package:flutter_test/flutter_test.dart';
// Relative import to match test/support/bot.dart (also runnable
// headlessly with plain `dart run tool/bot_probe.dart`).
// ignore: avoid_relative_lib_imports
import '../lib/engine/levels.dart';

import 'support/bot.dart';

/// The playtester bot proves every shipped level is completable
/// start-to-chest with the exact inputs a human produces.
void main() {
  for (final level in allLevels) {
    test('bot completes level ${level.id} "${level.name}" with no deaths', () {
      final result = runBotOn(level);
      // ignore: avoid_print
      print('Level ${level.id} "${level.name}": $result '
          '(gold ${result.gold}/${level.totalGold}, '
          'treasures ${result.treasures}/${level.totalTreasures})');
      expect(result.completed, isTrue,
          reason: '${result.failureReason}\n${result.trace.join('\n')}');
      expect(result.deaths, 0);
      expect(result.treasures, level.totalTreasures,
          reason: 'every hidden treasure collected');
      expect(result.gold, greaterThanOrEqualTo(level.totalGold * 2 ~/ 3),
          reason: 'bot collects most of the gold');
      expect(result.seconds, lessThan(30));
    });
  }

  test('bot results are deterministic across runs', () {
    final a = runBotOnAllLevels();
    final b = runBotOnAllLevels();
    for (var i = 0; i < a.length; i++) {
      expect(a[i].completed, b[i].completed);
      expect(a[i].seconds, b[i].seconds);
      expect(a[i].gold, b[i].gold);
      expect(a[i].deaths, b[i].deaths);
    }
  });
}
