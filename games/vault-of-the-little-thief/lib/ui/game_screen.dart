/// The playable screen: fixed-step simulation driven by a Ticker,
/// touch buttons + keyboard, HUD, pause / death / completion overlays.
library;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../engine/level.dart';
import '../engine/world.dart';
import '../services/progress_store.dart';
import '../services/sound_service.dart';
import 'particles.dart';
import 'vault_painter.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.level,
    required this.sound,
    required this.onComplete,
    required this.onExit,
    required this.onNextLevel,
    this.onHome,
    required this.hasNextLevel,
    this.initiallyPaused = false,
    this.debugInitialWorld,
  });

  final LevelDef level;
  final SoundService sound;

  /// Called once when the chest is reached (records progress).
  final void Function(LevelResult result) onComplete;

  /// Leave to level select / menu.
  final VoidCallback onExit;

  /// Back to the main menu (pause / complete overlays).
  final VoidCallback? onHome;

  /// Advance to the next level (only when [hasNextLevel]).
  final VoidCallback onNextLevel;
  final bool hasNextLevel;
  final bool initiallyPaused;

  /// Test/screenshot hook: start from a prepared world state.
  final World? debugInitialWorld;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late World _world;
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  final ParticleSystem _particles = ParticleSystem();
  final FocusNode _focusNode = FocusNode();

  bool _paused = false;
  bool _left = false;
  bool _right = false;
  bool _jumpHeld = false;
  bool _jumpPressQueued = false;
  bool _jumpReleaseQueued = false;
  bool _completionReported = false;
  String _deathCause = '';

  @override
  void initState() {
    super.initState();
    _world = widget.debugInitialWorld ?? World(widget.level);
    _paused = widget.initiallyPaused;
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _restart() {
    setState(() {
      _world = World(widget.level);
      _particles.clear();
      _paused = false;
      _completionReported = false;
      _left = _right = _jumpHeld = false;
    });
    widget.sound.play(Sfx.click);
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 0.0
        : (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (_paused || dt <= 0) return;
    _world.advance(dt.clamp(0.0, 0.05), () {
      final input = Input(
        left: _left,
        right: _right,
        jumpPressed: _jumpPressQueued,
        jumpReleased: _jumpReleaseQueued,
        jumpHeld: _jumpHeld,
      );
      _jumpPressQueued = false;
      _jumpReleaseQueued = false;
      return input;
    });
    _particles.update(dt.clamp(0.0, 0.05));
    _handleEvents();
    if (mounted) setState(() {});
  }

  void _handleEvents() {
    for (final e in _world.drainEvents()) {
      switch (e.type) {
        case GameEventType.jump:
          widget.sound.play(Sfx.jump);
          _particles.burst(e.x, _world.feetY,
              count: 6, color: const Color(0xFFB8C0D4), speed: 70, life: 0.35);
        case GameEventType.wallJump:
          widget.sound.play(Sfx.wallJump);
        case GameEventType.land:
          widget.sound.play(Sfx.land);
          _particles.burst(e.x, e.y,
              count: 8, color: const Color(0xFF9AA3B8), speed: 85, life: 0.4);
        case GameEventType.gold:
          widget.sound.play(Sfx.gold);
          _particles.burst(e.x, e.y,
              count: 14, color: VaultColors.goldBright, speed: 130);
        case GameEventType.treasure:
          widget.sound.play(Sfx.treasure);
          _particles.burst(e.x, e.y,
              count: 30, color: const Color(0xFFB78CFF), speed: 190, life: 0.8);
        case GameEventType.checkpoint:
          widget.sound.play(Sfx.checkpoint);
          _particles.burst(e.x, e.y,
              count: 16, color: const Color(0xFF2EE6A8), speed: 120);
        case GameEventType.death:
          _deathCause = e.label;
          widget.sound.play(Sfx.death);
          _particles.burst(e.x, e.y,
              count: 34, color: VaultColors.teal, speed: 230, life: 0.8);
          _particles.burst(e.x, e.y,
              count: 16, color: VaultColors.danger, speed: 170, life: 0.6);
        case GameEventType.respawn:
          _particles.burst(e.x, e.y,
              count: 16, color: VaultColors.teal, speed: 120);
        case GameEventType.fallerDrop:
          widget.sound.play(Sfx.trap);
        case GameEventType.fallerLand:
          widget.sound.play(Sfx.trap);
          _particles.burst(e.x, e.y,
              count: 18, color: const Color(0xFF9AA3B8), speed: 150);
        case GameEventType.complete:
          widget.sound.play(Sfx.door);
          widget.sound.play(Sfx.complete);
          _particles.burst(e.x, e.y,
              count: 60, color: VaultColors.goldBright, speed: 280, life: 1.1);
          _particles.burst(e.x, e.y,
              count: 36, color: VaultColors.teal, speed: 210, life: 1.0);
          if (!_completionReported) {
            _completionReported = true;
            widget.onComplete(LevelResult(
              gold: _world.goldCount,
              treasures: _world.treasureCount,
              deaths: _world.deaths,
              seconds: _world.completedAt,
            ));
          }
      }
    }
  }

  void _setJump(bool held) {
    if (held && !_jumpHeld) _jumpPressQueued = true;
    if (!held && _jumpHeld) _jumpReleaseQueued = true;
    _jumpHeld = held;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final down = event is KeyDownEvent || event is KeyRepeatEvent;
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      _left = down;
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyD) {
      _right = down;
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.keyW) {
      if (event is! KeyRepeatEvent) _setJump(down);
      return KeyEventResult.handled;
    }
    if (down && event is! KeyRepeatEvent) {
      if (key == LogicalKeyboardKey.keyP || key == LogicalKeyboardKey.escape) {
        setState(() => _paused = !_paused);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyR) {
        _restart();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  String get _deathText => switch (_deathCause) {
        'spikes' => 'Ouch! The spikes got you.',
        'saw' => 'Sliced by a saw blade!',
        'laser' => 'Zapped by the laser beam!',
        'guard' => 'Caught by the guard!',
        'crushed' => 'Crushed by falling stone!',
        'fall' => 'You fell into the dark!',
        _ => 'The vault got you this time.',
      };

  /// System back inside the game: completed/dead -> exit to the
  /// world's levels; paused -> resume; playing -> pause (never a
  /// surprise exit mid-heist).
  void _handleSystemBack() {
    if (_world.completed || _world.dead) {
      widget.onExit();
    } else if (_paused) {
      setState(() => _paused = false);
    } else {
      setState(() => _paused = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleSystemBack();
      },
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          backgroundColor: VaultColors.bgDeep,
          // HUD and touch controls live in reserved bars OUTSIDE the play
          // area, so buttons can never hide the thief, traps, gold or goal
          // on any phone size or orientation.
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final sideControls =
                    constraints.maxWidth > constraints.maxHeight &&
                        constraints.maxWidth >= 640;
                final playArea = Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: VaultPainter(
                              world: _world, particles: _particles),
                        ),
                      ),
                      if (_world.dead && !_world.completed) _deathOverlay(),
                      if (_paused && !_world.completed) _pauseOverlay(),
                      if (_world.completed) _completeOverlay(),
                    ],
                  ),
                );
                if (sideControls) {
                  // Wide landscape: controls in side columns using the
                  // letterbox space, play area keeps almost full height.
                  return Column(
                    children: [
                      _hud(),
                      Expanded(
                        child: Row(
                          children: [
                            _sideControls(left: true),
                            playArea,
                            _sideControls(left: false),
                          ],
                        ),
                      ),
                    ],
                  );
                }
                return Column(
                  children: [
                    _hud(),
                    playArea,
                    _touchControls(),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  bool get _controlsActive => !_world.completed && !_world.dead && !_paused;

  Widget _sideControls({required bool left}) {
    // Competitor-standard two-thumb layout, kept OUTSIDE the play area:
    // move-left and move-right side by side in one reserved column on
    // the left, the big jump button alone in the opposite column.
    return Container(
      width: left ? 156 : 92,
      color: VaultColors.bgDeep,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      child: Opacity(
        opacity: _controlsActive ? 1 : 0.35,
        child: IgnorePointer(
          ignoring: !_controlsActive,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (left)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _touchButton(
                      icon: Icons.arrow_back,
                      label: 'Move left',
                      onChanged: (v) => _left = v,
                    ),
                    const SizedBox(width: 10),
                    _touchButton(
                      icon: Icons.arrow_forward,
                      label: 'Move right',
                      onChanged: (v) => _right = v,
                    ),
                  ],
                )
              else
                _touchButton(
                  icon: Icons.arrow_upward,
                  label: 'Jump',
                  big: true,
                  onChanged: _setJump,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hud() {
    final level = widget.level;
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 860;
        final veryNarrow = constraints.maxWidth < 430;
        return Container(
          color: VaultColors.bgDeep,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              _hudButton(Icons.arrow_back, 'Back to levels', widget.onExit),
              const SizedBox(width: 8),
              Flexible(
                  child: _chip(
                      Icons.vpn_key,
                      narrow
                          ? 'Level ${level.id}'
                          : 'Level ${level.id} · ${level.name}')),
              if (!veryNarrow) ...[
                const SizedBox(width: 8),
                _chip(Icons.monetization_on,
                    '${_world.goldCount}/${level.totalGold}',
                    color: VaultColors.goldBright),
              ],
              if (!narrow) ...[
                const SizedBox(width: 8),
                _chip(Icons.diamond,
                    '${_world.treasureCount}/${level.totalTreasures}',
                    color: const Color(0xFFB78CFF)),
              ],
              if (constraints.maxWidth >= 700) ...[
                const Spacer(),
                _chip(Icons.timer, '${_world.time.toStringAsFixed(0)}s'),
                const SizedBox(width: 8),
                _chip(Icons.heart_broken, '${_world.deaths}',
                    color: const Color(0xFFFF8A8E)),
              ] else
                const Spacer(),
              const SizedBox(width: 8),
              _hudButton(Icons.restart_alt, 'Restart level', _restart),
              const SizedBox(width: 6),
              _hudButton(
                _paused ? Icons.play_arrow : Icons.pause,
                _paused ? 'Resume' : 'Pause',
                () => setState(() => _paused = !_paused),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _chip(IconData icon, String text, {Color color = VaultColors.cream}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: VaultColors.gold.withOpacity(0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w700, fontSize: 14)),
          ),
        ],
      ),
    );
  }

  Widget _hudButton(IconData icon, String tooltip, VoidCallback onTap) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withOpacity(0.45),
        shape: CircleBorder(
          side: BorderSide(color: VaultColors.gold.withOpacity(0.45)),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(icon, size: 20, color: VaultColors.cream),
          ),
        ),
      ),
    );
  }

  Widget _touchControls() {
    final active = _controlsActive;
    return LayoutBuilder(
      builder: (context, constraints) {
        final shortest = constraints.maxWidth < 500;
        final barHeight = shortest ? 88.0 : 96.0;
        return Container(
          height: barHeight,
          color: VaultColors.bgDeep,
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
          child: Opacity(
            opacity: active ? 1 : 0.35,
            child: IgnorePointer(
              ignoring: !active,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _touchButton(
                    icon: Icons.arrow_back,
                    label: 'Move left',
                    onChanged: (v) => _left = v,
                  ),
                  const SizedBox(width: 14),
                  _touchButton(
                    icon: Icons.arrow_forward,
                    label: 'Move right',
                    onChanged: (v) => _right = v,
                  ),
                  const Spacer(),
                  _touchButton(
                    icon: Icons.arrow_upward,
                    label: 'Jump',
                    big: true,
                    onChanged: _setJump,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _touchButton({
    required IconData icon,
    required String label,
    required ValueChanged<bool> onChanged,
    bool big = false,
  }) {
    final size = big ? 76.0 : 64.0;
    return Semantics(
      button: true,
      label: label,
      child: Listener(
        onPointerDown: (_) => onChanged(true),
        onPointerUp: (_) => onChanged(false),
        onPointerCancel: (_) => onChanged(false),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: (big ? VaultColors.gold : Colors.black)
                .withOpacity(big ? 0.30 : 0.42),
            border: Border.all(
              color: VaultColors.gold.withOpacity(big ? 0.95 : 0.6),
              width: big ? 2.4 : 1.8,
            ),
          ),
          child: Icon(icon,
              size: big ? 40 : 32,
              color: big ? VaultColors.goldBright : VaultColors.cream),
        ),
      ),
    );
  }

  Widget _overlayCard({required List<Widget> children}) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.55),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 430;
            return SingleChildScrollView(
              padding: EdgeInsets.all(compact ? 10 : 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - (compact ? 20 : 40)),
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 430),
                    padding: EdgeInsets.fromLTRB(
                        24, compact ? 14 : 24, 24, compact ? 14 : 24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF171E33),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: VaultColors.gold, width: 1.8),
                      boxShadow: [
                        BoxShadow(
                            color: VaultColors.gold.withOpacity(0.25),
                            blurRadius: 34,
                            spreadRadius: 2),
                      ],
                    ),
                    child: Column(
                        mainAxisSize: MainAxisSize.min, children: children),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _title(String text, {double size = 30}) => Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: VaultColors.goldBright,
          fontSize: size,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
        ),
      );

  Widget _subtitle(String text) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: VaultColors.cream, fontSize: 15.5),
        ),
      );

  Widget _menuButton(String label, IconData icon, VoidCallback onTap,
      {bool primary = false}) {
    final fg = primary ? const Color(0xFF241A05) : VaultColors.cream;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        width: double.infinity,
        child: Material(
          color: primary ? VaultColors.gold : const Color(0xFF2A3350),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              widget.sound.play(Sfx.click);
              onTap();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: VaultColors.gold.withOpacity(primary ? 1 : 0.4)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: fg),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        )),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 1-3 star rating, the genre-standard results language:
  /// finish = 1, hidden treasure = 2, most gold + few deaths = 3.
  int get _stars {
    final level = widget.level;
    var stars = 1;
    if (_world.treasureCount >= level.totalTreasures) stars++;
    if (_world.goldCount >= (level.totalGold * 0.75).ceil() &&
        _world.deaths <= 2) {
      stars++;
    }
    return stars.clamp(1, 3);
  }

  Widget _starRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 3; i++)
          Icon(
            i < _stars ? Icons.star : Icons.star_border,
            size: 44,
            color: i < _stars
                ? VaultColors.goldBright
                : VaultColors.cream.withOpacity(0.35),
          ),
      ],
    );
  }

  Widget _pauseOverlay() {
    return _overlayCard(children: [
      const Icon(Icons.pause_circle_filled,
          size: 52, color: VaultColors.goldBright),
      const SizedBox(height: 10),
      _title('Paused'),
      _subtitle(widget.level.hint),
      _menuButton(
          'Resume', Icons.play_arrow, () => setState(() => _paused = false),
          primary: true),
      _menuButton('Restart level', Icons.restart_alt, _restart),
      _menuButton('World levels', Icons.grid_view, widget.onExit),
      _menuButton('Main menu', Icons.home, widget.onHome ?? widget.onExit),
    ]);
  }

  Widget _deathOverlay() {
    return _overlayCard(children: [
      const Icon(Icons.heart_broken, size: 52, color: VaultColors.danger),
      const SizedBox(height: 10),
      _title('Caught!', size: 28),
      _subtitle('$_deathText\nBack to the checkpoint you go…'),
      _menuButton('Retry now', Icons.replay, () {
        setState(() => _world.skipDeathPause());
      }, primary: true),
      _menuButton('World levels', Icons.grid_view, widget.onExit),
    ]);
  }

  Widget _completeOverlay() {
    final level = widget.level;
    final isFinal = !widget.hasNextLevel;
    return _overlayCard(children: [
      Icon(isFinal ? Icons.emoji_events : Icons.lock_open,
          size: 56, color: VaultColors.goldBright),
      const SizedBox(height: 10),
      _title(isFinal ? 'Master Thief!' : 'Vault Cracked!'),
      _subtitle(isFinal
          ? 'Every vault is empty and the crown jewel is yours. '
              'The Little Thief legend begins!'
          : 'You emptied the ${level.name}. '
              'The next vault is waiting…'),
      const SizedBox(height: 8),
      _starRow(),
      const SizedBox(height: 12),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          _chip(Icons.monetization_on,
              '${_world.goldCount}/${level.totalGold} gold',
              color: VaultColors.goldBright),
          _chip(Icons.diamond,
              '${_world.treasureCount}/${level.totalTreasures} treasure',
              color: const Color(0xFFB78CFF)),
          _chip(Icons.timer, '${_world.completedAt.toStringAsFixed(1)}s'),
          _chip(Icons.heart_broken, '${_world.deaths} deaths',
              color: const Color(0xFFFF8A8E)),
        ],
      ),
      if (widget.hasNextLevel)
        _menuButton('Next level', Icons.arrow_forward, widget.onNextLevel,
            primary: true),
      _menuButton('Replay level', Icons.replay, _restart, primary: isFinal),
      _menuButton('World levels', Icons.grid_view, widget.onExit),
      _menuButton('Main menu', Icons.home, widget.onHome ?? widget.onExit),
    ]);
  }
}
