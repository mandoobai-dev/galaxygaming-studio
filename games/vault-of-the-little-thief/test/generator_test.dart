import 'package:flutter_test/flutter_test.dart';
// Relative imports to match the headless engine tooling.
// ignore: avoid_relative_lib_imports
import '../lib/engine/level.dart';
// ignore: avoid_relative_lib_imports
import '../lib/engine/level_generator.dart';
// ignore: avoid_relative_lib_imports
import '../lib/engine/level_validator.dart';
// ignore: avoid_relative_lib_imports
import '../lib/engine/levels.dart';

LevelDef rebuild(
  LevelDef base, {
  String? name,
  ExitDef? exit,
  List<SpikeDef>? spikes,
  List<LaserDef>? lasers,
  List<GuardDef>? guards,
  List<TreasureDef>? treasures,
}) {
  return LevelDef(
    id: base.id,
    name: name ?? base.name,
    subtitle: base.subtitle,
    hint: base.hint,
    spawnX: base.spawnX,
    spawnFeetY: base.spawnFeetY,
    platforms: base.platforms,
    exit: exit ?? base.exit,
    movers: base.movers,
    saws: base.saws,
    spikes: spikes ?? base.spikes,
    lasers: lasers ?? base.lasers,
    fallers: base.fallers,
    guards: guards ?? base.guards,
    gold: base.gold,
    treasures: treasures ?? base.treasures,
    checkpoints: base.checkpoints,
    crumbling: base.crumbling,
    secrets: base.secrets,
  );
}

int trapCount(LevelDef l) =>
    l.spikes.length +
    l.saws.length +
    l.lasers.length +
    l.fallers.length +
    l.guards.length +
    l.movers.length +
    l.crumbling.length;

