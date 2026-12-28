import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';

import '../constants/tile_data.dart';
import '../scoring/combo.dart';
import '../theme/tile_style.dart';
import 'crash_reporting_service.dart';

class AudioService with WidgetsBindingObserver {
  static final AudioContext _sfxAudioContext = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
    // `ambient` mixes with other apps on iOS. The audioplayers API asserts if
    // mixWithOthers is explicitly provided for ambient because it is implicit.
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );

  static final AudioContext _musicAudioContext = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.music,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );

  final List<AudioPlayer> _sfxPlayers;
  final AudioPlayer _musicPlayer;
  final Map<String, DateTime> _lastSfxPlayedAt = {};

  // A long cheer must survive a flurry of short tile taps.
  AudioPlayer? _voicePlayer;
  bool _voiceEnabled;
  bool _soundEnabled;
  bool _musicEnabled;
  double _musicVolume;
  bool _backgroundMusicRequested = false;
  bool _backgroundMusicPlaying = false;
  bool _musicLoaded = false;
  bool _inBackground = false;
  bool _disposed = false;
  Future<void> _musicChanges = Future.value();
  int _nextSfxPlayer = 0;
  TileStyle tileStyle;

  AudioService({
    this.tileStyle = TileStyle.wood,
    bool sound = true,
    bool voice = true,
    AudioPlayer? voicePlayer,
    bool music = true,
    double musicVolume = 0.7,
    @visibleForTesting AudioPlayer? musicPlayer,
    @visibleForTesting List<AudioPlayer>? sfxPlayers,
  }) : _voiceEnabled = voice,
       _voicePlayer = voicePlayer,
       _soundEnabled = sound,
       _musicEnabled = music,
       _musicVolume = musicVolume.clamp(0.0, 1.0),
       _musicPlayer = musicPlayer ?? AudioPlayer(),
       _sfxPlayers = sfxPlayers ?? List.generate(4, (_) => AudioPlayer()) {
    WidgetsBinding.instance.addObserver(this);
  }

  void setVoiceEnabled(bool value) {
    _voiceEnabled = value;
    if (!value) unawaited(_voicePlayer?.stop());
  }

  Future<void> playCheer(ComboCheer cheer) async {
    if (!_soundEnabled || !_voiceEnabled || _inBackground || _disposed) return;
    try {
      final player = _voicePlayer ??= AudioPlayer();
      await player.stop();
      if (!_soundEnabled || !_voiceEnabled || _inBackground || _disposed) {
        return;
      }
      await player.play(
        AssetSource('audio/${cheer.asset}'),
        volume: .66,
        ctx: _sfxAudioContext,
      );
    } catch (error, stack) {
      CrashReportingService.recordNonFatal(
        error,
        stack,
        reason: 'Combo voice playback failed',
      );
    }
  }

  void setSoundEnabled(bool val) {
    _soundEnabled = val;
    if (!val) unawaited(stopSfx());
  }

  void setMusicEnabled(bool val) {
    _musicEnabled = val;
    unawaited(_syncMusic());
  }

  void setMusicVolume(double val) {
    _musicVolume = val.clamp(0.0, 1.0);
    unawaited(_applyMusicVolume());
  }

  Future<void> _playSfx(
    String fileName, {
    Duration minInterval = const Duration(milliseconds: 45),
    double volume = 1.0,
  }) async {
    if (!_soundEnabled || _disposed || _inBackground) return;

    final now = DateTime.now();
    final lastPlayedAt = _lastSfxPlayedAt[fileName];
    if (lastPlayedAt != null && now.difference(lastPlayedAt) < minInterval) {
      return;
    }
    _lastSfxPlayedAt[fileName] = now;

    final player = _sfxPlayers[_nextSfxPlayer];
    _nextSfxPlayer = (_nextSfxPlayer + 1) % _sfxPlayers.length;

    try {
      await player.setPlayerMode(PlayerMode.lowLatency);
      if (!_soundEnabled || _disposed || _inBackground) return;
      await player.play(
        AssetSource('audio/$fileName'),
        volume: volume.clamp(0.0, 1.0),
        ctx: _sfxAudioContext,
      );
    } catch (error, stackTrace) {
      debugPrint('[AudioService] $fileName: $error');
      CrashReportingService.recordNonFatal(
        error,
        stackTrace,
        reason: 'Audio SFX playback failed: $fileName',
      );
    }
  }

  // The face ID is shared by both tiles in a pair, unlike the board UID.
  String _facePath(TileDefinition face) =>
      'faces/${tileStyle.name}_${face.id}.wav';

  Future<void> prepareBoard(Iterable<TileDefinition> faces) async {
    if (!_soundEnabled || _disposed) return;
    final paths = {
      'match_1.wav',
      'break_${tileStyle.name}.wav',
      'break_spark.wav',
      if (_voiceEnabled)
        for (final cheer in ComboCheer.values) cheer.asset,
      ...faces.map(_facePath),
      for (var i = 2; i <= 5; i++) 'match_$i.wav',
      'open.wav',
      'discover.wav',
    };
    try {
      // Warm only this board, leaving the rest of the collection on disk.
      for (final path in paths) {
        if (_disposed || !_soundEnabled) return;
        await AudioCache.instance.load('audio/$path');
      }
    } catch (error) {
      // An uncached effect can still be loaded on its first play.
      debugPrint('[AudioService] Preload: $error');
    }
  }

  Future<void> playTileTap(TileDefinition face) =>
      _playSfx(_facePath(face), volume: .86, minInterval: Duration.zero);
  Future<void> playMenuTap() => _playSfx('menu.wav', volume: .62);
  Future<void> playDeselect() => _playSfx('deselect.wav', volume: .72);
  Future<void> playBlocked() => _playSfx('blocked.wav', volume: .65);
  Future<void> playLockOpen() => _playSfx('open.wav', volume: .8);
  Future<void> playDiscovery() => _playSfx('discover.wav', volume: .76);
  Future<void> playStar(int index) =>
      _playSfx('star_${index.clamp(0, 2) + 1}.wav', volume: .5 + .035 * index);
  Future<void> playMatch(int streak) async {
    final materialGain = switch (tileStyle) {
      TileStyle.wood => .44,
      TileStyle.jade => .59,
      TileStyle.ivory => .63,
    };
    await Future.wait([
      _playSfx('match_${streak.clamp(1, 5)}.wav', volume: .74),
      _playSfx(
        'break_${tileStyle.name}.wav',
        volume: materialGain + .012 * streak.clamp(0, 20),
      ),
      if (streak >= 5 && streak % 5 == 0)
        _playSfx('break_spark.wav', volume: streak >= 15 ? .6 : .42),
    ]);
  }

  Future<void> playNoMatch() => _playSfx('miss.wav', volume: .6);
  Future<void> playWin() => _playSfx('win.wav', volume: .74);
  Future<void> playLose() => _playSfx('lose.wav', volume: .72);
  Future<void> playHint() => _playSfx(
    'hint.wav',
    minInterval: const Duration(milliseconds: 120),
    volume: .6,
  );
  Future<void> playShuffle() => _playSfx(
    'shuffle.wav',
    minInterval: const Duration(milliseconds: 160),
    volume: .74,
  );

  Future<void> startBackgroundMusic() {
    _backgroundMusicRequested = true;
    return _syncMusic();
  }

  Future<void> stopBackgroundMusic() {
    _backgroundMusicRequested = false;
    return _syncMusic();
  }

  // A level can end while the track is loading. Serialize player operations
  // and resume the same loop on the next board, even across short levels.
  Future<void> _syncMusic() {
    return _musicChanges = _musicChanges.then((_) async {
      final play = _backgroundMusicRequested && _musicEnabled && !_inBackground;
      if (_disposed || play == _backgroundMusicPlaying) return;
      try {
        if (!play) {
          await _musicPlayer.pause();
        } else if (_musicLoaded) {
          await _musicPlayer.resume();
        } else {
          await _musicPlayer.setReleaseMode(ReleaseMode.loop);
          if (_disposed ||
              !_musicEnabled ||
              !_backgroundMusicRequested ||
              _inBackground) {
            return;
          }
          await _musicPlayer.play(
            AssetSource('audio/background_music.mp3'),
            volume: _musicVolume,
            ctx: _musicAudioContext,
          );
          _musicLoaded = true;
        }
        _backgroundMusicPlaying = play;
      } catch (error, stackTrace) {
        _musicLoaded = false;
        _backgroundMusicPlaying = false;
        debugPrint('[AudioService] Music: $error');
        CrashReportingService.recordNonFatal(
          error,
          stackTrace,
          reason: 'Background music playback failed',
        );
      }
    });
  }

  Future<void> stopSfx() async {
    try {
      await Future.wait([
        for (final player in _sfxPlayers) player.stop(),
        if (_voicePlayer != null) _voicePlayer!.stop(),
      ]);
    } catch (error, stackTrace) {
      debugPrint('[AudioService] Stop SFX: $error');
      CrashReportingService.recordNonFatal(
        error,
        stackTrace,
        reason: 'Audio SFX stop failed',
      );
    }
  }

  Future<void> stopGameAudio() async {
    await Future.wait([stopBackgroundMusic(), stopSfx()]);
  }

  Future<void> _applyMusicVolume() async {
    try {
      await _musicPlayer.setVolume(_musicVolume);
    } catch (error, stackTrace) {
      debugPrint('[AudioService] Music volume: $error');
      CrashReportingService.recordNonFatal(
        error,
        stackTrace,
        reason: 'Background music volume update failed',
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.resumed) {
      _inBackground = state == AppLifecycleState.paused;
      if (_inBackground) unawaited(_voicePlayer?.stop());
      unawaited(_syncMusic());
    }
  }

  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    for (final player in [
      ..._sfxPlayers,
      if (_voicePlayer != null) _voicePlayer!,
    ]) {
      unawaited(
        player.dispose().catchError(
          (Object e) => debugPrint('[AudioService] Dispose SFX: $e'),
        ),
      );
    }
    unawaited(
      _musicPlayer.dispose().catchError(
        (Object e) => debugPrint('[AudioService] Dispose music: $e'),
      ),
    );
  }
}
