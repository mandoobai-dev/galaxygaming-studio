/// Vault of the Little Thief
/// An original 2D puzzle-platformer: sneak through trap-filled vaults
/// across themed worlds, wall-jump shafts, dodge lasers and guards,
/// steal the gold. Landscape-first, like a real mobile platformer.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'engine/levels.dart';
import 'engine/world.dart';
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

enum _Screen { splash, menu, worlds, settings, shop, game }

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

  /// Splash on launch (tests may skip straight to the menu).
  final bool showIntro;

  @override
  State<ThiefVaultApp> createState() => _ThiefVaultAppState();
}

class _ThiefVaultAppState extends State<ThiefVaultApp>
    with WidgetsBindingObserver {
  Progress? _progress;
  late _Screen _screen = widget.showIntro ? _Screen.splash : _Screen.menu;
  int _currentLevel = 1;
  int _currentWorldId = 1;
  int _lastCoinsAwarded = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _progress = widget.initialProgress;
    if (_progress == null) {
      widget.store.load().then((p) {
        if (!mounted) return;
        setState(() => _progress = p);
        widget.sound.muted = p.muted;
        widget.sound.musicMuted = p.musicMuted;
        widget.sound.startMusic();
      });
    } else {
      widget.sound.muted = _progress!.muted;
      widget.sound.musicMuted = _progress!.musicMuted;
      widget.sound.startMusic();
    }
  }

  @override
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        widget.sound.resumeFromBackground();
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        // Leaving the game (home, recents, another app, closing)
        // must silence music and effects immediately.
        widget.sound.pauseForBackground();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
    _save();
  }

  void _toggleMusic() {
    final p = _progress!;
    setState(() => p.musicMuted = !p.musicMuted);
    widget.sound.musicMuted = p.musicMuted;
    if (p.musicMuted) {
      widget.sound.stopMusic();
    } else {
      widget.sound.startMusic(_screen == _Screen.game
          ? MusicTrack.forLevel(_currentLevel)
          : MusicTrack.menu);
    }
    _save();
  }

  void _musicForScreen(_Screen screen) {
    if (screen == _Screen.game) {
      widget.sound.startMusic(MusicTrack.forLevel(_currentLevel));
    } else {
      widget.sound.startMusic(MusicTrack.menu);
    }
  }

  void _go(_Screen screen) {
    setState(() => _screen = screen);
    _musicForScreen(screen);
  }

  void _playLevel(int levelId) {
    setState(() {
      _currentLevel = levelId;
      _currentWorldId = worldForLevel(levelId).id;
      _screen = _Screen.game;
      _lastCoinsAwarded = 0;
    });
    widget.sound.startMusic(MusicTrack.forLevel(levelId));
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
      case _Screen.worlds:
      case _Screen.settings:
      case _Screen.shop:
        _go(_Screen.menu);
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
          child: CircularProgressIndicator(color: VaultColors.coral),
        ),
      );
    } else {
      home = switch (_screen) {
        _Screen.splash => SplashScreen(
            onDone: () => _go(_Screen.menu),
          ),
        _Screen.menu => MenuScreen(
            progress: progress,
            sound: widget.sound,
            onPlay: () =>
                _playLevel(progress.unlockedLevels.clamp(1, allLevels.length)),
            onLevels: () => _go(_Screen.worlds),
            onToggleMute: _toggleMute,
            onSettings: () => _go(_Screen.settings),
            onShop: () => _go(_Screen.shop),
          ),
        _Screen.worlds => WorldSelectScreen(
            progress: progress,
            sound: widget.sound,
            initialWorldId: _currentWorldId,
            onPickLevel: _playLevel,
            onBack: () => _go(_Screen.menu),
          ),
        _Screen.settings => SettingsScreen(
            progress: progress,
            sound: widget.sound,
            onToggleMute: _toggleMute,
            onToggleMusic: _toggleMusic,
            onBack: () => _go(_Screen.menu),
          ),
        _Screen.shop => ShopScreen(
            progress: progress,
            sound: widget.sound,
            onBuyUpgrade: (def) {
              final ok = progress.buyUpgrade(def);
              if (ok) {
                _save();
                setState(() {});
              }
              return ok;
            },
            onBack: () => _go(_Screen.menu),
          ),
        _Screen.game => GameScreen(
            // Fresh state per level entry / next-level jump.
            key: ValueKey('game-$_currentLevel'),
            level: allLevels[_currentLevel - 1],
            sound: widget.sound,
            hasNextLevel: _currentLevel < allLevels.length,
            upgrades: PlayerUpgrades.fromOwned(progress.upgrades),
            coinsAwarded: _lastCoinsAwarded,
            onComplete: (result) {
              _lastCoinsAwarded = progress.recordCompletion(
                  _currentLevel, result, allLevels.length);
              _save();
              setState(() {});
            },
            onExit: () => _go(_Screen.worlds),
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
        brightness: Brightness.light,
        scaffoldBackgroundColor: VaultColors.ivory,
        colorScheme: const ColorScheme.light(
          primary: VaultColors.coral,
          secondary: VaultColors.emerald,
          surface: VaultColors.paper,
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
