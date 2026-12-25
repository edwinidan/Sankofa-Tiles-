import 'package:flutter/material.dart';

class ArchScene extends StatelessWidget {
  const ArchScene({super.key});

  @override
  Widget build(BuildContext context) => ColorFiltered(
    // Keep the sky and foliage consistent as the player switches themes.
    colorFilter: const ColorFilter.matrix([
      .96, 0, .04, 0, 0,
      0, .89, .11, 0, 0,
      0, .22, .78, 0, 0,
      0, 0, 0, 1, 0,
    ]),
    child: Image.asset(
      'assets/menu/arch_pastel.png',
      fit: BoxFit.cover,
      alignment: const Alignment(0, -.55),
      excludeFromSemantics: true,
    ),
  );
}
