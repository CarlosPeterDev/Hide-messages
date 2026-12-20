import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Tiny synth-style sound effects (the same three sounds the web app
/// generated with WebAudio). Everything is best-effort: if audio is not
/// available the app simply stays silent.
class Sfx {
  Sfx._();

  static final Sfx instance = Sfx._();

  bool enabled = true;

  final _rnd = Random();
  final List<AudioPlayer> _tickPool = [];
  int _tickIndex = 0;
  int _lastTickMs = 0;
  AudioPlayer? _encodePlayer;
  AudioPlayer? _successPlayer;
  bool _ready = false;

  static const _ticks = ['sounds/tick1.wav', 'sounds/tick2.wav', 'sounds/tick3.wav'];

  Future<void> init() async {
    if (_ready) return;
    try {
      // Do not steal audio focus: the user's music should keep playing.
      await AudioPlayer.global.setAudioContext(
        AudioContext(android: AudioContextAndroid(audioFocus: AndroidAudioFocus.none)),
      );
      for (var i = 0; i < 3; i++) {
        final p = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
        await p.setPlayerMode(PlayerMode.lowLatency);
        _tickPool.add(p);
      }
      _encodePlayer = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      _successPlayer = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      _ready = true;
    } catch (e) {
      debugPrint('Sfx init failed: $e');
    }
  }

  Future<void> _play(AudioPlayer? player, String asset, double volume) async {
    if (!enabled || !_ready || player == null) return;
    try {
      await player.stop();
      await player.setVolume(volume);
      await player.play(AssetSource(asset));
    } catch (e) {
      debugPrint('Sfx play failed: $e');
    }
  }

  /// Typing tick, throttled to one every 70 ms.
  void tick() {
    if (!enabled || !_ready || _tickPool.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastTickMs < 70) return;
    _lastTickMs = now;
    _tickIndex = (_tickIndex + 1) % _tickPool.length;
    _play(_tickPool[_tickIndex], _ticks[_rnd.nextInt(_ticks.length)], 0.5);
  }

  void encode() => _play(_encodePlayer, 'sounds/encode.wav', 0.8);

  void decodeSuccess() => _play(_successPlayer, 'sounds/success.wav', 0.8);

  void dispose() {
    for (final p in _tickPool) {
      p.dispose();
    }
    _encodePlayer?.dispose();
    _successPlayer?.dispose();
  }
}
