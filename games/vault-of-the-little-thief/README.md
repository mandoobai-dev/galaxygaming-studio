# Vault of the Little Thief — قبو اللص الصغير

An original 2D puzzle-platformer built with Flutter. Sneak through three
trap-filled vaults, wall-jump up shafts, ride moving platforms, time the
lasers, dodge guards and falling stone — and empty every vault.

Everything is original and drawn/generated in code: no image assets, no
sampled audio, no copied levels or names.

## The three vaults

1. **Training Vault** — run, sneak through a low tunnel, jump the spike
   pit and the floor spikes, avoid the patrolling saw, climb the stairs
   to the chest. A hidden emerald waits on a high ledge.
2. **Trap Room** — ride a moving platform over a spike pit, slip through
   a treasure tunnel, cross a timed laser while it is dark, dash past a
   falling block and a patrolling guard, then wall-jump the shaft.
3. **Master Vault** — everything at once, zig-zagging back across the
   top of the room: vertical saw, guard, falling block, shaft climb,
   top-platform saw, laser gap, tunnel, and a guard in front of the
   crown jewel chest.

## Controls

- **Touch:** ◀ ▶ buttons to move, big gold button to jump.
- **Keyboard:** A/D or ←/→ to move, Space/W/↑ to jump, P pause, R restart.
- **Hold jump** to leap higher; **tap** for a short hop.
- Slide down a wall and jump to **wall-jump** up shafts.
- Lasers blink before they burn; falling blocks shake before they drop.
- Flags are checkpoints. Dying returns you there; gold is kept.

Progress (unlocked vaults, best gold/treasure/deaths/time, mute) is saved
on-device with `shared_preferences`.

## Architecture

```
lib/
  engine/            Pure Dart, zero Flutter imports — fully unit-testable
    level.dart       Level/trap/pickup definitions, AABB, ping-pong motion
    levels.dart      The three hand-built vault rooms (960x540 each)
    world.dart       Deterministic fixed-step (120 Hz) physics + rules:
                     variable jump, coyote time, jump buffering, wall
                     slide/jump, AABB collision, saws, timed lasers,
                     moving platforms that carry the player, falling
                     blocks, patrolling guards, checkpoints, death/respawn
  services/
    progress_store.dart   shared_preferences + in-memory (tests) stores
    sound_service.dart    audioplayers pool + music, fully guarded
  ui/
    vault_painter.dart    All art drawn in code (vault, thief, guards…)
    particles.dart        Gold sparkles, death poofs, landing dust
    game_screen.dart      Ticker loop, HUD, touch/keyboard, overlays
    menu_screens.dart     Main menu + level select over a live vault scene
  main.dart          App shell, navigation, progress wiring
assets/audio/        Procedurally generated WAV SFX + 8 s music loop
shots/               Golden-test screenshots (menu, levels, gameplay, victory)
test/
  engine_test.dart   Physics/trap/pickup/progress unit tests
  bot_test.dart      Playtester bot completes all 3 levels, 0 deaths
  widget_test.dart   Screens, buttons, touch, keyboard, pause, death, victory
  golden_shots_test.dart  Screenshot capture into shots/
  support/bot.dart   Deterministic bot (same Input a human produces)
tool/
  bot_probe.dart        Headless bot run:  dart run tool/bot_probe.dart
  generate_sounds.py    Regenerate all WAV audio from scratch
  generate_icon.py      Regenerate launcher icons
```

## Verification

```bash
flutter analyze        # clean
flutter test           # engine + bot + widget + golden tests
dart run tool/bot_probe.dart
# Level 1 "Training Vault": COMPLETED in 7.1s, deaths=0, gold=8/12, treasures=1/1
# Level 2 "Trap Room":      COMPLETED in 16.1s, deaths=0, gold=10/10, treasures=1/1
# Level 3 "Master Vault":   COMPLETED in 16.6s, deaths=0, gold=9/12, treasures=1/1
```

The bot drives the pure-Dart engine with ordinary inputs (run, jump,
wall-jump, wait for timed traps, ride platforms), so its zero-death
completion of every level proves each room is traversable start-to-chest
with the hidden treasure reachable.

Screenshots are regenerated with:

```bash
flutter test test/golden_shots_test.dart --update-goldens
```

## Building

Standard Flutter project (Android + web scaffolding included):

```bash
flutter pub get
flutter build apk --release   # signing is configured by the release owner
```

Dependencies: `audioplayers` (SFX/music playback) and
`shared_preferences` (progress). If audio playback is unavailable on a
platform, the sound service fails silently and the game still runs.
