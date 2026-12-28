import '../../models/tile_model.dart';
import 'board_solver.dart';

int faceDownTileCount(int level) => switch (level) {
  <= 20 => 0,
  <= 40 => 2 + (level - 21) ~/ 7,
  <= 80 => 4 + (level - 41) ~/ 14,
  <= 120 => 6 + (level - 81) ~/ 14,
  _ => 8 + ((level - 121) ~/ 20).clamp(0, 4),
};

/// Change only the artwork shown on the solved deal, never the tile positions
/// or symbols. Leave a visible opening pair and a playable back when possible.
List<TileModel> dealFaceDownTiles(int level, List<TileModel> tiles) {
  final count = faceDownTileCount(level);
  if (count == 0) return tiles;

  final free = BoardSolver.getFreeTiles(tiles)..shuffle();
  final opening = BoardSolver.findAvailableMatchingPairs(tiles).firstOrNull;
  final keepVisible = <TileModel>{
    if (opening != null && free.length > 2) ...[opening.first, opening.second],
  };
  final candidates = tiles.where((t) => !keepVisible.contains(t)).toList()
    ..shuffle();
  final covered = <TileModel>{
    ...free.where((t) => !keepVisible.contains(t)).take(1),
    ...candidates,
  }.take(count).toSet();
  return [
    for (final tile in tiles)
      covered.contains(tile)
          ? tile.copyWith(visibility: TileVisibility.covered)
          : tile,
  ];
}
