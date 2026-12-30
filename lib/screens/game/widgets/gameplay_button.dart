import 'package:flutter/material.dart';

import '../../../core/theme/game_skin.dart';
import '../../../core/theme/game_menu_theme.dart';
import '../../../widgets/game_menu_components.dart';

/// A raised control on the play surface.
class GameplayButton extends StatelessWidget {
  const GameplayButton({
    super.key,
    required this.diameter,
    required this.label,
    required this.onTap,
    this.icon,
    this.artwork,
    this.explanation,
    this.showLabel = false,
    this.empty = false,
  }) : assert((icon == null) != (artwork == null));

  final double diameter;
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final String? artwork, explanation;
  final bool showLabel;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      label: label,
      hint: explanation,
      child: Tooltip(
        message: explanation ?? label,
        excludeFromSemantics: true,
        child: GamePressable(
          onTap: onTap,
          child: ExcludeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: diameter,
                  height: diameter,
                  padding: enabled
                      ? EdgeInsets.zero
                      : EdgeInsets.all(diameter * .045),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: enabled ? null : const Color(0xff87998c),
                    boxShadow: [
                      BoxShadow(
                        color: enabled
                            ? context.skin.disc.last
                            : context.skin.middle,
                        offset: const Offset(0, 2),
                      ),
                      const BoxShadow(
                        color: Colors.black38,
                        blurRadius: 4,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: enabled
                          ? RadialGradient(
                              center: const Alignment(-.18, -.63),
                              radius: .85,
                              colors: context.skin.disc,
                              stops: const [0, .36, .82, 1],
                            )
                          : null,
                      color: context.skin.glow,
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (icon != null)
                          Icon(
                            icon,
                            color: GameMenuTheme.cream,
                            size: diameter * .58,
                            shadows: [
                              Shadow(
                                color: context.skin.ink,
                                offset: const Offset(0, 2),
                                blurRadius: 2,
                              ),
                            ],
                          )
                        else
                          Image.asset(
                            artwork!,
                            width: diameter * .7,
                            height: diameter * .7,
                          ),
                        if (empty)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: context.skin.ink,
                                shape: BoxShape.circle,
                                border: Border.all(color: GameMenuTheme.cream),
                              ),
                              child: Icon(
                                Icons.add_rounded,
                                color: GameMenuTheme.cream,
                                size: diameter * .30,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (showLabel) ...[
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 15,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label, style: GameMenuTheme.badge),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
