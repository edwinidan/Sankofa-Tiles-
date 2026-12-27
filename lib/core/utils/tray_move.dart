import 'dart:math';

import '../../models/game_state.dart';
import '../../models/tile_model.dart';
import '../scoring/level_scoring.dart';

/// Apply one free, revealed tile to a non-full tray.
GameState collectTrayTile(GameState state, TileModel tile) {
  final tray = [...state.tray];
  final index = tray.indexWhere((held) => held.def.id == tile.def.id);
  final matched = index >= 0;
  if (matched) {
    tray.removeAt(index);
  } else {
    tray.add(tile.copyWith(isMismatched: false));
  }
  final streak = matched
      ? state.currentStreak + 1
      : (tray.length == 1 ? state.currentStreak : 0);
  final full = tray.length == GameState.trayCapacity;
  return state.copyWith(
    tray: List.unmodifiable(tray),
    tiles: [
      for (final t in state.tiles)
        t.uid == tile.uid ? t.copyWith(isMatched: true) : t,
    ],
    moves: state.moves + 1,
    currentStreak: streak,
    bestStreak: max(streak, state.bestStreak),
    score:
        state.score + (matched ? pairScore + comboBonusForStreak(streak) : 0),
    canUndo: !full && state.freeUndosRemaining > 0,
    status: full ? GameStatus.lost : GameStatus.playing,
  );
}
