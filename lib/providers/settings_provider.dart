import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/game_skin.dart';
import '../core/theme/tile_style.dart';
import '../core/utils/storage_service.dart';
import '../core/utils/haptic_service.dart';

final storageServiceProvider = Provider<StorageService>((ref) {
  throw UnimplementedError(
      'StorageService must be overridden in ProviderScope');
});

final playerNameProvider = Provider<String>(
    (ref) => ref.watch(storageServiceProvider).getPlayerName());

class SettingsState {
  final GameSkin skin;
  final TileStyle tileStyle;
  final bool comboVoiceEnabled;
  final bool soundEnabled;
  final bool musicEnabled;
  final double musicVolume;
  final bool showTileNames;
  final HapticIntensity hapticIntensity;
  final bool animatedOpeningEnabled;

  const SettingsState({
    this.skin = GameSkin.green,
    this.tileStyle = TileStyle.wood,
    this.comboVoiceEnabled = true,
    required this.soundEnabled,
    required this.musicEnabled,
    required this.musicVolume,
    required this.showTileNames,
    required this.hapticIntensity,
    required this.animatedOpeningEnabled,
  });

  SettingsState copyWith({
    GameSkin? skin,
    TileStyle? tileStyle,
    bool? comboVoiceEnabled,
    bool? soundEnabled,
    bool? musicEnabled,
    double? musicVolume,
    bool? showTileNames,
    HapticIntensity? hapticIntensity,
    bool? animatedOpeningEnabled,
  }) =>
      SettingsState(
        skin: skin ?? this.skin,
        tileStyle: tileStyle ?? this.tileStyle,
        comboVoiceEnabled: comboVoiceEnabled ?? this.comboVoiceEnabled,
        soundEnabled: soundEnabled ?? this.soundEnabled,
        musicEnabled: musicEnabled ?? this.musicEnabled,
        musicVolume: musicVolume ?? this.musicVolume,
        showTileNames: showTileNames ?? this.showTileNames,
        hapticIntensity: hapticIntensity ?? this.hapticIntensity,
        animatedOpeningEnabled:
            animatedOpeningEnabled ?? this.animatedOpeningEnabled,
      );
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  final StorageService _storage;

  SettingsNotifier(this._storage)
      : super(SettingsState(
          tileStyle: TileStyle.values.asNameMap()[_storage.getTileStyle()] ?? TileStyle.wood,
          skin: GameSkin.fromName(_storage.getGameSkin()),
          comboVoiceEnabled: _storage.comboVoiceEnabled,
          soundEnabled: _storage.isSoundEnabled(),
          musicEnabled: _storage.isMusicEnabled(),
          musicVolume: _storage.getMusicVolume(),
          showTileNames: _storage.isShowTileNames(),
          hapticIntensity: _storage.getHapticIntensity(),
          animatedOpeningEnabled: _storage.isAnimatedOpeningEnabled(),
        ));

  Future<void> setTileStyle(TileStyle style) async {
    if (style == state.tileStyle) return;
    state = state.copyWith(tileStyle: style);
    await _storage.setTileStyle(style.name);
  }

  Future<void> setSkin(GameSkin skin) async {
    if (skin == state.skin) return;
    state = state.copyWith(skin: skin);
    await _storage.setGameSkin(skin.name);
  }

  Future<void> setComboVoiceEnabled(bool value) async {
    state = state.copyWith(comboVoiceEnabled: value);
    await _storage.setComboVoiceEnabled(value);
  }

  Future<void> setSoundEnabled(bool val) async {
    await _storage.setSoundEnabled(val);
    state = state.copyWith(soundEnabled: val);
  }

  Future<void> setMusicEnabled(bool val) async {
    await _storage.setMusicEnabled(val);
    state = state.copyWith(musicEnabled: val);
  }

  Future<void> setMusicVolume(double val) async {
    final volume = val.clamp(0.0, 1.0);
    await _storage.setMusicVolume(volume);
    state = state.copyWith(musicVolume: volume);
  }

  Future<void> setShowTileNames(bool val) async {
    await _storage.setShowTileNames(val);
    state = state.copyWith(showTileNames: val);
  }

  Future<void> setHapticIntensity(HapticIntensity intensity) async {
    HapticService.cancel();
    await _storage.setHapticIntensity(intensity);
    state = state.copyWith(hapticIntensity: intensity);
  }

  Future<void> setAnimatedOpeningEnabled(bool value) async {
    await _storage.setAnimatedOpeningEnabled(value);
    state = state.copyWith(animatedOpeningEnabled: value);
  }

  Future<void> resetProgress() async {
    await _storage.resetAllProgress();
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, SettingsState>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return SettingsNotifier(storage);
});
