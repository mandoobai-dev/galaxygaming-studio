// ignore_for_file: avoid_relative_lib_imports, avoid_print
import '../lib/engine/levels.dart';
import '../lib/engine/world.dart';
import '../test/support/bot.dart';

void main(List<String> args) {
  final id = int.parse(args[0]);
  final t0 = double.parse(args[1]);
  final t1 = double.parse(args[2]);
  final level = allLevels.firstWhere((l) => l.id == id);
  final w = World(level);
  final bot = Bot(routeFor(level));
  while (w.time < t1 && !w.completed) {
    final input = bot.decide(w);
    if (w.time >= t0 && (input.jumpPressed || w.time % 0.1 < World.fixedDt)) {
      print(
          't=${w.time.toStringAsFixed(2)} pos=(${w.centerX.toStringAsFixed(0)},'
          '${w.feetY.toStringAsFixed(0)}) v=(${w.vx.toStringAsFixed(0)},'
          '${w.vy.toStringAsFixed(0)}) gnd=${w.grounded} wall=${w.wallDir} '
          'slide=${w.wallSliding} in L=${input.left} R=${input.right} '
          'JP=${input.jumpPressed} JH=${input.jumpHeld}');
    }
    w.step(input);
    for (final e in w.drainEvents()) {
      if (w.time >= t0) {
        print(
            '  EVENT ${e.type} ${e.label} at (${e.x.toStringAsFixed(0)},${e.y.toStringAsFixed(0)}) t=${w.time.toStringAsFixed(2)}');
      }
    }
  }
  print(
      'end t=${w.time} pos=(${w.centerX},${w.feetY}) deaths=${w.deaths} completed=${w.completed}');
}
