/// Vault of the Little Thief
/// An original 2D puzzle-platformer: sneak through trap-filled vaults
/// across themed worlds, wall-jump shafts, dodge lasers and guards,
/// steal the gold. Landscape-first, like a real mobile platformer.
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

/// The game is landscape-only, from the splash to gameplay.
/// (AndroidManifest also declares sensorLandscape so even the native
/// launch screen starts sideways.)
const List<DeviceOrientation> kLandscapeOrientations = [
  DeviceOrientation.landscapeLeft,
  DeviceOrientation.landscapeRight,
];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(kLandscapeOrientations);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(ThiefVaultApp(
    store: SharedPrefsProgressStore(),
    sound: AudioPlayersSoundService(),
  ));
}

enum _Screen { splash, story, menu, worlds, levels, settings, game }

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
  int _currentWorldId = 1;

  /// Where the story returns to (launch flow and menu both land on menu,
  /// kept explicit so back behaviour is testable).
  _Screen _storyReturn = _Screen.menu;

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

  void _go(_Screen screen) => setState(() => _screen = screen);

  void _playLevel(int levelId) {
    setState(() {
      _currentLevel = levelId;
      _currentWorldId = worldForLevel(levelId).id;
      _screen = _Screen.game;
    });
  }

  /// System-back behaviour for every non-game screen. (The game screen
  /// owns its own PopScope: back pauses, back again resumes, and back
  /// from pause/completion/death exits to the world's levels. Dialogs
  /// are routes above this one, so system back closes them first.)
  ///
  /// Returns true when the back press was handled in-app; false only on
  /// the main menu, where back may leave the app as players expect.
  bool _handleBack() {
    switch (_screen) {
      case _Screen.splash:
        _go(_Screen.menu);
        return true;
      case _Screen.story:
        _go(_storyReturn);
        return true;
      case _Screen.worlds:
      case _Screen.settings:
        _go(_Screen.menu);
        return true;
      case _Screen.levels:
        _go(_Screen.worlds);
        return true;
      case _Screen.menu:
      case _Screen.game:
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    final Widget home;
    if (progress == null) {
      home = const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: VaultColors.gold),
        ),
      );
    } else {
      home = switch (_screen) {
        _Screen.splash => SplashScreen(
            onDone: () => _go(_Screen.story),
          ),
        _Screen.story => StoryIntroScreen(
            sound: widget.sound,
            onDone: () => _go(_storyReturn),
            onBack: () => _go(_storyReturn),
          ),
        _Screen.menu => MenuScreen(
            progress: progress,
            sound: widget.sound,
            onPlay: () =>
                _playLevel(progress.unlockedLevels.clamp(1, allLevels.length)),
            onLevels: () => _go(_Screen.worlds),
            onToggleMute: _toggleMute,
            onStory: () {
              _storyReturn = _Screen.menu;
              _go(_Screen.story);
            },
            onSettings: () => _go(_Screen.settings),
          ),
        _Screen.worlds => WorldSelectScreen(
            progress: progress,
            sound: widget.sound,
            onPick: (world) {
              setState(() {
                _currentWorldId = world.id;
                _screen = _Screen.levels;
              });
            },
            onBack: () => _go(_Screen.menu),
          ),
        _Screen.levels => LevelSelectScreen(
            progress: progress,
            sound: widget.sound,
            world: allWorlds.firstWhere((w) => w.id == _currentWorldId,
                orElse: () => allWorlds.first),
            onPick: _playLevel,
            onBack: () => _go(_Screen.worlds),
          ),
        _Screen.settings => SettingsScreen(
            progress: progress,
            sound: widget.sound,
            onToggleMute: _toggleMute,
            onStory: () {
              _storyReturn = _Screen.settings;
              _go(_Screen.story);
            },
            onBack: () => _go(_Screen.menu),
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
            onExit: () => _go(_Screen.levels),
            onHome: () => _go(_Screen.menu),
            onNextLevel: () => _playLevel(_currentLevel + 1),
          ),
      };
    }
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
      // One route, screens switched in state — so system back must be
      // routed by hand or it exits the app from anywhere. On the menu
      // (and in game, which handles its own back) the pop is allowed.
      home: PopScope(
        canPop: _screen == _Screen.menu,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _handleBack();
        },
        child: home,
      ),
    );
  }
}
