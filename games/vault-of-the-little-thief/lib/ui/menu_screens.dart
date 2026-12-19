/// Main menu and level-select screens, painted over a live vault scene.
library;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../engine/levels.dart';
import '../engine/world.dart';
import '../services/progress_store.dart';
import '../services/sound_service.dart';
import 'particles.dart';
import 'vault_painter.dart';

/// Animated vault backdrop shared by the menu screens.
class VaultBackdrop extends StatefulWidget {
  const VaultBackdrop({super.key, required this.child});
  final Widget child;

  @override
  State<VaultBackdrop> createState() => _VaultBackdropState();
}

class _VaultBackdropState extends State<VaultBackdrop>
    with SingleTickerProviderStateMixin {
  final World _demoWorld = World(level1);
  final ParticleSystem _particles = ParticleSystem();
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    // Park the demo thief on the stairs so the scene reads as "the game".
    _demoWorld.px = 700;
    _demoWorld.py = 348 - World.playerH;
    _demoWorld.facing = 1;
    _ticker = createTicker((elapsed) {
      final dt =
          _last == Duration.zero ? 0.0 : (elapsed - _last).inMicroseconds / 1e6;
      _last = elapsed;
      if (dt <= 0) return;
      // Advance only the clock so saws / coins / torches animate,
      // without the demo thief falling or dying.
      _demoWorld.time += dt.clamp(0.0, 0.05);
      if (mounted) setState(() {});
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: VaultPainter(world: _demoWorld, particles: _particles),
          ),
        ),
        Positioned.fill(
            child: Container(color: Colors.black.withOpacity(0.38))),
        widget.child,
      ],
    );
  }
}

class MenuScreen extends StatelessWidget {
  const MenuScreen({
    super.key,
    required this.progress,
    required this.sound,
    required this.onPlay,
    required this.onLevels,
    required this.onToggleMute,
    this.onStory,
    this.onSettings,
  });

