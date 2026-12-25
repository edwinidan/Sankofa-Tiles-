import 'package:flutter/material.dart';

import '../core/theme/game_skin.dart';
import '../core/theme/sankofa_game_theme.dart';

class SankofaBackground extends StatelessWidget {
  final Widget child;

  const SankofaBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: context.skin.dark),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const IgnorePointer(child: GameFelt()),
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.skin.dark.withValues(alpha: 0.34),
              ),
            ),
          ),
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.25),
                  radius: 1.15,
                  colors: [
                    context.skin.glow.withValues(alpha: 0.12),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.2),
                  ],
                  stops: const [0, 0.62, 1],
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class GameFelt extends StatelessWidget {
  const GameFelt({super.key});
  @override
  Widget build(BuildContext context) {
    final texture = Image.asset(
      SankofaGameTheme.gameBackgroundTexture,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
    );
    final filter = context.skin.felt;
    return filter == null
        ? texture
        : ColorFiltered(colorFilter: filter, child: texture);
  }
}
