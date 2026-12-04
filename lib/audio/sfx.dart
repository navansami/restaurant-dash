import 'package:flame_audio/flame_audio.dart';

import '../state/profile.dart';

/// Thin wrapper over flame_audio that respects the player's sound settings.
class Sfx {
  final Profile profile;
  bool _loaded = false;
  bool _musicPlaying = false;

  Sfx(this.profile);

  static const _files = [
    'coin.wav', 'pop.wav', 'sizzle.wav', 'pour.wav', 'angry.wav', 'ding.wav',
    'upgrade.wav', 'burn.wav', 'fanfare.wav', 'nope.wav',
  ];

  Future<void> preload() async {
    if (_loaded) return;
    try {
      await FlameAudio.audioCache.loadAll([..._files, 'music_loop.wav']);
      _loaded = true;
    } catch (_) {
      // Audio is optional; the game still runs without it.
    }
  }

  void play(String name, {double volume = 0.6}) {
    if (!profile.sfxOn) return;
    FlameAudio.play('$name.wav', volume: volume).ignore();
  }

  Future<void> startMusic() async {
    if (!profile.musicOn || _musicPlaying) return;
    try {
      await FlameAudio.bgm.play('music_loop.wav', volume: 0.3);
      _musicPlaying = true;
    } catch (_) {}
  }

  Future<void> stopMusic() async {
    _musicPlaying = false;
    try {
      await FlameAudio.bgm.stop();
    } catch (_) {}
  }

  Future<void> setMusic(bool on) async {
    profile.musicOn = on;
    on ? await startMusic() : await stopMusic();
  }
}
