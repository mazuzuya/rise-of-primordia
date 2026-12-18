import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';

// Sound hooks. Sound effects live in assets/audio/sfx/<name>.mp3 and the
// gameplay music in assets/audio/bgm/bgm_1..5.mp3. Every call to setMusic picks
// one of the five tracks at random (never the same one twice in a row).
class GameAudio {
  static const int _sfxPoolSize = 6;
  static const int _bgmCount = 5;

  /// Set to false in tests (no audio plugin there) to keep audio fully off.
  static bool enabled = true;

  bool muted = false;
  String? music;

  final math.Random _rng = math.Random();

  // Players are created on first use, so building a GameAudio (e.g. in tests
  // without the audio plugin) never touches the platform channel.
  final List<AudioPlayer?> _sfxPool = List.filled(_sfxPoolSize, null);
  int _nextSfx = 0;

  AudioPlayer? _bgmPlayer;
  int _bgmIndex = -1;
  bool _bgmReady = false;
  bool _bgmStarting = false;
  Future<void> _musicQueue = Future.value();

  AudioContext _mixingContext() => AudioContext(
    android: AudioContextAndroid(
      isSpeakerphoneOn: false,
      stayAwake: false,
      contentType: AndroidContentType.music,
      usageType: AndroidUsageType.media,
      audioFocus: AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(
      category: AVAudioSessionCategory.playback,
      options: const {AVAudioSessionOptions.mixWithOthers},
    ),
  );

  AudioPlayer get _bgm => _bgmPlayer ??= AudioPlayer();

  /// One-shot sound: tap, blocked, pickup, evolve, hit, eat, bite, hurt, lose,
  /// skill, ult, dash, jump, gate, roar, telegraph, win, dna.
  void play(String name, [double volume = 1]) {
    if (muted || !enabled) return;
    unawaited(_playSfx(name, volume));
  }

  Future<void> _playSfx(String name, double volume) async {
    try {
      final i = _nextSfx;
      _nextSfx = (_nextSfx + 1) % _sfxPoolSize;
      final player = _sfxPool[i] ??= AudioPlayer();
      await player.setAudioContext(_mixingContext());
      if (muted || !enabled) return;
      await player.play(AssetSource('audio/sfx/$name.mp3'), volume: volume);
    } catch (_) {
      // Audio is optional; a backend failure must not interrupt gameplay.
    }
  }

  /// Background loop: sea, land, boss. All of them map to the random pool.
  void setMusic(String name) {
    music = name;
    if (!enabled) return;

    int next;
    if (_bgmCount == 1) {
      next = 0;
    } else {
      do {
        next = _rng.nextInt(_bgmCount);
      } while (next == _bgmIndex);
    }
    _bgmIndex = next;
    _bgmStarting = true;

    _musicQueue = _musicQueue.then((_) async {
      try {
        final player = _bgm;
        await player.setAudioContext(_mixingContext());
        await player.setReleaseMode(ReleaseMode.loop);
        await player.setVolume(0.6);
        if (!enabled) return;
        await player.play(AssetSource('audio/bgm/bgm_${next + 1}.mp3'));
        _bgmReady = true;
        if (muted) await player.pause();
      } catch (_) {
        // Audio is optional; a backend failure must not interrupt gameplay.
      } finally {
        _bgmStarting = false;
      }
    });
  }

  void setMuted(bool value) {
    muted = value;
    if (value) {
      _bgmPlayer?.pause().catchError((Object _) {});
    } else {
      unlock();
    }
  }

  /// First user input (browsers need a gesture before audio can start).
  void unlock() {
    if (muted || !enabled) return;
    if (_bgmReady) {
      _bgm.resume().catchError((Object _) {});
    } else if (!_bgmStarting && music != null) {
      setMusic(music!);
    }
  }

  Future<void> dispose() async {
    await _musicQueue;
    await _bgmPlayer?.dispose();
    for (final player in _sfxPool) {
      await player?.dispose();
    }
  }
}
