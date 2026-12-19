/// Splash + animated in-game story intro (drawn in code, skippable).
/// No external video: scenes are animated with Flutter itself.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/sound_service.dart';
import 'menu_screens.dart';
import 'vault_painter.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1400))
      ..forward();
    _timer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VaultColors.bgDeep,
      body: VaultBackdrop(
        child: SafeArea(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onDone,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: FadeTransition(
                  opacity: CurvedAnimation(parent: _c, curve: Curves.easeOut),
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.92, end: 1).animate(
                        CurvedAnimation(parent: _c, curve: Curves.easeOutBack)),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.vpn_key,
                            size: 72, color: VaultColors.goldBright),
                        const SizedBox(height: 16),
                        const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Vault of the Little Thief',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: VaultColors.goldBright,
                              fontSize: 44,
                              fontWeight: FontWeight.w900,
                              shadows: [
                                Shadow(color: Colors.black, blurRadius: 18)
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Sneak. Wall-jump. Empty every vault.',
                          style: TextStyle(
                              color: VaultColors.cream,
                              fontSize: 17,
                              fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 22),
                        const SizedBox(
                          width: 180,
                          child: LinearProgressIndicator(
                            color: VaultColors.gold,
                            backgroundColor: Color(0xFF2A3350),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Tap to continue',
                          style: TextStyle(
                              color: VaultColors.cream.withOpacity(0.75),
                              fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Scene {
  const _Scene(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;
}

const _scenes = [
  _Scene(
    Icons.nightlight_round,
    'The legend of the three vaults',
    'Under the old city sleep three golden vaults, guarded by saws, '
        'lasers and watchful guards. No one has ever emptied them… '
        'until tonight.',
  ),
  _Scene(
    Icons.vpn_key,
    'One little thief',
    'You are the Little Thief: small, quick and fearless. Sneak in, '
        'grab every gold coin, hunt the hidden treasure, and reach '
        'the chest to crack each vault.',
  ),
  _Scene(
    Icons.sports_esports,
    'How to play',
    'Move with ◀ ▶ and jump with the big gold button. Hold jump to '
        'leap higher. Slide down walls and jump again to climb shafts. '
        'Lasers blink before they burn — cross while dark!',
  ),
];

class StoryIntroScreen extends StatefulWidget {
  const StoryIntroScreen(
      {super.key, required this.sound, required this.onDone, this.onBack});
  final SoundService sound;
  final VoidCallback onDone;

  /// Leave the story (first scene's back button). Defaults to [onDone].
  final VoidCallback? onBack;

  @override
  State<StoryIntroScreen> createState() => _StoryIntroScreenState();
}

class _StoryIntroScreenState extends State<StoryIntroScreen>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  late final AnimationController _c;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..forward();
    _armTimer();
  }

  void _armTimer() {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 5), _next);
  }

  void _previous() {
    if (_index <= 0) {
      (widget.onBack ?? widget.onDone)();
      return;
    }
    setState(() => _index--);
    _c.forward(from: 0);
    _armTimer();
  }

  void _next() {
    if (!mounted) return;
    if (_index >= _scenes.length - 1) {
      widget.onDone();
      return;
    }
    setState(() => _index++);
    _c.forward(from: 0);
    _armTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scenes[_index];
    final last = _index == _scenes.length - 1;
    return Scaffold(
      backgroundColor: VaultColors.bgDeep,
      body: VaultBackdrop(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 430;
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                    horizontal: 24, vertical: compact ? 12 : 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      minHeight: math.max(
                          0, constraints.maxHeight - (compact ? 24 : 48))),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedBuilder(
                            animation: _c,
                            builder: (context, child) {
                              final bob = math.sin(_c.value * math.pi * 2) * 6;
                              return Transform.translate(
                                offset: Offset(0, bob),
                                child: Opacity(
                                  opacity: _c.value.clamp(0.0, 1.0),
                                  child: child,
                                ),
                              );
                            },
                            child: Container(
                              width: compact ? 84 : 112,
                              height: compact ? 84 : 112,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: VaultColors.gold.withOpacity(0.18),
                                border: Border.all(
                                    color: VaultColors.gold, width: 2),
                              ),
                              child: Icon(scene.icon,
                                  size: compact ? 44 : 58,
                                  color: VaultColors.goldBright),
                            ),
                          ),
                          SizedBox(height: compact ? 12 : 20),
                          Text(
                            scene.title,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: VaultColors.goldBright,
                              fontSize: compact ? 26 : 34,
                              fontWeight: FontWeight.w900,
                              shadows: const [
                                Shadow(color: Colors.black, blurRadius: 14)
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            scene.body,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: VaultColors.cream,
                              fontSize: compact ? 15 : 17,
                              height: 1.45,
                              shadows: const [
                                Shadow(color: Colors.black, blurRadius: 10)
                              ],
                            ),
                          ),
                          SizedBox(height: compact ? 14 : 22),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < _scenes.length; i++)
                                Container(
                                  width: i == _index ? 26 : 10,
                                  height: 10,
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  decoration: BoxDecoration(
                                    color: i == _index
                                        ? VaultColors.gold
                                        : VaultColors.cream.withOpacity(0.35),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(height: compact ? 14 : 22),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 12,
                            runSpacing: 10,
                            children: [
                              _button(
                                label: 'Back',
                                icon: Icons.arrow_back,
                                onTap: _previous,
                              ),
                              _button(
                                label: 'Skip story',
                                icon: Icons.skip_next,
                                onTap: widget.onDone,
                              ),
                              _button(
                                label: last ? 'Start the heist' : 'Next',
                                icon: last
                                    ? Icons.play_arrow
                                    : Icons.arrow_forward,
                                primary: true,
                                onTap: _next,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _button({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    bool primary = false,
  }) {
    final fg = primary ? const Color(0xFF241A05) : VaultColors.cream;
    return Material(
      color: primary ? VaultColors.gold : const Color(0xFF232C47),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          widget.sound.play(Sfx.click);
          onTap();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 50, minWidth: 150),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: VaultColors.gold.withOpacity(primary ? 1 : 0.5)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: fg),
              const SizedBox(width: 8),
              Flexible(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: fg, fontSize: 16, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
