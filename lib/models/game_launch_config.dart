import 'game_state.dart';

enum GameLaunchMode {
  normalProgression,
  developerTest,
}

class GameLaunchConfig {
  const GameLaunchConfig({
    required this.levelId,
    required this.launchMode,
    this.resumeSavedGame = false,
    this.entryPath = 'new',
    this.difficulty = DifficultyMode.relaxed,
  });

  final int levelId;
  final GameLaunchMode launchMode;
  final bool resumeSavedGame;
  final String entryPath;
  final DifficultyMode difficulty;

  bool get isDeveloperTest => launchMode == GameLaunchMode.developerTest;
}

class GameResultConfig {
  const GameResultConfig({
    required this.gameState,
    required this.launchConfig,
  });

  final GameState gameState;
  final GameLaunchConfig launchConfig;
}
