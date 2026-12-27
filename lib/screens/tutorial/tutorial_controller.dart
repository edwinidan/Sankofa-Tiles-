import '../../core/constants/tile_data.dart';
import '../../core/utils/board_solver.dart';
import '../../core/utils/tray_move.dart';
import '../../models/game_state.dart';
import '../../models/tile_model.dart';

/// Isolated from the campaign so replay never changes a paused board.
class TutorialController {
  GameState game = _board();
  int get lessonNumber => game.moves < 2 ? 1 : 2;
  bool get cleared => game.hasWon;
  bool isFree(TileModel tile) => BoardSolver.isTileFree(tile, game.tiles);
  TileModel? get target => cleared ? null : game.tiles[game.moves];

  (String, String) get instruction => lessonNumber == 1
      ? ('Match the top tiles to unlock the tiles below.', 'top tiles')
      : game.moves < 6
      ? ('Match the outer tiles to free the middle tiles.', 'outer tiles')
      : ('Tap the last pair to clear the board.', 'last pair');

  bool collect(String uid) {
    final tile = target;
    if (tile == null || uid != tile.uid || !isFree(tile)) return false;
    game = collectTrayTile(game, tile);
    return true;
  }

  static GameState _board() {
    TileModel tile(
      String id,
      int symbol,
      int col, {
      int row = 0,
      int layer = 0,
    }) => TileModel(
      uid: id,
      def: kAllTiles[symbol],
      row: row,
      col: col,
      layer: layer,
    );
    return GameState(
      levelId: 0,
      trayMode: true,
      status: GameStatus.playing,
      difficulty: DifficultyMode.normal,
      moves: 0,
      score: 0,
      hintsUsed: 0,
      secondsElapsed: 0,
      tiles: [
        tile('top-a', 9, 1, row: 1, layer: 1),
        tile('top-b', 9, 3, row: 1, layer: 1),
        tile('bottom-a', 14, 0),
        tile('bottom-b', 14, 4),
        tile('outer-a', 23, 0, row: 2),
        tile('outer-b', 23, 4, row: 2),
        tile('middle-a', 16, 2),
        tile('middle-b', 16, 2, row: 2),
      ],
    );
  }
}
