import '../core/constants/tile_data.dart';
import 'game_state.dart';
import 'tile_model.dart';

class SavedGameSummary {
  const SavedGameSummary({required this.levelId, required this.remainingTiles});

  final int levelId;
  final int remainingTiles;
}

class SavedGameSnapshot {
  const SavedGameSnapshot({
    required this.levelId,
    this.attemptId,
    this.recordedFirstMatch = false,
    this.automaticRefreshes = 0,
    required this.difficulty,
    required this.score,
    required this.moves,
    required this.hintsUsed,
    required this.secondsElapsed,
    required this.currentStreak,
    required this.bestStreak,
    required this.shufflesUsed,
    this.extraUndosUsed = 0,
    required this.freeUndosRemaining,
    required this.tiles,
    this.trayMode,
    this.tray = const [],
  });

  final int levelId;
  final String? attemptId;
  final bool recordedFirstMatch;
  final int automaticRefreshes;
  final DifficultyMode difficulty;
  final int score;
  final int moves;
  final int hintsUsed;
  final int secondsElapsed;
  final int currentStreak;
  final int bestStreak;
  final int shufflesUsed;
  final int extraUndosUsed;
  final int freeUndosRemaining;
  final List<TileModel> tiles;
  final bool? trayMode;
  final List<TileModel> tray;

  factory SavedGameSnapshot.fromState(GameState state) {
    return SavedGameSnapshot(
      levelId: state.levelId,
      attemptId: state.attemptId,
      recordedFirstMatch: state.recordedFirstMatch,
      automaticRefreshes: state.automaticRefreshes,
      difficulty: state.difficulty,
      score: state.score,
      moves: state.moves,
      hintsUsed: state.hintsUsed,
      secondsElapsed: state.secondsElapsed,
      currentStreak: state.currentStreak,
      bestStreak: state.bestStreak,
      shufflesUsed: state.shufflesUsed,
      extraUndosUsed: state.extraUndosUsed,
      freeUndosRemaining: state.freeUndosRemaining,
      tiles: state.tiles,
      trayMode: state.trayMode,
      tray: state.tray,
    );
  }

  GameState toGameState() {
    return GameState(
      // Older boards with covered tiles still need the original peek controls.
      trayMode:
          trayMode ?? tiles.every((tile) => tile.isMatched || tile.isRevealed),
      tray: tray,
      tiles: tiles,
      status: GameStatus.playing,
      difficulty: difficulty,
      score: score,
      moves: moves,
      hintsUsed: hintsUsed,
      secondsElapsed: secondsElapsed,
      levelId: levelId,
      attemptId: attemptId,
      recordedFirstMatch: recordedFirstMatch,
      automaticRefreshes: automaticRefreshes,
      currentStreak: currentStreak,
      bestStreak: bestStreak,
      shufflesUsed: shufflesUsed,
      extraUndosUsed: extraUndosUsed,
      freeUndosRemaining: freeUndosRemaining,
    );
  }

  Map<String, Object?> toJson() => {
    'version': 1,
    'attemptId': attemptId,
    'recordedFirstMatch': recordedFirstMatch,
    'automaticRefreshes': automaticRefreshes,
    'trayMode': trayMode,
    'trayUids': [for (final tile in tray) tile.uid],
    'levelId': levelId,
    'difficulty': difficulty.name,
    'score': score,
    'moves': moves,
    'hintsUsed': hintsUsed,
    'secondsElapsed': secondsElapsed,
    'currentStreak': currentStreak,
    'bestStreak': bestStreak,
    'shufflesUsed': shufflesUsed,
    'extraUndosUsed': extraUndosUsed,
    'freeUndosRemaining': freeUndosRemaining,
    'tiles': [
      for (final tile in tiles)
        {
          'uid': tile.uid,
          'definitionId': tile.def.id,
          'row': tile.row,
          'col': tile.col,
          'layer': tile.layer,
          'isMatched': tile.isMatched,
          'visibility': tile.isPeeked
              ? TileVisibility.covered.name
              : tile.visibility.name,
        },
    ],
  };

  static SavedGameSnapshot? fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1 || json['tiles'] is! List) return null;
    final definitions = {for (final tile in kAllTiles) tile.id: tile};
    final tiles = <TileModel>[];

    for (final rawTile in json['tiles'] as List) {
      if (rawTile is! Map) return null;
      final data = Map<String, dynamic>.from(rawTile);
      final definition = definitions[data['definitionId']];
      if (definition == null) return null;
      tiles.add(
        TileModel(
          uid: data['uid'] as String?,
          def: definition,
          row: data['row'] as int,
          col: data['col'] as int,
          layer: data['layer'] as int? ?? 0,
          isMatched: data['isMatched'] as bool? ?? false,
          visibility: TileVisibility.values.firstWhere(
            (value) => value.name == data['visibility'],
            orElse: () => TileVisibility.revealed,
          ),
        ),
      );
    }

    final trayUids = json['trayUids'] ?? const [];
    if (trayUids is! List || trayUids.length >= GameState.trayCapacity) {
      return null;
    }
    final removed = {
      for (final tile in tiles)
        if (tile.isMatched) tile.uid: tile,
    };
    final tray = <TileModel>[];
    for (final uid in trayUids) {
      final tile = removed.remove(uid);
      if (tile == null) return null;
      tray.add(tile.copyWith(isMatched: false));
    }

    final difficultyName = json['difficulty'] as String?;
    return SavedGameSnapshot(
      levelId: json['levelId'] as int,
      trayMode: json['trayMode'] as bool?,
      attemptId: json['attemptId'] as String?,
      recordedFirstMatch:
          json['recordedFirstMatch'] as bool? ??
          tiles.where((tile) => tile.isMatched).length > tray.length,
      automaticRefreshes: json['automaticRefreshes'] as int? ?? 0,
      difficulty: DifficultyMode.values.firstWhere(
        (value) => value.name == difficultyName,
        orElse: () => DifficultyMode.normal,
      ),
      score: json['score'] as int? ?? 0,
      moves: json['moves'] as int? ?? 0,
      hintsUsed: json['hintsUsed'] as int? ?? 0,
      secondsElapsed: json['secondsElapsed'] as int? ?? 0,
      currentStreak: json['currentStreak'] as int? ?? 0,
      bestStreak: json['bestStreak'] as int? ?? 0,
      shufflesUsed: json['shufflesUsed'] as int? ?? 0,
      extraUndosUsed: json['extraUndosUsed'] as int? ?? 0,
      freeUndosRemaining: json['freeUndosRemaining'] as int? ?? 0,
      tiles: tiles,
      tray: tray,
    );
  }
}
