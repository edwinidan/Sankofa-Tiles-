import 'package:flutter/material.dart';

import '../core/theme/tile_style.dart';

class TileBackWidget extends StatelessWidget {
  final TileStyle style;
  final double width;
  final double height;

  const TileBackWidget({
    super.key,
    this.style = TileStyle.wood,
    this.width = 60,
    this.height = 80,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: Image.asset(
          style.back,
          width: width,
          height: height,
          fit: BoxFit.fill,
        ),
      ),
    );
  }
}
