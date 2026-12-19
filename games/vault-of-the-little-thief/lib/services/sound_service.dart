/// Sound effects + music via audioplayers, playing the procedurally
/// generated WAV assets in assets/audio/ (see tool/generate_sounds.py).
///
/// Every call is fire-and-forget and fully guarded: if the platform
/// player is unavailable (tests, missing plugin, decode error) the game
/// simply stays silent instead of crashing.
library;

import 'package:audioplayers/audioplayers.dart';

enum Sfx {
  jump('jump.wav'),
  wallJump('wall_jump.wav'),
  land('land.wav'),
  gold('gold.wav'),
  treasure('treasure.wav'),
  checkpoint('checkpoint.wav'),
  death('death.wav'),
  trap('trap.wav'),
  door('door.wav'),
  complete('complete.wav'),
  click('click.wav'),
  locked('locked.wav');

  const Sfx(this.file);
  final String file;
}

/// Background music tracks, all procedurally generated originals:
/// a calm menu loop and one loop per vault with its own mood/tempo.
enum MusicTrack {
  menu('music.wav'),
  level1('music_level1.wav'),
  level2('music_level2.wav'),
  level3('music_level3.wav');

  const MusicTrack(this.file);
  final String file;

  /// One mood per world, cycling the three vault loops across worlds;
  /// the hand-built first three levels keep their own tracks.
  static MusicTrack forLevel(int levelId) {
    if (levelId == 2) return MusicTrack.level2;
    if (levelId == 3) return MusicTrack.level3;
    return switch (((levelId - 1) ~/ 20) % 3) {
      1 => MusicTrack.level2,
      2 => MusicTrack.level3,
      _ => MusicTrack.level1,
    };
  }
}

abstract class SoundService {
  bool get muted;
  set muted(bool value);
  bool get musicMuted;
  set musicMuted(bool value);
  MusicTrack? get currentTrack;
  void play(Sfx sfx);
  void startMusic([MusicTrack track = MusicTrack.menu]);
  void stopMusic();

  /// App moved to background: silence music and effects at once.
  void pauseForBackground();

  /// App returned to foreground: resume the current track unless muted.
  void resumeFromBackground();
  void dispose();
}

/// Silent implementation for tests.
class SilentSoundService implements SoundService {
  final List<Sfx> played = [];
  bool musicPlaying = false;
  bool backgroundPaused = false;

  @override
  bool muted = false;

  @override
  bool musicMuted = false;

  @override
  MusicTrack? currentTrack;

  @override
  void play(Sfx sfx) {
    if (!muted && !backgroundPaused) played.add(sfx);
  }

  @override
  void startMusic([MusicTrack track = MusicTrack.menu]) {
    currentTrack = track;
    musicPlaying = !musicMuted && !backgroundPaused;
  }

  @override
  void stopMusic() {
    musicPlaying = false;
    currentTrack = null;
  }

  @override
  void pauseForBackground() {
    backgroundPaused = true;
    musicPlaying = false;
  }

  @override
  void resumeFromBackground() {
    backgroundPaused = false;
    musicPlaying = currentTrack != null && !musicMuted;
  }

  @override
  void dispose() {}
}

class AudioPlayersSoundService implements SoundService {
  AudioPlayersSoundService() {
    _music.setReleaseMode(ReleaseMode.loop);
    _music.setVolume(0.42);
  }

  /// Small pool so rapid effects (gold) can overlap.
  final List<AudioPlayer> _pool = List.generate(4, (_) => AudioPlayer());
  final AudioPlayer _music = AudioPlayer();
  int _next = 0;
  bool _backgroundPaused = false;

  @override
  bool muted = false;

  @override
  bool musicMuted = false;

  @override
  MusicTrack? currentTrack;

  @override
  void play(Sfx sfx) {
    if (muted || _backgroundPaused) return;
    final player = _pool[_next++ % _pool.length];
    // ignore: discarded_futures
    player
        .play(AssetSource('audio/${sfx.file}'), volume: 0.85)
        .catchError((Object _) {});
  }

  @override
  void startMusic([MusicTrack track = MusicTrack.menu]) {
    if (currentTrack == track && !musicMuted && !_backgroundPaused) return;
    currentTrack = track;
    if (musicMuted || _backgroundPaused) return;
    // ignore: discarded_futures
    _music.play(AssetSource('audio/${track.file}')).catchError((Object _) {});
  }

  @override
  void stopMusic() {
    currentTrack = null;
    // ignore: discarded_futures
    _music.stop().catchError((Object _) {});
  }

  @override
  void pauseForBackground() {
    _backgroundPaused = true;
    // ignore: discarded_futures
    _music.pause().catchError((Object _) {});
    for (final p in _pool) {
      // ignore: discarded_futures
      p.pause().catchError((Object _) {});
    }
  }

  @override
  void resumeFromBackground() {
    _backgroundPaused = false;
    final track = currentTrack;
    if (track == null || musicMuted) return;
    // Resume the paused loop; if the platform dropped it, restart it.
    // ignore: discarded_futures
    _music.resume().catchError((Object _) {
      // ignore: discarded_futures
      _music.play(AssetSource('audio/${track.file}')).catchError((Object _) {});
    });
  }

  @override
  void dispose() {
    for (final p in _pool) {
      // ignore: discarded_futures
      p.dispose().catchError((Object _) {});
    }
    // ignore: discarded_futures
    _music.dispose().catchError((Object _) {});
  }
}
