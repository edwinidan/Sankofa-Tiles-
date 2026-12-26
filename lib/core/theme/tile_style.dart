import '../constants/tile_data.dart';

enum TileStyle {
  wood('Classic Wood', null),
  jade('Royal Jade', 'royal_jade'),
  ivory('Classic Ivory', 'classic_ivory');

  const TileStyle(this.label, this.directory);
  final String label;
  final String? directory;

  String? face(TileDefinition tile) => directory == null
      ? tile.assetPath
      : 'assets/tiles/$directory/${tile.id}.png';

  String get back => directory == null
      ? 'assets/adinkra tile back tile.png'
      : 'assets/tiles/$directory/back.png';
}
