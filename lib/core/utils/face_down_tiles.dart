import '../../models/tile_model.dart';
import 'board_solver.dart';
import '../constants/level_challenge.dart';

int faceDownTileCount(int level) {
  if (level <= 20) return 0;
  final (base, cap) = switch (level) {
    <= 40 => (2 + (level - 21) ~/ 7, 4),
    <= 80 => (4 + (level - 41) ~/ 14, 6),
    <= 120 => (6 + (level - 81) ~/ 14, 8),
    _ => (8 + (level - 121) ~/ 20, 12),
  };
  return (base + LevelChallenge.forLevel(level).extraCovered).clamp(0, cap);
}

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
