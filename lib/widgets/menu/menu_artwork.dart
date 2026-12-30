import 'package:flutter/material.dart';

import '../../core/constants/tile_data.dart';
import '../../core/economy/economy_models.dart';

abstract final class GameArtwork {
  static Widget boosterIcon(BoosterType type) => switch (booster(type)) {
    null => const Icon(Icons.undo_rounded, size: 32),
    final path => Image.asset(path, width: 32, height: 32),
  };
  static String? booster(BoosterType type) => switch (type) {
    BoosterType.undo => null,
    BoosterType.hint => 'assets/menu/boost_hint.webp',
    BoosterType.shuffle => 'assets/menu/boost_shuffle.webp',
    BoosterType.openPath => 'assets/menu/boost_open_path.webp',
  };
  static const daily = 'assets/menu/daily.webp';
  static const journey = 'assets/menu/journey.webp';
  static const shop = 'assets/menu/shop.webp';
  static const progress = 'assets/menu/progress.webp';
  static const settings = 'assets/menu/settings.webp';
}

class GameCollectionTiles extends StatelessWidget {
  const GameCollectionTiles({super.key});

  // Use the board artwork so the shortcut tracks future tile updates.
  static final _tiles = [
    for (final id in ['dwennimmen', 'sankofa2', 'gye_nyame'])
      kAllTiles.firstWhere((tile) => tile.id == id).assetPath!,
  ];

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    clipBehavior: Clip.none,
    children: [
      for (var i = 0; i < _tiles.length; i++)
        FractionalTranslation(
          translation: Offset((1 - i) * .23, i == 1 ? -.08 : .025),
          child: Transform.rotate(
            angle: (1 - i) * .34,
            child: FractionallySizedBox(
              heightFactor: .94,
              child: Image.asset(
                _tiles[i],
                excludeFromSemantics: true,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
    ],
  );
}
