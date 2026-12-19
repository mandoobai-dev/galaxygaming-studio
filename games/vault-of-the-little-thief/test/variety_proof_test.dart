/// Variety proof batch (world 1 rebuild): pattern rotation, gradual
/// new-element introduction, skill-bot difficulty gradient, and unit
/// behaviour of the new mechanics (spring, pendulum, lantern, key/door).
library;

import 'package:flutter_test/flutter_test.dart';
// ignore_for_file: avoid_relative_lib_imports
import '../lib/engine/level.dart';
import '../lib/engine/levels.dart';
import '../lib/engine/world.dart';

import 'support/bot.dart';

void main() {
  group('variety proof batch: world 1 patterns', () {
    test('20 levels, no pattern repeats back to back', () {
      final patterns = [for (var id = 1; id <= 20; id++) allLevels[id - 1].pattern];
      expect(patterns.toSet().length, greaterThanOrEqualTo(15),
          reason: 'patterns: $patterns');
      for (var i = 1; i < patterns.length; i++) {
        expect(patterns[i], isNot(patterns[i - 1]),
            reason: 'levels $i and ${i + 1} share ${patterns[i]}');
      }
    });

    test('new mechanics enter gradually: spring 4, pendulum 5, lantern 6, key 7',
        () {
      int firstWith(bool Function(LevelDef) f) =>
          allLevels.firstWhere(f).id;
      expect(firstWith((l) => l.springs.isNotEmpty), 4);
      expect(firstWith((l) => l.pendulums.isNotEmpty), 5);
      expect(firstWith((l) => l.lanterns.isNotEmpty), 6);
      expect(firstWith((l) => l.keys.isNotEmpty && l.doors.isNotEmpty), 7);
      // Warden finale only at 20, and he guards a key.
      final wardenLevels =
          allLevels.where((l) => l.lanterns.any((g) => g.isWarden)).toList();
      expect(wardenLevels.map((l) => l.id), [20]);
      expect(allLevels[19].keys, isNotEmpty);
    });

    test('world 1 trap variety beats the old repetition baseline', () {
      int kinds(LevelDef l) => [
            l.spikes.isNotEmpty,
            l.saws.isNotEmpty,
            l.lasers.isNotEmpty,
            l.fallers.isNotEmpty,
            l.guards.isNotEmpty,
            l.movers.isNotEmpty,
            l.crumbling.isNotEmpty,
            l.springs.isNotEmpty,
            l.pendulums.isNotEmpty,
            l.lanterns.isNotEmpty,
          ].where((e) => e).length;
      final avg =
          [for (var id = 4; id <= 20; id++) kinds(allLevels[id - 1])]
                  .reduce((a, b) => a + b) /
              17;
      // Old generated average was 2.29 kinds/level across 200 levels.
      expect(avg, greaterThan(2.29), reason: 'avg kinds $avg');
      final withLantern =
          [for (var id = 1; id <= 20; id++) allLevels[id - 1]]
              .where((l) => l.lanterns.isNotEmpty)
              .length;
      expect(withLantern, greaterThanOrEqualTo(6));
    });

    test('no Arabic anywhere in proof level text', () {
      final arabic = RegExp(r'[\u0600-\u06FF]');
      for (var id = 1; id <= 20; id++) {
        final l = allLevels[id - 1];
        for (final text in [l.name, l.subtitle, l.hint, l.pattern]) {
          expect(arabic.hasMatch(text), isFalse, reason: 'level $id: $text');
        }
      }
    });
  });

  group('skill bots: fairness and challenge gradient', () {
    test('perfect bot finishes world 1 proof levels with zero deaths', () {
      for (var id = 4; id <= 20; id++) {
        final r = runBotOn(allLevels[id - 1]);
        expect(r.completed, isTrue, reason: 'level $id: $r');
        expect(r.deaths, 0, reason: 'level $id deaths ${r.deaths}');
      }
    });

    test('weaker bots feel more challenge than stronger bots', () {
      ({int done, int deaths}) run(BotSkill skill) {
        var done = 0, deaths = 0;
        for (var id = 4; id <= 20; id++) {
          final r = runBotOn(allLevels[id - 1], skill: skill);
          if (r.completed) done++;
          deaths += r.deaths;
        }
        return (done: done, deaths: deaths);
      }

      final beginner = run(BotSkill.beginner);
      final intermediate = run(BotSkill.intermediate);
      final expert = run(BotSkill.expert);
      expect(expert.done, 17);
      expect(intermediate.done, greaterThanOrEqualTo(15));
      expect(beginner.done, greaterThanOrEqualTo(13));
      expect(beginner.deaths, greaterThan(expert.deaths),
          reason: 'beginner $beginner expert $expert');
    });
  });

  group('new mechanics behaviour', () {
    LevelDef room({
      List<SpringPadDef> springs = const [],
      List<PendulumDef> pendulums = const [],
      List<LanternGuardDef> lanterns = const [],
      List<KeyDef> keys = const [],
      List<DoorDef> doors = const [],
    }) =>
        LevelDef(
          id: 999,
          name: 'Test Room',
          subtitle: 'test',
          hint: 'test',
          spawnX: 100,
          spawnFeetY: 492,
          platforms: const [
            PlatformDef(Aabb(0, 0, 16, kWorldHeight)),
            PlatformDef(Aabb(kWorldWidth - 16, 0, 16, kWorldHeight)),
            PlatformDef(Aabb(0, 0, kWorldWidth, 16)),
            PlatformDef(Aabb(0, 492, kWorldWidth, 48)),
          ],
          springs: springs,
          pendulums: pendulums,
          lanterns: lanterns,
          keys: keys,
          doors: doors,
          exit: const ExitDef(Aabb(872, 440, 52, 52)),
        );

    test('spring pad launches the thief upward', () {
      final w = World(room(springs: const [SpringPadDef(x: 200, y: 478)]));
      w.px = 223 - World.playerW / 2;
      w.py = 492 - World.playerH;
      w.step(Input.none);
      expect(w.vy, lessThan(-900));
      expect(w.drainEvents().any((e) => e.type == GameEventType.spring), isTrue);
    });

    test('pendulum blade is lethal low and safe at the arc ends', () {
      const pen = PendulumDef(pivotX: 480, pivotY: 150, length: 300, swing: 0.6, period: 4.4);
      final low = pen.centerAt(0); // bottom of swing
      expect(low.y, greaterThan(440));
      final end = pen.centerAt(1.1); // quarter period: arc end, higher
      expect(end.y, lessThan(low.y - 40));
      expect((end.x - 480).abs(), greaterThan(150));
    });

    test('lantern guard spots, chases, gives up and returns', () {
      final w = World(room(lanterns: const [
        LanternGuardDef(startX: 400, feetY: 492, minX: 340, maxX: 520, startDir: 1)
      ]));
      final l = w.lanterns.single;
      // Stand in the cone: alert fills, chase begins.
      w.px = 520 - World.playerW / 2;
      w.py = 492 - World.playerH;
      for (var i = 0; i < 120 && !l.chasing; i++) {
        w.step(Input.none);
      }
      expect(l.chasing, isTrue);
      // Vanish far away: he gives up and returns to patrol.
      w.px = 60;
      for (var i = 0; i < 120 * 6 && l.state != LanternState.patrol; i++) {
        w.step(Input.none);
      }
      expect(l.state, LanternState.patrol);
    });

    test('key opens the door; door is solid before that', () {
      final w = World(room(
        keys: const [KeyDef(300, 456)],
        doors: const [DoorDef(Aabb(600, 392, 22, 100))],
      ));
      expect(w.doorsOpen, isFalse);
      w.px = 300 - World.playerW / 2;
      w.py = 492 - World.playerH;
      w.step(Input.none);
      expect(w.hasKey, isTrue);
      expect(w.doorsOpen, isTrue);
    });
  });
}