  final Progress progress;
  final SoundService sound;
  final VoidCallback onPlay;
  final VoidCallback onLevels;
  final VoidCallback onToggleMute;
  final VoidCallback? onStory;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final allDone = progress.best.length >= allLevels.length;
    // Landscape phones are short: shrink the hero block so the main
    // actions are visible without scrolling on a 800x360 screen.
    final compact = MediaQuery.sizeOf(context).height < 430;
    return Scaffold(
      backgroundColor: VaultColors.bgDeep,
      body: VaultBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.vpn_key,
                      size: compact ? 26 : 54, color: VaultColors.goldBright),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      compact
                          ? 'Vault of the Little Thief'
                          : 'Vault of the\nLittle Thief',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: VaultColors.goldBright,
                        fontSize: compact ? 30 : 52,
                        height: 1.04,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                        shadows: const [
                          Shadow(color: Colors.black, blurRadius: 18),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (!compact)
                    const Text(
                      'Sneak. Wall-jump. Dodge the traps.\nEmpty every vault.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: VaultColors.cream,
                        fontSize: 17,
                        height: 1.35,
                        shadows: [
                          Shadow(color: Colors.black, blurRadius: 10)
                        ],
                      ),
                    ),
                  if (allDone) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 9),
                      decoration: BoxDecoration(
                        color: VaultColors.gold.withOpacity(0.22),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: VaultColors.gold),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.emoji_events,
                              color: VaultColors.goldBright, size: 20),
                          SizedBox(width: 8),
                          Text('Master Thief — all vaults emptied!',
                              style: TextStyle(
                                  color: VaultColors.goldBright,
                                  fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ],
                  SizedBox(height: compact ? 10 : 18),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _statChip(
                          Icons.monetization_on, '${progress.totalGold} gold'),
                      _statChip(Icons.diamond,
                          '${progress.totalTreasures} treasures'),
                      _statChip(Icons.lock_open,
                          '${progress.best.length}/${allLevels.length} vaults'),
                      _statChip(Icons.public,
                          '${allWorlds.where((w) => w.isPlayable).length}/${allWorlds.length} worlds'),
                    ],
                  ),
                  SizedBox(height: compact ? 12 : 22),
                  _bigButton(
                    context,
                    label: progress.best.isEmpty
                        ? 'Start heist'
                        : 'Continue heist',
                    icon: Icons.play_arrow,
                    primary: true,
                    onTap: onPlay,
                  ),
                  const SizedBox(height: 12),
                  _bigButton(
                    context,
                    label: 'Choose world',
                    icon: Icons.public,
                    onTap: onLevels,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      if (onStory != null)
                        _smallButton(
                          context,
                          label: 'Story',
                          icon: Icons.auto_stories,
                          onTap: onStory!,
                        ),
                      _smallButton(
                        context,
                        label: 'How to play',
                        icon: Icons.help_outline,
                        onTap: () => _showHowToPlay(context),
                      ),
                      if (onSettings != null)
                        _smallButton(
                          context,
                          label: 'Settings',
                          icon: Icons.settings,
                          onTap: onSettings!,
                        ),
                      _smallButton(
                        context,
                        label: progress.muted ? 'Sound: off' : 'Sound: on',
                        icon:
                            progress.muted ? Icons.volume_off : Icons.volume_up,
                        onTap: onToggleMute,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _statChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: VaultColors.gold.withOpacity(0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: VaultColors.goldBright),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(
                color: VaultColors.cream,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              )),
        ],
      ),
    );
  }

  Widget _bigButton(
    BuildContext context, {
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    bool primary = false,
  }) {
    final available = MediaQuery.sizeOf(context).width - 48;
    return SizedBox(
      width: available < 300 ? available : 300,
      child: Material(
        color: primary ? VaultColors.gold : const Color(0xFF232C47),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            sound.play(Sfx.click);
            onTap();
          },
          child: Container(
            padding: EdgeInsets.symmetric(
                vertical: MediaQuery.sizeOf(context).height < 430 ? 11 : 17),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: VaultColors.gold.withOpacity(primary ? 1 : 0.55),
                  width: 1.6),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon,
                    size: 26,
                    color:
                        primary ? const Color(0xFF241A05) : VaultColors.cream),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: primary
                            ? const Color(0xFF241A05)
                            : VaultColors.cream,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      )),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _smallButton(
    BuildContext context, {
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.black.withOpacity(0.5),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          sound.play(Sfx.click);
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: VaultColors.gold.withOpacity(0.45)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 19, color: VaultColors.cream),
              const SizedBox(width: 8),
              Text(label,
                  style: const TextStyle(
                    color: VaultColors.cream,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  )),
            ],
          ),
        ),
      ),
    );
  }

  void _showHowToPlay(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF171E33),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: VaultColors.gold, width: 1.6),
        ),
        title: const Text('How to play',
            style: TextStyle(
                color: VaultColors.goldBright, fontWeight: FontWeight.w900)),
        content: const SingleChildScrollView(
          child: Text(
            'Goal: reach the treasure chest in each vault. '
            'Grab gold and hunt the hidden treasure on the way.\n\n'
            '• Move: ◀ ▶ buttons, or A / D / arrow keys\n'
            '• Jump: big gold button, or Space / W / ↑\n'
            '• Hold jump to leap higher — tap for a short hop\n'
            '• Slide down a wall, then jump to wall-jump up shafts\n'
            '• Lasers blink before they burn — cross while dark\n'
            '• Falling blocks shake before they drop — keep moving!\n'
            '• Flags are checkpoints: dying sends you back there\n'
            '• P pauses, R restarts the level\n\n'
            'Three vaults: Training Vault, Trap Room, Master Vault. '
            'Finish one to unlock the next.',
            style: TextStyle(
                color: VaultColors.cream, fontSize: 15.5, height: 1.45),
          ),
        ),
        actions: [
          Material(
            color: VaultColors.gold,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.of(context).pop(),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                child: Text('Got it',
                    style: TextStyle(
                        color: Color(0xFF241A05),
                        fontWeight: FontWeight.w900,
                        fontSize: 16)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LevelSelectScreen extends StatelessWidget {
  const LevelSelectScreen({
    super.key,
    required this.progress,
    required this.sound,
    required this.onPick,
    required this.onBack,
    this.world,
  });

  final Progress progress;
  final SoundService sound;

  /// The world whose levels are shown (defaults to the first world).
  final WorldDef? world;
  final void Function(int levelId) onPick;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final world = this.world ?? allWorlds.first;
    return Scaffold(
      backgroundColor: VaultColors.bgDeep,
      body: VaultBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () {
                        sound.play(Sfx.click);
                        onBack();
                      },
                      icon: const Icon(Icons.arrow_back,
                          color: VaultColors.cream, size: 28),
                      tooltip: 'Back to worlds',
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        world.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: VaultColors.goldBright,
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          shadows: [
                            Shadow(color: Colors.black, blurRadius: 12)
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 760;
                      final cards = [
                        for (final level in world.levels)
                          _levelCard(context, level.id),
                      ];
                      if (wide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < cards.length; i++) ...[
                              if (i > 0) const SizedBox(width: 16),
                              Expanded(child: cards[i]),
                            ],
                          ],
                        );
                      }
                      return ListView.separated(
                        itemCount: cards.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (_, i) =>
                            SizedBox(height: 168, child: cards[i]),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  int _levelStars(int levelId) {
    final best = progress.best[levelId];
    if (best == null) return 0;
    final level = allLevels[levelId - 1];
    var stars = 1;
    if (best.treasures >= level.totalTreasures) stars++;
    if (best.gold >= (level.totalGold * 0.75).ceil() && best.deaths <= 2) {
      stars++;
    }
    return stars.clamp(1, 3);
  }

  Widget _levelCard(BuildContext context, int levelId) {
    final level = allLevels[levelId - 1];
    final unlocked = progress.isUnlocked(levelId);
    final best = progress.best[levelId];
    return Material(
      color: const Color(0xFF171E33).withOpacity(unlocked ? 0.94 : 0.78),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () {
          if (unlocked) {
            sound.play(Sfx.click);
            onPick(levelId);
          } else {
            sound.play(Sfx.locked);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Locked — crack the previous vault first!'),
                duration: Duration(seconds: 2),
              ),
            );
          }
        },
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: unlocked
                  ? VaultColors.gold
                  : VaultColors.gold.withOpacity(0.3),
              width: 1.8,
            ),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 25,
                      backgroundColor:
                          unlocked ? VaultColors.gold : const Color(0xFF333B55),
                      child: unlocked
                          ? Text('$levelId',
                              style: const TextStyle(
                                  color: Color(0xFF241A05),
                                  fontSize: 23,
                                  fontWeight: FontWeight.w900))
                          : const Icon(Icons.lock,
                              color: VaultColors.cream, size: 24),
                    ),
                    const Spacer(),
                    if (best != null)
                      const Icon(Icons.emoji_events,
                          color: VaultColors.goldBright, size: 28),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  level.name,
                  style: TextStyle(
                    color: unlocked
                        ? VaultColors.goldBright
                        : VaultColors.cream.withOpacity(0.55),
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  unlocked ? level.subtitle : 'Locked vault',
                  style: TextStyle(
                    color: VaultColors.cream.withOpacity(unlocked ? 0.9 : 0.5),
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 12),
                if (best != null) ...[
                  Row(
                    children: [
                      for (var i = 0; i < 3; i++)
                        Icon(
                          i < _levelStars(level.id)
                              ? Icons.star
                              : Icons.star_border,
                          size: 22,
                          color: i < _levelStars(level.id)
                              ? VaultColors.goldBright
                              : VaultColors.cream.withOpacity(0.35),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Best: ${best.gold}/${level.totalGold} gold · '
                    '${best.treasures}/${level.totalTreasures} treasure · '
                    '${best.deaths} deaths · ${best.seconds.toStringAsFixed(0)}s',
                    style: const TextStyle(
                        color: VaultColors.teal,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700),
                  ),
                ] else
                  Text(
                    unlocked
                        ? '${level.totalGold} gold · ${level.totalTreasures} hidden treasure'
                        : 'Finish level ${levelId - 1} to unlock',
                    style: TextStyle(
                      color: VaultColors.cream.withOpacity(0.65),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Theme colours/icons per world theme key.
({Color accent, IconData icon}) worldTheme(String theme) => switch (theme) {
      'crystal' => (accent: const Color(0xFF7DE8FF), icon: Icons.diamond),
      'sky' => (accent: const Color(0xFF8EC5FF), icon: Icons.cloud),
      'midnight' => (
          accent: const Color(0xFFB78CFF),
          icon: Icons.nightlight_round
        ),
      _ => (accent: VaultColors.gold, icon: Icons.vpn_key),
    };

/// Worlds first, then the levels inside the chosen world. Locked
/// "coming soon" worlds show the road to 200 levels without faking
/// playable content.
class WorldSelectScreen extends StatelessWidget {
  const WorldSelectScreen({
    super.key,
    required this.progress,
    required this.sound,
    required this.onPick,
    required this.onBack,
  });

  final Progress progress;
  final SoundService sound;
  final void Function(WorldDef world) onPick;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VaultColors.bgDeep,
      body: VaultBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () {
                        sound.play(Sfx.click);
                        onBack();
                      },
                      icon: const Icon(Icons.arrow_back,
                          color: VaultColors.cream, size: 28),
                      tooltip: 'Back to menu',
                    ),
                    const SizedBox(width: 6),
                    const Flexible(
                      child: Text(
                        'Choose your world',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: VaultColors.goldBright,
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          shadows: [
                            Shadow(color: Colors.black, blurRadius: 12)
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final cards = [
                        for (final world in allWorlds)
                          _worldCard(context, world),
                      ];
                      if (constraints.maxWidth >= 700) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < cards.length; i++) ...[
                              if (i > 0) const SizedBox(width: 14),
                              Expanded(child: cards[i]),
                            ],
                          ],
                        );
                      }
                      return ListView.separated(
                        itemCount: cards.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (_, i) =>
                            SizedBox(height: 150, child: cards[i]),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  int _worldStars(int levelId) {
    final best = progress.best[levelId];
    if (best == null) return 0;
    final level = allLevels[levelId - 1];
    var stars = 1;
    if (best.treasures >= level.totalTreasures) stars++;
    if (best.gold >= (level.totalGold * 0.75).ceil() && best.deaths <= 2) {
      stars++;
    }
    return stars.clamp(1, 3);
  }

  Widget _worldCard(BuildContext context, WorldDef world) {
    final theme = worldTheme(world.theme);
    final playable = world.isPlayable;
    final done = world.levelIds.where((id) => progress.isCompleted(id)).length;
    final unlocked =
        playable && world.levelIds.any((id) => progress.isUnlocked(id));
    return Material(
      color: const Color(0xFF171E33).withOpacity(unlocked ? 0.94 : 0.72),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () {
          if (unlocked) {
            sound.play(Sfx.click);
            onPick(world);
          } else {
            sound.play(Sfx.locked);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(playable
                    ? 'Locked — finish the previous world first!'
                    : '${world.name} is coming soon!'),
                duration: const Duration(seconds: 2),
              ),
            );
          }
        },
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: unlocked ? theme.accent : theme.accent.withOpacity(0.3),
              width: 1.8,
            ),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor:
                          unlocked ? theme.accent : const Color(0xFF333B55),
                      child: Icon(
                        unlocked ? theme.icon : Icons.lock,
                        color: unlocked
                            ? const Color(0xFF241A05)
                            : VaultColors.cream,
                        size: 24,
                      ),
                    ),
                    const Spacer(),
                    if (playable && done == world.levelIds.length)
                      const Icon(Icons.emoji_events,
                          color: VaultColors.goldBright, size: 26),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  world.name,
                  style: TextStyle(
                    color: unlocked
                        ? VaultColors.goldBright
                        : VaultColors.cream.withOpacity(0.55),
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  world.subtitle,
                  style: TextStyle(
                    color: VaultColors.cream.withOpacity(unlocked ? 0.9 : 0.5),
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 10),
                if (playable)
                  Row(
                    children: [
                      const Icon(Icons.star,
                          size: 18, color: VaultColors.goldBright),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '${world.levelIds.fold<int>(0, (sum, id) => sum + _worldStars(id))}/${world.levelIds.length * 3} stars',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: VaultColors.goldBright,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 6),
                Text(
                  playable
                      ? 'Levels cracked: $done/${world.levelIds.length}'
                          ' · ${world.plannedLevels} planned'
                      : '${world.plannedLevels} levels planned · Coming soon',
                  style: TextStyle(
                    color: theme.accent.withOpacity(unlocked ? 1 : 0.6),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Simple settings: sound, story replay, how to play — with a working
/// back button (and system back, routed by the app shell).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.progress,
    required this.sound,
    required this.onToggleMute,
    required this.onStory,
    required this.onBack,
  });

  final Progress progress;
  final SoundService sound;
  final VoidCallback onToggleMute;
  final VoidCallback onStory;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VaultColors.bgDeep,
      body: VaultBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () {
                            sound.play(Sfx.click);
                            onBack();
                          },
                          icon: const Icon(Icons.arrow_back,
                              color: VaultColors.cream, size: 28),
                          tooltip: 'Back to menu',
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Settings',
                          style: TextStyle(
                            color: VaultColors.goldBright,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 12)
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _row(
                      icon: progress.muted ? Icons.volume_off : Icons.volume_up,
                      label: progress.muted ? 'Sound: off' : 'Sound: on',
                      onTap: onToggleMute,
                    ),
                    const SizedBox(height: 12),
                    _row(
                      icon: Icons.auto_stories,
                      label: 'Watch the story again',
                      onTap: onStory,
                    ),
                    const SizedBox(height: 12),
                    _row(
                      icon: Icons.public,
                      label:
                          'Worlds: ${allWorlds.where((w) => w.isPlayable).length} open · ${allWorlds.length} planned',
                      onTap: onBack,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Landscape mode is locked for the best heist view. '
                      'Progress is saved on this device.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: VaultColors.cream.withOpacity(0.8),
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFF171E33).withOpacity(0.94),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          sound.play(Sfx.click);
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: VaultColors.gold.withOpacity(0.55), width: 1.4),
          ),
          child: Row(
            children: [
              Icon(icon, color: VaultColors.goldBright, size: 24),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: VaultColors.cream,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
