/// Vault of the Little Thief — قبو اللص الصغير
/// An original 2D puzzle-platformer: sneak through three trap-filled
/// vaults, wall-jump shafts, dodge lasers and guards, steal the gold.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'engine/levels.dart';
import 'services/progress_store.dart';
import 'services/sound_service.dart';
import 'ui/game_screen.dart';
import 'ui/intro_screens.dart';
import 'ui/menu_screens.dart';
import 'ui/vault_painter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Playable in every orientation; layout reserves HUD/control bars
  // outside the play area and adapts to tall/short phones.
  SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(ThiefVaultApp(
    store: SharedPrefsProgressStore(),
    sound: AudioPlayersSoundService(),
  ));
}

enum _Screen { splash, story, menu, levels, game }

class ThiefVaultApp extends StatefulWidget {
  const ThiefVaultApp({
    super.key,
    required this.store,
    required this.sound,
    this.initialProgress,
    this.showIntro = true,
  });

  final ProgressStore store;
  final SoundService sound;

  /// Injected in tests to skip the async load.
  final Progress? initialProgress;

  /// Splash + story on launch (tests may skip straight to the menu).
  final bool showIntro;

  @override
  State<ThiefVaultApp> createState() => _ThiefVaultAppState();
}

class _ThiefVaultAppState extends State<ThiefVaultApp> {
  Progress? _progress;
  late _Screen _screen = widget.showIntro ? _Screen.splash : _Screen.menu;
  int _currentLevel = 1;

  @override
  void initState() {
    super.initState();
    _progress = widget.initialProgress;
    if (_progress == null) {
      widget.store.load().then((p) {
        if (!mounted) return;
        setState(() => _progress = p);
        widget.sound.muted = p.muted;
        widget.sound.startMusic();
      });
    } else {
      widget.sound.muted = _progress!.muted;
      widget.sound.startMusic();
    }
  }

  @override
  void dispose() {
    widget.sound.dispose();
    super.dispose();
  }

  void _save() {
    final p = _progress;
    if (p != null) {
      // ignore: discarded_futures
      widget.store.save(p);
    }
  }

  void _toggleMute() {
    final p = _progress!;
    setState(() => p.muted = !p.muted);
    widget.sound.muted = p.muted;
    if (p.muted) {
      widget.sound.stopMusic();
    } else {
      widget.sound.startMusic();
    }
    _save();
  }

  void _playLevel(int levelId) {
    setState(() {
      _currentLevel = levelId;
      _screen = _Screen.game;
    });
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    return MaterialApp(
      title: 'Vault of the Little Thief',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Roboto',
        brightness: Brightness.dark,
        scaffoldBackgroundColor: VaultColors.bgDeep,
        colorScheme: const ColorScheme.dark(
          primary: VaultColors.gold,
          secondary: VaultColors.teal,
          surface: Color(0xFF171E33),
        ),
        useMaterial3: true,
      ),
      home: progress == null
          ? const Scaffold(
              body: Center(
                child: CircularProgressIndicator(color: VaultColors.gold),
              ),
            )
          : switch (_screen) {
              _Screen.splash => SplashScreen(
                  onDone: () => setState(() => _screen = _Screen.story)),
              _Screen.story => StoryIntroScreen(
                  sound: widget.sound,
                  onDone: () => setState(() => _screen = _Screen.menu)),
              _Screen.menu => MenuScreen(
                  progress: progress,
                  sound: widget.sound,
                  onPlay: () => _playLevel(
                      progress.unlockedLevels.clamp(1, allLevels.length)),
                  onLevels: () => setState(() => _screen = _Screen.levels),
                  onToggleMute: _toggleMute,
                  onStory: () => setState(() => _screen = _Screen.story),
                ),
              _Screen.levels => LevelSelectScreen(
                  progress: progress,
                  sound: widget.sound,
                  onPick: _playLevel,
                  onBack: () => setState(() => _screen = _Screen.menu),
                ),
              _Screen.game => GameScreen(
                  // Fresh state per level entry / next-level jump.
                  key: ValueKey('game-$_currentLevel'),
                  level: allLevels[_currentLevel - 1],
                  sound: widget.sound,
                  hasNextLevel: _currentLevel < allLevels.length,
                  onComplete: (result) {
                    progress.recordCompletion(
                        _currentLevel, result, allLevels.length);
                    _save();
                    setState(() {});
                  },
                  onExit: () => setState(() => _screen = _Screen.levels),
                  onNextLevel: () => _playLevel(_currentLevel + 1),
                ),
            },
    );
  }
}
