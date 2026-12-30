import '../core/utils/board_solver.dart';
import 'tile_model.dart';

enum GameStatus { idle, playing, paused, won, lost, loadFailed }

enum DifficultyMode { easy, normal, relaxed }

enum MatchAnimationStyle { directCollision, secondHitsFirst }

class PendingMatchAnimation {
  static const impact = Duration(milliseconds: 285);
  static const lifetime = Duration(milliseconds: 900);

  final int id;
  final int points;
  final String firstTileUid;
  final String secondTileUid;
  final MatchAnimationStyle style;

  const PendingMatchAnimation({
    required this.id,
    this.points = 100,
    required this.firstTileUid,
    required this.secondTileUid,
    required this.style,
  });

  bool containsTile(String uid) => uid == firstTileUid || uid == secondTileUid;
}

class GameState {
  static const trayCapacity = 4;
  final bool trayMode;
  // Held tiles are marked off the board for geometry, but still need partners.
  final List<TileModel> tray;
  bool get trayFull => tray.length == trayCapacity;

  final List<TileModel> tiles;
  final GameStatus status;
  final DifficultyMode difficulty;
  final int score;
  final int moves;
  final int hintsUsed;
  final int secondsElapsed;
  final String? selectedTileUid;
  final String? loadError;
  final int levelId;

  final List<({int row, int col, int layer})> pendingScorePops;
  final List<PendingMatchAnimation> pendingMatchAnimations;
  final int currentStreak;
  final int bestStreak;
  final int shufflesUsed;
  // Presentation signal only; not persisted or counted as a manual shuffle.
  final String? attemptId;
  final bool recordedFirstMatch;
  final int automaticRefreshes;
  final bool recoveryNeeded;
  final bool canUndo;
  final int extraUndosUsed;
  final int freeUndosRemaining;
  final String? blockedTileUid;
  final Set<String> blockingTileUids;

  const GameState({
    this.trayMode = false,
    this.tray = const [],
    required this.tiles,
    required this.status,
    required this.difficulty,
    required this.score,
    required this.moves,
    required this.hintsUsed,
    required this.secondsElapsed,
    required this.levelId,
    this.selectedTileUid,
    this.loadError,
    this.pendingScorePops = const [],
    this.pendingMatchAnimations = const [],
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.shufflesUsed = 0,
    this.attemptId,
    this.recordedFirstMatch = false,
    this.automaticRefreshes = 0,
    this.recoveryNeeded = false,
    this.canUndo = false,
    this.extraUndosUsed = 0,
    this.freeUndosRemaining = 1,
    this.blockedTileUid,
    this.blockingTileUids = const {},
  });

  int get remainingPairs =>
      (tiles.where((t) => !t.isMatched).length + tray.length) ~/ 2;

  bool get hasWon =>
      tray.isEmpty && tiles.isNotEmpty && tiles.every((t) => t.isMatched);

  Set<String> get animatingMatchedTileIds => {
    for (final animation in pendingMatchAnimations) ...[
      animation.firstTileUid,
      animation.secondTileUid,
    ],
  };

  Set<String> get availableTileUids {
    return BoardSolver.getFreeTiles(tiles)
        .where((tile) => tile.isRevealed || (trayMode && tile.isCovered))
        .map((tile) => tile.uid)
        .toSet();
  }

  Set<String> get trayHintUids {
    for (final tile in BoardSolver.getFreeTiles(tiles)) {
      if (tray.any((held) => held.def.id == tile.def.id)) return {tile.uid};
    }
    if (tray.length >= trayCapacity - 1) return const {};
    final pair = BoardSolver.findAvailableMatchingPairs(tiles).firstOrNull;
    return pair == null ? const {} : {pair.first.uid, pair.second.uid};
  }

  Set<String> get freeTileUids {
    return BoardSolver.getFreeTiles(tiles).map((tile) => tile.uid).toSet();
  }

