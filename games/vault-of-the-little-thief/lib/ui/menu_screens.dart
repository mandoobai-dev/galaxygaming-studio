/// Ivory Museum menu, worlds/levels and settings screens.
/// Compact by design: every screen fits a short landscape phone with
/// no scrolling, small icons and soft capsule controls.
library;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../engine/levels.dart';
import '../engine/world.dart';
import '../services/progress_store.dart';
import '../services/monetization.dart';
import '../services/shop.dart';
import '../services/sound_service.dart';
import 'intro_screens.dart';
import 'particles.dart';
import 'vault_painter.dart';

int starsFor(Progress progress, int levelId) {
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

int totalStars(Progress progress) =>
    allLevels.fold(0, (sum, l) => sum + starsFor(progress, l.id));

Widget museumChip(IconData icon, String label, {Color? dot}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: VaultColors.paper,
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: VaultColors.ink.withOpacity(0.16)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
              color: dot ?? VaultColors.apricot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: VaultColors.ink,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget museumIconButton({
  required IconData icon,
  required String tooltip,
  required VoidCallback onTap,
}) {
  return Tooltip(
    message: tooltip,
    child: Material(
      color: VaultColors.paper,
      shape: CircleBorder(
        side: BorderSide(color: VaultColors.ink.withOpacity(0.16)),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Icon(icon, size: 19, color: VaultColors.ink),
        ),
      ),
    ),
  );
}

Widget museumButton({
  required String label,
  required IconData icon,
  required VoidCallback onTap,
  bool primary = false,
  double height = 46,
  bool compact = false,
}) {
  final fg = primary ? Colors.white : VaultColors.ink;
  return Material(
    color: primary ? VaultColors.coral : VaultColors.paper,
    borderRadius: BorderRadius.circular(99),
    child: InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: onTap,
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color:
                primary ? VaultColors.coral : VaultColors.ink.withOpacity(0.20),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: compact ? 17 : 19, color: fg),
            SizedBox(width: compact ? 6 : 9),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: compact ? 14.5 : 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Live miniature vault scene used on the menu card.
class VaultSceneCard extends StatefulWidget {
  const VaultSceneCard({super.key, required this.nextLabel});
  final String nextLabel;

  @override
  State<VaultSceneCard> createState() => _VaultSceneCardState();
}

class _VaultSceneCardState extends State<VaultSceneCard>
    with SingleTickerProviderStateMixin {
  final World _demoWorld = World(level1);
  final ParticleSystem _particles = ParticleSystem();
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _demoWorld.px = 700;
    _demoWorld.py = 348 - World.playerH;
    _ticker = createTicker((elapsed) {
      final dt =
          _last == Duration.zero ? 0.0 : (elapsed - _last).inMicroseconds / 1e6;
      _last = elapsed;
      if (dt <= 0) return;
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
    return Container(
      decoration: BoxDecoration(
        color: VaultColors.paper,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: VaultColors.ink.withOpacity(0.10)),
        boxShadow: [
          BoxShadow(
            color: VaultColors.ink.withOpacity(0.10),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: VaultPainter(world: _demoWorld, particles: _particles),
          ),
          Positioned(
            right: 14,
            bottom: 12,
            child: museumChip(Icons.arrow_forward, widget.nextLabel,
                dot: VaultColors.coral),
          ),
        ],
      ),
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
    this.onSettings,
    this.onShop,
  });

  final Progress progress;
  final SoundService sound;
  final VoidCallback onPlay;
  final VoidCallback onLevels;
  final VoidCallback onToggleMute;
  final VoidCallback? onSettings;
  final VoidCallback? onShop;

  @override
  Widget build(BuildContext context) {
    final nextLevel =
        allLevels[(progress.unlockedLevels - 1).clamp(0, allLevels.length - 1)];
    return Scaffold(
      backgroundColor: VaultColors.ivory,
      body: MuseumBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    Flexible(
                      child: museumChip(Icons.star,
                          '${totalStars(progress)}/${allLevels.length * 3} stars'),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: museumChip(
                          Icons.monetization_on, '${progress.coins} coins'),
                    ),
                    const Spacer(),
                    museumIconButton(
                      icon: progress.muted ? Icons.volume_off : Icons.volume_up,
                      tooltip: progress.muted ? 'Sound: off' : 'Sound: on',
                      onTap: () {
                        sound.play(Sfx.click);
                        onToggleMute();
                      },
                    ),
                    if (onSettings != null) ...[
                      const SizedBox(width: 10),
                      museumIconButton(
                        icon: Icons.settings,
                        tooltip: 'Settings',
                        onTap: () {
                          sound.play(Sfx.click);
                          onSettings!();
                        },
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final showScene = constraints.maxWidth >= 640;
                      final compact = constraints.maxHeight < 285;
                      final titleSize = constraints.maxWidth < 420
                          ? 34.0
                          : (compact ? 36.0 : 42.0);
                      final left = Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'WORLD 1 — GOLDEN VAULTS',
                            style: TextStyle(
                              color: VaultColors.coral,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Vault of the\nLittle Thief',
                              style: TextStyle(
                                color: VaultColors.ink,
                                fontFamily: 'serif',
                                fontSize: titleSize,
                                height: 1.02,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          SizedBox(height: compact ? 5 : 8),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              progress.best.length >= allLevels.length
                                  ? 'Master Thief — all 200 vaults emptied!'
                                  : '200 vaults. Ten worlds. One very small thief.',
                              maxLines: 1,
                              style: TextStyle(
                                color: VaultColors.ink.withOpacity(0.66),
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(height: compact ? 9 : 12),
                          museumButton(
                            label: progress.best.isEmpty
                                ? 'Start heist'
                                : 'Continue heist',
                            icon: Icons.play_arrow,
                            primary: true,
                            height: compact ? 42 : 46,
                            onTap: () {
                              sound.play(Sfx.click);
                              onPlay();
                            },
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: museumButton(
                                  label: 'Choose world',
                                  icon: Icons.public,
                                  height: compact ? 42 : 46,
                                  onTap: () {
                                    sound.play(Sfx.click);
                                    onLevels();
                                  },
                                ),
                              ),
                              if (onShop != null) ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  child: museumButton(
                                    label: 'Shop',
                                    icon: Icons.storefront,
                                    height: compact ? 42 : 46,
                                    onTap: () {
                                      sound.play(Sfx.click);
                                      onShop!();
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      );
                      if (!showScene) return left;
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 5, child: left),
                          const SizedBox(width: 26),
                          Expanded(
                            flex: 7,
                            child: VaultSceneCard(
                                nextLabel: 'Next: ${nextLevel.name}'),
                          ),
                        ],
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
}

({Color accent, Color soft, IconData icon}) worldTheme(String theme) =>
    switch (theme) {
      'crystal' => (
          accent: const Color(0xFF5B9DB8),
          soft: VaultColors.sky,
          icon: Icons.diamond
        ),
      'sky' => (
          accent: const Color(0xFF8A7BC8),
          soft: VaultColors.lavender,
          icon: Icons.cloud
        ),
      'midnight' => (
          accent: const Color(0xFF7A6FC0),
          soft: const Color(0xFFE4DEF5),
          icon: Icons.nightlight_round
        ),
      'ember' => (
          accent: const Color(0xFFC47B3A),
          soft: const Color(0xFFF6E3C8),
          icon: Icons.wb_sunny
        ),
      'tide' => (
          accent: const Color(0xFF2E7FA8),
          soft: const Color(0xFFD8EDF5),
          icon: Icons.waves
        ),
      'verdant' => (
          accent: const Color(0xFF4E8A4A),
          soft: const Color(0xFFDEEFDA),
          icon: Icons.park
        ),
      'clockwork' => (
          accent: const Color(0xFFC24B3A),
          soft: const Color(0xFFF7DCD4),
          icon: Icons.settings
        ),
      'frost' => (
          accent: const Color(0xFF6FA8C8),
          soft: const Color(0xFFE2F0F8),
          icon: Icons.ac_unit
        ),
      'cosmos' => (
          accent: const Color(0xFF8A5FA8),
          soft: const Color(0xFFEADFF2),
          icon: Icons.auto_awesome
        ),
      _ => (
          accent: VaultColors.emerald,
          soft: VaultColors.emeraldSoft,
          icon: Icons.vpn_key
        ),
    };

/// All worlds and the selected world's levels on one compact screen:
/// ten world cards (5 x 2) over twenty level tiles (10 x 2), scaled to
/// fit a short landscape phone with no scrolling anywhere.
class WorldSelectScreen extends StatefulWidget {
  const WorldSelectScreen({
    super.key,
    required this.progress,
    required this.sound,
    required this.onPickLevel,
    required this.onBack,
    this.initialWorldId = 1,
  });

  final Progress progress;
  final SoundService sound;
  final void Function(int levelId) onPickLevel;
  final VoidCallback onBack;
  final int initialWorldId;

  @override
  State<WorldSelectScreen> createState() => _WorldSelectScreenState();
}

class _WorldSelectScreenState extends State<WorldSelectScreen> {
  late int _selectedWorldId = widget.initialWorldId;

  WorldDef get _selected => allWorlds.firstWhere(
        (w) => w.id == _selectedWorldId && w.isPlayable,
        orElse: () => allWorlds.first,
      );

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return Scaffold(
      backgroundColor: VaultColors.ivory,
      body: MuseumBackdrop(
        child: SafeArea(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 780,
              height: 336,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        museumIconButton(
                          icon: Icons.arrow_back,
                          tooltip: 'Back to menu',
                          onTap: () {
                            widget.sound.play(Sfx.click);
                            widget.onBack();
                          },
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'CHOOSE YOUR WORLD',
                                style: TextStyle(
                                  color: VaultColors.coral,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2.4,
                                ),
                              ),
                              Text(
                                'Worlds & levels',
                                style: TextStyle(
                                  color: VaultColors.ink,
                                  fontFamily: 'serif',
                                  fontSize: 25,
                                  height: 1.05,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        museumChip(Icons.star,
                            '${totalStars(widget.progress)}/${allLevels.length * 3} stars'),
                        const SizedBox(width: 8),
                        museumChip(Icons.savings,
                            '${widget.progress.coins} coins'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (var row = 0; row < 2; row++) ...[
                      SizedBox(
                        height: 54,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var col = 0; col < 5; col++) ...[
                              if (col > 0) const SizedBox(width: 8),
                              Expanded(
                                child: _worldCard(
                                    allWorlds[row * 5 + col]),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      '${selected.name.split('·').last.trim().toUpperCase()} — LEVELS',
                      style: const TextStyle(
                        color: VaultColors.coral,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (var row = 0; row < 2; row++) ...[
                      SizedBox(
                        height: 52,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var col = 0; col < 10; col++) ...[
                              if (col > 0) const SizedBox(width: 6),
                              Expanded(
                                child: _levelTile(
                                    selected.levelIds[row * 10 + col]),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (row == 0) const SizedBox(height: 6),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _worldCard(WorldDef world) {
    final theme = worldTheme(world.theme);
    final playable = world.isPlayable;
    final selected = playable && world.id == _selectedWorldId;
    final done =
        world.levelIds.where((id) => widget.progress.isCompleted(id)).length;
    final shortName = world.name.split('·').last.trim();
    return Material(
      color: selected ? VaultColors.paper : VaultColors.ivory.withOpacity(0.72),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          if (playable) {
            widget.sound.play(Sfx.click);
            setState(() => _selectedWorldId = world.id);
          } else {
            widget.sound.play(Sfx.locked);
          }
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 5, 10, 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color:
                  selected ? theme.accent : VaultColors.ink.withOpacity(0.14),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Icon(theme.icon,
                      size: 16,
                      color: playable
                          ? theme.accent
                          : VaultColors.ink.withOpacity(0.4)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      shortName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: playable
                            ? VaultColors.ink
                            : VaultColors.ink.withOpacity(0.55),
                        fontSize: 11.8,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    '${world.id}',
                    style: TextStyle(
                      color: VaultColors.ink.withOpacity(0.5),
                      fontFamily: 'serif',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                playable
                    ? '$done of ${world.levelIds.length} cracked'
                    : 'Coming soon',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: playable
                      ? theme.accent
                      : VaultColors.ink.withOpacity(0.5),
                  fontSize: 11,
                  height: 1.05,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _levelTile(int levelId) {
    final level = allLevels[levelId - 1];
    final unlocked = widget.progress.isUnlocked(levelId);
    final best = widget.progress.best[levelId];
    final stars = starsFor(widget.progress, levelId);
    final inWorld = (levelId - 1) % 20 + 1;
    return Tooltip(
      message: unlocked ? level.name : 'Locked',
      child: Material(
        color: unlocked ? VaultColors.paper : VaultColors.ivory.withOpacity(0.66),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (unlocked) {
              widget.sound.play(Sfx.click);
              widget.onPickLevel(levelId);
            } else {
              widget.sound.play(Sfx.locked);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Locked — crack the previous vault first!'),
                  duration: Duration(seconds: 2),
                ),
              );
            }
          },
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: unlocked && best == null
                    ? VaultColors.coral
                    : VaultColors.ink.withOpacity(0.14),
                width: unlocked && best == null ? 1.8 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (unlocked)
                  Text(
                    '$inWorld',
                    style: const TextStyle(
                      color: VaultColors.ink,
                      fontFamily: 'serif',
                      fontSize: 17,
                      height: 1,
                      fontWeight: FontWeight.w800,
                    ),
                  )
                else
                  Icon(Icons.lock,
                      size: 16, color: VaultColors.ink.withOpacity(0.45)),
                const SizedBox(height: 3),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Icon(
                        i < stars ? Icons.star : Icons.star_border,
                        size: 11,
                        color: i < stars
                            ? VaultColors.apricot
                            : VaultColors.ink.withOpacity(0.28),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shop: upgrades bought with coins earned in the vaults, plus the
/// proposed real-money bundles. Bundles stay clearly labelled as coming
/// with Google Play Billing — tapping one never fakes a payment.
class ShopScreen extends StatefulWidget {
  const ShopScreen({
    super.key,
    required this.progress,
    required this.sound,
    required this.onBuyUpgrade,
    required this.onBack,
  });

  final Progress progress;
  final SoundService sound;
  final bool Function(UpgradeDef def) onBuyUpgrade;
  final VoidCallback onBack;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  String _message = 'Earn coins by cracking vaults. Upgrades apply at once.';

  IconData _iconFor(String id) => switch (id) {
        'swift_boots' => Icons.directions_run,
        'spring_soles' => Icons.arrow_upward,
        'guardian_charm' => Icons.shield,
        'gold_magnet' => Icons.monetization_on,
        _ => Icons.visibility,
      };

  @override
  Widget build(BuildContext context) {
    final progress = widget.progress;
    return Scaffold(
      backgroundColor: VaultColors.ivory,
      body: MuseumBackdrop(
        child: SafeArea(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 780,
              height: 336,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        museumIconButton(
                          icon: Icons.arrow_back,
                          tooltip: 'Back to menu',
                          onTap: () {
                            widget.sound.play(Sfx.click);
                            widget.onBack();
                          },
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'Thief Shop',
                          style: TextStyle(
                            color: VaultColors.ink,
                            fontFamily: 'serif',
                            fontSize: 27,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        museumChip(Icons.savings, '${progress.coins} coins'),
                        const SizedBox(width: 8),
                        museumChip(
                          Icons.block,
                          progress.adsRemoved
                              ? 'Ads removed'
                              : shippingMonetization.adsConfigured
                                  ? 'Ads on'
                                  : 'Ads: not connected',
                          dot: VaultColors.coral,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      flex: 5,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < upgradeCatalog.length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(child: _upgradeCard(upgradeCatalog[i])),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      flex: 4,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < realMoneyBundles.length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(child: _bundleCard(realMoneyBundles[i])),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      _message,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: VaultColors.ink.withOpacity(0.66),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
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

  Widget _cardShell({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
      decoration: BoxDecoration(
        color: VaultColors.paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: VaultColors.ink.withOpacity(0.12)),
      ),
      child: Column(children: children),
    );
  }

  Widget _upgradeCard(UpgradeDef def) {
    final owned = widget.progress.upgradeLevel(def.id);
    final cost = def.costForLevel(owned);
    final affordable = cost != null && widget.progress.coins >= cost;
    return _cardShell(children: [
      Icon(_iconFor(def.id), size: 21, color: VaultColors.emerald),
      const SizedBox(height: 3),
      Text(
        def.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: VaultColors.ink,
          fontSize: 13,
          fontWeight: FontWeight.w900,
        ),
      ),
      Text(
        'Level $owned/${def.maxLevel}',
        style: TextStyle(
          color: VaultColors.ink.withOpacity(0.55),
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 3),
      Expanded(
        child: Text(
          def.description,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: VaultColors.ink.withOpacity(0.66),
            fontSize: 11,
            height: 1.25,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      museumButton(
        label: cost == null ? 'MAX' : '$cost coins',
        icon: cost == null ? Icons.check : Icons.savings,
        primary: affordable,
        height: 34,
        compact: true,
        onTap: () {
          if (cost == null) return;
          final ok = widget.onBuyUpgrade(def);
          widget.sound.play(ok ? Sfx.treasure : Sfx.locked);
          setState(() {
            _message = ok
                ? '${def.name} upgraded to level ${owned + 1}.'
                : 'Not enough coins yet — crack another vault.';
          });
        },
      ),
    ]);
  }

  Widget _bundleCard(RealMoneyBundle bundle) {
    return _cardShell(children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.card_giftcard, size: 16, color: VaultColors.coral),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              bundle.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: VaultColors.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
      Text(
        bundle.priceLabel,
        style: const TextStyle(
          color: VaultColors.emerald,
          fontSize: 16,
          fontWeight: FontWeight.w900,
        ),
      ),
      Expanded(
        child: Text(
          bundle.contents,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: VaultColors.ink.withOpacity(0.66),
            fontSize: 11,
            height: 1.25,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      museumButton(
        label: 'Soon',
        icon: Icons.lock_clock,
        height: 32,
        compact: true,
        onTap: () {
          widget.sound.play(Sfx.locked);
          setState(() {
            _message =
                'Real purchases need Google Play Billing products on the owner account.';
          });
        },
      ),
    ]);
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.progress,
    required this.sound,
    required this.onToggleMute,
    required this.onBack,
    this.onToggleMusic,
  });

  final Progress progress;
  final SoundService sound;
  final VoidCallback onToggleMute;
  final VoidCallback onBack;
  final VoidCallback? onToggleMusic;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VaultColors.ivory,
      body: MuseumBackdrop(
        child: SafeArea(
          child: Center(
            child: Container(
              width: 520,
              margin: const EdgeInsets.all(18),
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 14),
              decoration: BoxDecoration(
                color: VaultColors.paper,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: VaultColors.ink.withOpacity(0.10)),
                boxShadow: [
                  BoxShadow(
                    color: VaultColors.ink.withOpacity(0.10),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      museumIconButton(
                        icon: Icons.arrow_back,
                        tooltip: 'Back to menu',
                        onTap: () {
                          sound.play(Sfx.click);
                          onBack();
                        },
                      ),
                      const SizedBox(width: 14),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MUSEUM OFFICE',
                            style: TextStyle(
                              color: VaultColors.coral,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.4,
                            ),
                          ),
                          Text(
                            'Settings',
                            style: TextStyle(
                              color: VaultColors.ink,
                              fontFamily: 'serif',
                              fontSize: 30,
                              height: 1.05,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      const VaultArchMark(size: 44),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _row(
                    icon: progress.muted ? Icons.volume_off : Icons.volume_up,
                    label: progress.muted ? 'Sound: off' : 'Sound: on',
                    onTap: onToggleMute,
                  ),
                  const SizedBox(height: 10),
                  _row(
                    icon: progress.musicMuted
                        ? Icons.music_off
                        : Icons.music_note,
                    label: progress.musicMuted ? 'Music: off' : 'Music: on',
                    onTap: onToggleMusic ?? onToggleMute,
                  ),
                  const SizedBox(height: 10),
                  _row(
                    icon: Icons.public,
                    label:
                        'Worlds: ${allWorlds.where((w) => w.isPlayable).length} open · ${allWorlds.length} planned',
                    onTap: onBack,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Landscape stays locked for the best heist view. '
                    'Progress is saved on this device. Ads are not connected yet; '
                    'Remove Ads arrives with Google Play Billing.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: VaultColors.ink.withOpacity(0.62),
                      fontSize: 12.5,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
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
      color: VaultColors.ivory,
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: () {
          sound.play(Sfx.click);
          onTap();
        },
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: VaultColors.ink.withOpacity(0.14)),
          ),
          child: Row(
            children: [
              Icon(icon, color: VaultColors.emerald, size: 20),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: VaultColors.ink,
                    fontSize: 15.5,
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
