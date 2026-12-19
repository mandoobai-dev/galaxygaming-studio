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

abstract class SoundService {
  bool get muted;
  set muted(bool value);
  void play(Sfx sfx);
  void startMusic();
  void stopMusic();
  void dispose();
}

/// Silent implementation for tests.
class SilentSoundService implements SoundService {
  final List<Sfx> played = [];
  bool musicPlaying = false;

  @override
  bool muted = false;

  @override
  void play(Sfx sfx) {
    if (!muted) played.add(sfx);
  }

  @override
  void startMusic() => musicPlaying = true;

  @override
  void stopMusic() => musicPlaying = false;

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
  bool _musicStarted = false;

  @override
  bool muted = false;

  @override
  void play(Sfx sfx) {
    if (muted) return;
    final player = _pool[_next++ % _pool.length];
    // ignore: discarded_futures
    player
        .play(AssetSource('audio/${sfx.file}'), volume: 0.85)
        .catchError((Object _) {});
  }

  @override
  void startMusic() {
    if (_musicStarted) return;
    _musicStarted = true;
    if (muted) return;
    // ignore: discarded_futures
    _music.play(AssetSource('audio/music.wav')).catchError((Object _) {});
  }

  @override
  void stopMusic() {
    _musicStarted = false;
    // ignore: discarded_futures
    _music.stop().catchError((Object _) {});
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