  Set<String> get peekableTileUids {
    return BoardSolver.getFreeTiles(
      tiles,
    ).where((tile) => tile.isCovered).map((tile) => tile.uid).toSet();
  }

  bool get isStuck {
    if (trayMode) {
      if (trayFull) return true;
      // With one slot left, only a match can prevent a loss.
      if (tray.length == trayCapacity - 1) return trayHintUids.isEmpty;
      return !hasWon && freeTileUids.isEmpty;
    }
    final remaining = tiles.where((t) => !t.isMatched).length;
    if (peekableTileUids.isNotEmpty) return false;
    final hasRevealedMove = BoardSolver.findAvailableMatchingPairs(
      tiles,
    ).any((pair) => pair.first.isRevealed && pair.second.isRevealed);
    return remaining > 0 && !hasRevealedMove;
  }

  GameState copyWith({
    List<TileModel>? tray,
    List<TileModel>? tiles,
    GameStatus? status,
    DifficultyMode? difficulty,
    int? score,
    int? moves,
    int? hintsUsed,
    int? secondsElapsed,
    String? selectedTileUid,
    bool clearSelectedTile = false,
    String? loadError,
    bool clearLoadError = false,
    int? levelId,
    List<({int row, int col, int layer})>? pendingScorePops,
    List<PendingMatchAnimation>? pendingMatchAnimations,
    int? currentStreak,
    int? bestStreak,
    int? shufflesUsed,
    String? attemptId,
    bool? recordedFirstMatch,
    int? automaticRefreshes,
    bool? recoveryNeeded,
    bool? canUndo,
    int? extraUndosUsed,
    int? freeUndosRemaining,
    String? blockedTileUid,
    bool clearBlockedTile = false,
    Set<String>? blockingTileUids,
  }) => GameState(
    trayMode: trayMode,
    tray: tray ?? this.tray,
    tiles: tiles ?? this.tiles,
    status: status ?? this.status,
    difficulty: difficulty ?? this.difficulty,
    score: score ?? this.score,
    moves: moves ?? this.moves,
    hintsUsed: hintsUsed ?? this.hintsUsed,
    secondsElapsed: secondsElapsed ?? this.secondsElapsed,
    selectedTileUid: clearSelectedTile
        ? null
        : (selectedTileUid ?? this.selectedTileUid),
    loadError: clearLoadError ? null : (loadError ?? this.loadError),
    levelId: levelId ?? this.levelId,
    pendingScorePops: pendingScorePops ?? this.pendingScorePops,
    pendingMatchAnimations:
        pendingMatchAnimations ?? this.pendingMatchAnimations,
    currentStreak: currentStreak ?? this.currentStreak,
    bestStreak: bestStreak ?? this.bestStreak,
    shufflesUsed: shufflesUsed ?? this.shufflesUsed,
    attemptId: attemptId ?? this.attemptId,
    recordedFirstMatch: recordedFirstMatch ?? this.recordedFirstMatch,
    automaticRefreshes: automaticRefreshes ?? this.automaticRefreshes,
    recoveryNeeded: recoveryNeeded ?? this.recoveryNeeded,
    canUndo: canUndo ?? this.canUndo,
    extraUndosUsed: extraUndosUsed ?? this.extraUndosUsed,
    freeUndosRemaining: freeUndosRemaining ?? this.freeUndosRemaining,
    blockedTileUid: clearBlockedTile
        ? null
        : (blockedTileUid ?? this.blockedTileUid),
    blockingTileUids: clearBlockedTile
        ? const {}
        : (blockingTileUids ?? this.blockingTileUids),
  );

  static GameState initial() => const GameState(
    tiles: [],
    status: GameStatus.idle,
    difficulty: DifficultyMode.normal,
    score: 0,
    moves: 0,
    hintsUsed: 0,
    secondsElapsed: 0,
    loadError: null,
    levelId: 1,
    bestStreak: 0,
    shufflesUsed: 0,
    recoveryNeeded: false,
    canUndo: false,
    freeUndosRemaining: 1,
  );
}
