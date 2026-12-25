import 'package:flutter/material.dart';

class TileBackWidget extends StatelessWidget {
  static const assetPath = 'assets/adinkra tile back tile.png';
  final double width;
  final double height;

  const TileBackWidget({super.key, this.width = 60, this.height = 80});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: Image.asset(
          assetPath,
          width: width,
          height: height,
          fit: BoxFit.fill,
        ),
      ),
    );
  }
}
