import 'package:flutter/material.dart';

import '../../../core/theme/game_skin.dart';
import '../../../core/theme/game_menu_theme.dart';
import '../../../widgets/game_menu_components.dart';

/// The five raised controls on the play surface.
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
  }) : assert((icon == null) != (artwork == null));

  final double diameter;
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final String? artwork, explanation;
  final bool showLabel;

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
                  padding: EdgeInsets.all(diameter * .045),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: enabled ? GameMenuTheme.goldEdge : null,
                    color: const Color(0xff87998c),
                    boxShadow: [
                      BoxShadow(
                        color: enabled
                            ? const Color(0xff805112)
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
                        if (enabled)
                          Positioned(
                            top: diameter * .045,
                            left: diameter * .2,
                            child: Container(
                              width: diameter * .44,
                              height: diameter * .13,
                              decoration: const BoxDecoration(
                                borderRadius: BorderRadius.all(
                                  Radius.elliptical(20, 7),
                                ),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Colors.white60, Colors.transparent],
                                ),
                              ),
                            ),
                          ),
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
