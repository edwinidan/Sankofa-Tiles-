import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sankofa_tiles/core/constants/tile_data.dart';
import 'package:sankofa_tiles/core/theme/tile_style.dart';
import 'package:sankofa_tiles/core/utils/audio_service.dart';
import 'package:sankofa_tiles/core/scoring/combo.dart';

class FakeAudioPlayer extends AudioPlayer {
  final List<String> calls = [];
  final List<String> assets = [];

  @override
  Future<void> setPlayerMode(PlayerMode mode) async {}

  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async {
    calls.add('play');
    assets.add((source as AssetSource).path);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
  }

  @override
  Future<void> resume() async {
    calls.add('resume');
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
  }

  @override
  Future<void> setReleaseMode(ReleaseMode releaseMode) async {
    calls.add('setReleaseMode');
  }

  @override
  Future<void> setVolume(double volume) async {
    calls.add('setVolume');
  }

  @override
  Future<void> setAudioContext(AudioContext context) async {
    calls.add('setAudioContext');
  }

  @override
  Future<void> dispose() async {
    calls.add('dispose');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const audioGlobalChannel = MethodChannel('xyz.luan/audioplayers.global');
  const audioPlayerChannel = MethodChannel('xyz.luan/audioplayers');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioGlobalChannel, (_) async => null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioPlayerChannel, (_) async => null);
  });

  test('every face has a stable bundled tap in each material', () async {
    final effects = FakeAudioPlayer();
    final service = AudioService(
      musicPlayer: FakeAudioPlayer(),
      sfxPlayers: [effects],
    );
    addTearDown(service.dispose);
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final bundled = manifest.listAssets().toSet();
    for (final style in TileStyle.values) {
      service.tileStyle = style;
      for (final tile in kAllTiles) {
        await service.playTileTap(tile);
        await service.playTileTap(tile);
        final expected = 'audio/faces/${style.name}_${tile.id}.wav';
        expect(effects.assets.sublist(effects.assets.length - 2), [
          expected,
          expected,
        ]);
        expect(bundled, contains('assets/$expected'));
      }
    }
    expect(
      effects.assets.toSet(),
      hasLength(kAllTiles.length * TileStyle.values.length),
    );
  });

  test(
    'every voice is bundled, separately mutable and survives rapid taps',
    () async {
      final effects = FakeAudioPlayer();
      final voice = FakeAudioPlayer();
      final service = AudioService(
        musicPlayer: FakeAudioPlayer(),
        sfxPlayers: [effects],
        voicePlayer: voice,
      );
      addTearDown(service.dispose);
      final assets = (await AssetManifest.loadFromAssetBundle(
        rootBundle,
      )).listAssets();
      for (final cheer in ComboCheer.values) {
        expect(assets, contains('assets/audio/${cheer.asset}'));
      }
      expect(ComboCheer.forRun(3), isNull);
      expect(ComboCheer.forRun(5), ComboCheer.great);
      expect(ComboCheer.forRun(35), ComboCheer.legendary);
      expect(ComboCheer.forRun(7, finalPair: true), ComboCheer.wellPlayed);
      await service.playCheer(ComboCheer.great);
      for (var i = 0; i < 8; i++) {
        await service.playTileTap(kAllTiles.first);
      }
      expect(voice.calls, ['stop', 'play']);
      service.setVoiceEnabled(false);
      await service.playCheer(ComboCheer.excellent);
      await service.playMatch(2);
      expect(effects.assets, contains('audio/match_2.wav'));
      expect(effects.assets.last, 'audio/break_wood.wav');
      service.setSoundEnabled(false);
      service.setVoiceEnabled(true);
      await service.playCheer(ComboCheer.brilliant);
      expect(voice.assets, ['audio/cheer_great.wav']);
    },
  );

  test('streak cues rise to five and mute covers the whole reveal', () async {
    final effects = FakeAudioPlayer();
    final service = AudioService(
      musicPlayer: FakeAudioPlayer(),
      sfxPlayers: [effects],
    );
    addTearDown(service.dispose);
    for (final streak in [1, 2, 3, 4, 20]) {
      await service.playMatch(streak);
    }
    expect(effects.assets.where((a) => a.contains('match_')), [
      for (var i = 1; i <= 5; i++) 'audio/match_$i.wav',
    ]);
    expect(effects.assets, contains('audio/break_spark.wav'));
    final bundled = (await AssetManifest.loadFromAssetBundle(
      rootBundle,
    )).listAssets();
    for (final material in [...TileStyle.values.map((s) => s.name), 'spark']) {
      expect(bundled, contains('assets/audio/break_$material.wav'));
    }
    final beforeMute = effects.assets.length;
    service.setSoundEnabled(false);
    await service.playMatch(25);
    await service.playTileTap(kAllTiles.first);
    await service.playMenuTap();
    await service.playLockOpen();
    await service.playDiscovery();
    expect(effects.assets, hasLength(beforeMute));
    service.setSoundEnabled(true);
    await service.playLockOpen();
    await service.playDiscovery();
    expect(effects.assets.skip(beforeMute), [
      'audio/open.wav',
      'audio/discover.wav',
    ]);
  });

  test(
    'boards resume the loop and respect music settings independently',
    () async {
      final music = FakeAudioPlayer();
      final service = AudioService(
        musicPlayer: music,
        sound: false,
        sfxPlayers: [FakeAudioPlayer()],
      );
      addTearDown(service.dispose);
      await service.startBackgroundMusic();
      await service.stopBackgroundMusic();
      service.setMusicEnabled(false);
      await service.startBackgroundMusic();
      expect(music.calls, ['setReleaseMode', 'play', 'pause']);
      service.setMusicEnabled(true);
      await service.startBackgroundMusic();
      expect(music.calls.last, 'resume');
      expect(music.assets, ['audio/background_music.mp3']);
    },
  );

  test(
    'AudioService pauses on app background and resumes on foreground',
    () async {
      final fakeMusicPlayer = FakeAudioPlayer();
      final service = AudioService(
        sound: true,
        music: true,
        musicPlayer: fakeMusicPlayer,
        sfxPlayers: List.generate(4, (_) => FakeAudioPlayer()),
      );
      addTearDown(service.dispose);

      // Request start background music
      await service.startBackgroundMusic();
      expect(fakeMusicPlayer.calls.contains('play'), isTrue);
      fakeMusicPlayer.calls.clear();

      // Simulate putting app in background (paused)
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.paused,
      );
      await Future.delayed(Duration.zero);

      // Verify it called pause
      expect(fakeMusicPlayer.calls.contains('pause'), isTrue);
      fakeMusicPlayer.calls.clear();

      // Simulate resuming app (resumed)
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await Future.delayed(Duration.zero);

      // Verify it called resume
      expect(fakeMusicPlayer.calls.contains('resume'), isTrue);
    },
  );
}