void main() {
  group('generated campaign structure', () {
    test('10 worlds x 20 levels, ids 1..200 in order', () {
      expect(allLevels.length, 200);
      expect(allLevels.map((l) => l.id), [for (var i = 1; i <= 200; i++) i]);
      expect(allWorlds.length, 10);
      for (var w = 0; w < 10; w++) {
        final world = allWorlds[w];
        expect(world.plannedLevels, 20, reason: world.name);
        expect(
            world.levelIds, [for (var i = w * 20 + 1; i <= w * 20 + 20; i++) i],
            reason: world.name);
        expect(worldForLevel(w * 20 + 1).id, world.id);
        expect(worldForLevel(w * 20 + 20).id, world.id);
      }
      // Distinct theme keys per world.
      expect(allWorlds.map((w) => w.theme).toSet().length, 10);
    });

    test('level names are unique American English', () {
      final names = allLevels.map((l) => l.name).toList();
      expect(names.toSet().length, 200);
      // American English text; hand-written levels may use
      // typographic punctuation such as an em dash.
      final ascii =
          RegExp(r'^[\x20-\x7E\u2013\u2014\u2018\u2019\u201C\u201D]+$');
      for (final level in allLevels) {
        expect(ascii.hasMatch(level.name), isTrue, reason: level.name);
        expect(ascii.hasMatch(level.subtitle), isTrue, reason: level.name);
        expect(ascii.hasMatch(level.hint), isTrue, reason: level.name);
        for (final t in level.treasures) {
          expect(ascii.hasMatch(t.name), isTrue, reason: t.name);
        }
        for (final s in level.secrets) {
          expect(ascii.hasMatch(s.label), isTrue, reason: s.label);
        }
      }
    });

    test('generation is deterministic from the level id seed', () {
      for (final id in [4, 37, 88, 130, 199, 200]) {
        final a = generateLevel(id);
        final b = generateLevel(id);
        expect(a.seed, b.seed);
        expect(a.attempts, b.attempts);
        expect(a.archetype, b.archetype);
        expect(a.level.name, b.level.name);
        expect(a.route.map((r) => r.toString()).join('|'),
            b.route.map((r) => r.toString()).join('|'));
      }
    });

    test('archetype variety: rows, mover pits and wall-jump shafts', () {
      final kinds = <String, int>{};
      for (var id = 4; id <= 200; id++) {
        final a = generateLevel(id).archetype;
        kinds[a] = (kinds[a] ?? 0) + 1;
      }
      expect(kinds['rows'] ?? 0, greaterThan(100));
      expect(kinds['mover-pit'] ?? 0, greaterThan(20));
      expect(kinds['shaft'] ?? 0, greaterThan(5));
    });
  });

  group('validator', () {
    test('every shipped level passes validation', () {
      for (final level in allLevels) {
        expect(validateLevel(level), isEmpty,
            reason: 'level ${level.id} "${level.name}"');
      }
    });

    test('rejects impossible mutations', () {
      final base = allLevels[49]; // level 50, keystone
      // Exit buried inside the wall.
      expect(
          validateLevel(
              rebuild(base, exit: const ExitDef(Aabb(0, 240, 52, 52)))),
          isNotEmpty);
      // A spike strip too wide to jump on a walking surface.
      expect(
          validateLevel(rebuild(base, spikes: [
            ...base.spikes,
            const SpikeDef(Aabb(200, 476, 300, 16))
          ])),
          isNotEmpty);
      // Laser with almost no off window.
      expect(
          validateLevel(rebuild(base, lasers: [
            ...base.lasers,
            const LaserDef(
                x1: 480,
                y1: 400,
                x2: 480,
                y2: 492,
                period: 2,
                onDuration: 1.95),
          ])),
          isNotEmpty);
      // Guard far faster than the difficulty profile allows.
      expect(
          validateLevel(rebuild(base, guards: [
            ...base.guards,
            const GuardDef(
                startX: 480, feetY: 492, minX: 420, maxX: 540, speed: 300),
          ])),
          isNotEmpty);
      // Treasure sealed inside the wall.
      expect(
          validateLevel(rebuild(base,
              treasures: const [TreasureDef(8, 300, 'Sealed Gem')])),
          isNotEmpty);
      // Non-English level name.
      expect(validateLevel(rebuild(base, name: 'مرحلة')), isNotEmpty);
    });
  });

  group('difficulty curve', () {
    test('traps unlock gradually', () {
      for (final level in allLevels.skip(3)) {
        if (level.id < 6) expect(level.crumbling, isEmpty, reason: '$level');
        if (level.id < 8) expect(level.movers.length, lessThanOrEqualTo(1));
        if (level.id < 12) expect(level.lasers, isEmpty, reason: level.name);
        if (level.id < 16) expect(level.fallers, isEmpty, reason: level.name);
        if (level.id < 20) expect(level.guards, isEmpty, reason: level.name);
      }
      // ...and every trap type does appear in the generated campaign.
      final generated = allLevels.skip(3).toList();
      expect(generated.any((l) => l.spikes.isNotEmpty), isTrue);
      expect(generated.any((l) => l.saws.isNotEmpty), isTrue);
      expect(generated.any((l) => l.lasers.isNotEmpty), isTrue);
      expect(generated.any((l) => l.fallers.isNotEmpty), isTrue);
      expect(generated.any((l) => l.guards.isNotEmpty), isTrue);
      expect(generated.any((l) => l.movers.isNotEmpty), isTrue);
      expect(generated.any((l) => l.crumbling.isNotEmpty), isTrue);
    });

    test('later worlds are denser; keystones are richer', () {
      double avgTraps(int from, int to) =>
          allLevels
              .where((l) => l.id >= from && l.id <= to)
              .map(trapCount)
              .reduce((a, b) => a + b) /
          (to - from + 1);
      expect(avgTraps(181, 200), greaterThan(avgTraps(1, 20) + 1.5));

      final keystones = allLevels.where((l) => l.id % 10 == 0).toList();
      final normal = allLevels.where((l) => l.id % 10 != 0).toList();
      double avgGold(List<LevelDef> ls) =>
          ls.map((l) => l.totalGold).reduce((a, b) => a + b) / ls.length;
      double avgTrapList(List<LevelDef> ls) =>
          ls.map(trapCount).reduce((a, b) => a + b) / ls.length;
      expect(avgGold(keystones), greaterThan(avgGold(normal) + 3));
      expect(avgTrapList(keystones), greaterThan(avgTrapList(normal)));
      for (final k in keystones) {
        expect(k.treasures.length, 2, reason: k.name);
        expect(k.checkpoints.length, greaterThanOrEqualTo(2), reason: k.name);
      }
    });
  });
}
