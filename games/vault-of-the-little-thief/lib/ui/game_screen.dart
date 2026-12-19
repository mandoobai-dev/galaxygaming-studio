/// The playable screen: fixed-step simulation driven by a Ticker,
/// touch buttons + keyboard, HUD, pause / death / completion overlays.
library;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../engine/level.dart';
import '../engine/levels.dart';
import '../engine/world.dart';
import '../services/progress_store.dart';
import '../services/sound_service.dart';
import 'menu_screens.dart';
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
    this.upgrades = const PlayerUpgrades(),
    this.coinsAwarded = 0,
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

  /// Shop upgrades owned by the player, applied to the thief.
  final PlayerUpgrades upgrades;

  /// Coins awarded for the completion being celebrated (from progress).
  final int coinsAwarded;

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
  double _shake = 0;
  double _dustTimer = 0;

  @override
  void initState() {
    super.initState();
    _world = widget.debugInitialWorld ??
        World(widget.level, upgrades: widget.upgrades);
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
      _world = World(widget.level, upgrades: widget.upgrades);
      _particles.clear();
      _paused = false;
      _completionReported = false;
      _left = _right = _jumpHeld = false;
      _shake = 0;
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
    _shake = (_shake - dt * 3.2).clamp(0.0, 1.0);
    _dustTimer -= dt;
    if (_dustTimer <= 0 && !_world.dead && !_world.completed) {
      if (_world.wallSliding) {
        _particles.burst(_world.centerX + _world.wallDir * 14, _world.centerY,
            count: 3, color: VaultColors.apricot, speed: 45, life: 0.3);
        _dustTimer = 0.07;
      } else if (_world.grounded && _world.vx.abs() > 190) {
        _particles.burst(_world.centerX - _world.facing * 12, _world.feetY - 2,
            count: 2, color: VaultColors.emeraldSoft, speed: 38, life: 0.32);
        _dustTimer = 0.11;
      }
    }
    _handleEvents();
    if (mounted) setState(() {});
  }

  void _handleEvents() {
    for (final e in _world.drainEvents()) {
      switch (e.type) {
        case GameEventType.jump:
          widget.sound.play(Sfx.jump);
          _particles.burst(e.x, _world.feetY,
              count: 7, color: VaultColors.apricot, speed: 76, life: 0.38);
        case GameEventType.wallJump:
          widget.sound.play(Sfx.wallJump);
          _particles.burst(e.x, e.y,
              count: 8, color: VaultColors.emeraldSoft, speed: 92, life: 0.4);
        case GameEventType.land:
          widget.sound.play(Sfx.land);
          _particles.burst(e.x, e.y,
              count: 10, color: VaultColors.apricot, speed: 96, life: 0.45);
        case GameEventType.gold:
          widget.sound.play(Sfx.gold);
          _particles.burst(e.x, e.y,
              count: 14, color: const Color(0xFFFFD977), speed: 130);
        case GameEventType.treasure:
          widget.sound.play(Sfx.treasure);
          _particles.burst(e.x, e.y,
              count: 30, color: const Color(0xFFB78CFF), speed: 190, life: 0.8);
        case GameEventType.checkpoint:
          widget.sound.play(Sfx.checkpoint);
          _particles.burst(e.x, e.y,
              count: 16, color: VaultColors.emerald, speed: 120);
        case GameEventType.death:
          _deathCause = e.label;
          _shake = 0.85;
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
          _shake = _shake < 0.45 ? 0.45 : _shake;
          _particles.burst(e.x, e.y,
              count: 18, color: const Color(0xFF9AA3B8), speed: 150);
        case GameEventType.crumbleShake:
          widget.sound.play(Sfx.trap);
          _particles.burst(e.x, e.y,
              count: 8, color: VaultColors.apricot, speed: 70, life: 0.4);
        case GameEventType.crumbleDrop:
          widget.sound.play(Sfx.trap);
          _particles.burst(e.x, e.y,
              count: 18, color: VaultColors.apricot, speed: 150, life: 0.65);
        case GameEventType.shieldSaved:
          widget.sound.play(Sfx.checkpoint);
          _shake = _shake < 0.35 ? 0.35 : _shake;
          _particles.burst(e.x, e.y,
              count: 26, color: VaultColors.apricot, speed: 180, life: 0.7);
        case GameEventType.spring:
          widget.sound.play(Sfx.jump);
          _particles.burst(e.x, e.y,
              count: 14, color: VaultColors.coral, speed: 130, life: 0.45);
        case GameEventType.key:
          widget.sound.play(Sfx.treasure);
          _particles.burst(e.x, e.y,
              count: 22, color: VaultColors.apricot, speed: 160, life: 0.7);
        case GameEventType.doorOpen:
          widget.sound.play(Sfx.door);
          _shake = _shake < 0.3 ? 0.3 : _shake;
        case GameEventType.alert:
          widget.sound.play(Sfx.trap);
          _particles.burst(e.x, e.y,
              count: 12, color: VaultColors.danger, speed: 110, life: 0.4);
        case GameEventType.complete:
          widget.sound.play(Sfx.door);
          widget.sound.play(Sfx.complete);
          _particles.burst(e.x, e.y,
              count: 60, color: const Color(0xFFFFD977), speed: 280, life: 1.1);
          _particles.burst(e.x, e.y,
              count: 36, color: VaultColors.teal, speed: 210, life: 1.0);
          _shake = _shake < 0.3 ? 0.3 : _shake;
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
          backgroundColor: VaultColors.ivory,
          // Full-screen play: the vault fills the whole display edge to
          // edge (the painter widens the visible hall instead of
          // stretching). HUD and touch controls float above it as
          // translucent, raised, inset controls, so the thief, traps,
          // gold and goal stay visible through and around them.
          body: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: VaultPainter(
                    world: _world,
                    particles: _particles,
                    shake: Offset(
                      _shake * 5 * ((_world.time * 47).floor().isEven ? 1 : -1),
                      _shake * 3 * ((_world.time * 39).floor().isEven ? -1 : 1),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned(top: 0, left: 0, right: 0, child: _hud()),
                    Positioned(
                      left: 26,
                      bottom: 34,
                      child: _controlCluster(leftSide: true),
                    ),
                    Positioned(
                      right: 26,
                      bottom: 34,
                      child: _controlCluster(leftSide: false),
                    ),
                  ],
                ),
              ),
              if (_world.dead && !_world.completed) _deathOverlay(),
              if (_paused && !_world.completed) _pauseOverlay(),
              if (_world.completed) _completeOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  bool get _controlsActive => !_world.completed && !_world.dead && !_paused;

  Widget _controlCluster({required bool leftSide}) {
    // Two-thumb layout: move-left and move-right side by side on the
    // left, big jump opposite on the right. Raised and inset from the
    // edges, translucent so the vault shows through.
    return Opacity(
      opacity: _controlsActive ? 0.82 : 0.30,
      child: IgnorePointer(
        ignoring: !_controlsActive,
        child: leftSide
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _touchButton(
                    icon: Icons.arrow_back,
                    label: 'Move left',
                    onChanged: (v) => _left = v,
                  ),
                  const SizedBox(width: 12),
                  _touchButton(
                    icon: Icons.arrow_forward,
                    label: 'Move right',
                    onChanged: (v) => _right = v,
                  ),
                ],
              )
            : _touchButton(
                icon: Icons.arrow_upward,
                label: 'Jump',
                big: true,
                onChanged: _setJump,
              ),
      ),
    );
  }

  Widget _hud() {
    final level = widget.level;
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 1020;
        final veryNarrow = constraints.maxWidth < 430;
        return Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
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
                    color: VaultColors.apricot),
              ],
              if (_world.shieldActive) ...[
                const SizedBox(width: 8),
                _chip(Icons.shield, 'Shield x${_world.shieldCharges}',
                    color: VaultColors.apricot),
              ],
              if (!narrow) ...[
                const SizedBox(width: 8),
                _chip(Icons.diamond,
                    '${_world.treasureCount}/${level.totalTreasures}',
                    color: const Color(0xFF7A6FC0)),
              ],
              if (constraints.maxWidth >= 700) ...[
                const Spacer(),
                _chip(Icons.timer, '${_world.time.toStringAsFixed(0)}s'),
                const SizedBox(width: 8),
                _chip(Icons.heart_broken, '${_world.deaths}',
                    color: VaultColors.coral),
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

  Widget _chip(IconData icon, String text, {Color color = VaultColors.ink}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: VaultColors.paper.withOpacity(0.78),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: VaultColors.ink.withOpacity(0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: VaultColors.ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _hudButton(IconData icon, String tooltip, VoidCallback onTap) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: VaultColors.paper.withOpacity(0.78),
        shape: CircleBorder(
          side: BorderSide(color: VaultColors.ink.withOpacity(0.16)),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, size: 18, color: VaultColors.ink),
          ),
        ),
      ),
    );
  }

  Widget _touchButton({
    required IconData icon,
    required String label,
    required ValueChanged<bool> onChanged,
    bool big = false,
  }) {
    final size = big ? 66.0 : 58.0;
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
            color: big
                ? VaultColors.coral.withOpacity(0.82)
                : VaultColors.paper.withOpacity(0.72),
            border: Border.all(
              color:
                  big ? VaultColors.coral : VaultColors.ink.withOpacity(0.20),
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: VaultColors.ink.withOpacity(0.10),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Icon(icon,
              size: big ? 34 : 27, color: big ? Colors.white : VaultColors.ink),
        ),
      ),
    );
  }

  Widget _overlayCard({required List<Widget> children}) {
    return Positioned.fill(
      child: Padding(
        // Leave the HUD row tappable above the dimmed card area.
        padding: const EdgeInsets.only(top: 52),
        child: Container(
          color: VaultColors.ink.withOpacity(0.42),
          padding: const EdgeInsets.all(12),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 13, 24, 15),
                decoration: BoxDecoration(
                  color: VaultColors.paper,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: VaultColors.ink.withOpacity(0.10)),
                  boxShadow: [
                    BoxShadow(
                      color: VaultColors.ink.withOpacity(0.16),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child:
                    Column(mainAxisSize: MainAxisSize.min, children: children),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _eyebrow(String text) => Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: VaultColors.coral,
          fontSize: 11,
          fontWeight: FontWeight.w900,
          letterSpacing: 2.4,
        ),
      );

  Widget _title(String text, {double size = 31}) => Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: VaultColors.ink,
          fontFamily: 'serif',
          fontSize: size,
          height: 1.05,
          fontWeight: FontWeight.w800,
        ),
      );

  Widget _subtitle(String text) => Padding(
        padding: const EdgeInsets.only(top: 7),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: VaultColors.ink.withOpacity(0.64),
            fontSize: 14,
            height: 1.35,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

  Widget _menuButton(String label, IconData icon, VoidCallback onTap,
      {bool primary = false}) {
    return Expanded(
      child: museumButton(
        label: label,
        icon: icon,
        primary: primary,
        height: 42,
        compact: true,
        onTap: () {
          widget.sound.play(Sfx.click);
          onTap();
        },
      ),
    );
  }

  Widget _buttonRow(List<Widget> buttons, {double top = 12}) {
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Row(
        children: [
          for (var i = 0; i < buttons.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            buttons[i],
          ],
        ],
      ),
    );
  }

  /// 1-3 star rating: finish, hidden treasure, most gold + few deaths.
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
            size: 32,
            color: i < _stars
                ? VaultColors.apricot
                : VaultColors.ink.withOpacity(0.24),
          ),
      ],
    );
  }

  Widget _pauseOverlay() {
    return _overlayCard(children: [
      _eyebrow('LEVEL ${widget.level.id} · ${widget.level.name.toUpperCase()}'),
      const SizedBox(height: 6),
      _title('Paused'),
      _buttonRow([
        _menuButton(
            'Resume', Icons.play_arrow, () => setState(() => _paused = false),
            primary: true),
        _menuButton('Restart', Icons.restart_alt, _restart),
      ]),
      _buttonRow([
        _menuButton('Levels', Icons.grid_view, widget.onExit),
        _menuButton('Main menu', Icons.home, widget.onHome ?? widget.onExit),
      ], top: 10),
    ]);
  }

  Widget _deathOverlay() {
    return _overlayCard(children: [
      _eyebrow('LEVEL ${widget.level.id} · ${widget.level.name.toUpperCase()}'),
      const SizedBox(height: 6),
      _title('Caught!', size: 32),
      _subtitle('$_deathText Back to the checkpoint you go.'),
      _buttonRow([
        _menuButton('Try again', Icons.replay, () {
          setState(() => _world.skipDeathPause());
        }, primary: true),
        _menuButton('Levels', Icons.grid_view, widget.onExit),
        _menuButton('Main menu', Icons.home, widget.onHome ?? widget.onExit),
      ]),
    ]);
  }

  Widget _completeOverlay() {
    final level = widget.level;
    final isFinal = !widget.hasNextLevel;
    return _overlayCard(children: [
      _eyebrow('LEVEL ${level.id} COMPLETE'),
      const SizedBox(height: 6),
      _title(isFinal ? 'Master Thief!' : 'Vault cracked!'),
      const SizedBox(height: 5),
      _starRow(),
      const SizedBox(height: 9),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          museumChip(Icons.monetization_on,
              '${_world.goldCount}/${level.totalGold} gold'),
          museumChip(
            Icons.diamond,
            _world.treasureCount >= level.totalTreasures
                ? 'Treasure found'
                : 'Treasure missed',
            dot: VaultColors.emerald,
          ),
          museumChip(
              Icons.timer, 'Time ${_world.completedAt.toStringAsFixed(0)}s',
              dot: VaultColors.coral),
          if (widget.coinsAwarded > 0)
            museumChip(Icons.savings, '+${widget.coinsAwarded} coins',
                dot: VaultColors.apricot),
        ],
      ),
      _buttonRow([
        _menuButton('Replay', Icons.replay, _restart, primary: isFinal),
        if (widget.hasNextLevel)
          _menuButton('Next level', Icons.arrow_forward, widget.onNextLevel,
              primary: true),
        _menuButton('Main menu', Icons.home, widget.onHome ?? widget.onExit),
      ]),
      const SizedBox(height: 8),
      Text(
        '${level.name} · ${worldForLevel(level.id).name}',
        style: TextStyle(
          color: VaultColors.ink.withOpacity(0.55),
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    ]);
  }
}
