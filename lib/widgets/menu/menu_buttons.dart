import 'package:flutter/material.dart';
import '../../core/theme/game_skin.dart';
import '../../core/theme/game_menu_theme.dart';
import 'menu_motion.dart';

class GameIconButton extends StatelessWidget {
  const GameIconButton({
    super.key,
    this.artwork,
    this.icon,
    this.tone = GameTone.secondary,
    required this.label,
    required this.onPressed,
  }) : assert((artwork == null) != (icon == null));
  final String? artwork;
  final IconData? icon;
  final GameTone tone;
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: GamePressable(
      onTap: onPressed,
      child: SizedBox.square(
        dimension: GameMenuTheme.touchSize,
        child: Center(
          child: SizedBox(
            width: 42,
            height: 44,
            child: artwork != null
                ? Opacity(
                    opacity: onPressed == null ? .45 : 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: context.skin.border,
                            offset: const Offset(0, 2),
                          ),
                          const BoxShadow(
                            color: Color(0x55462e74),
                            blurRadius: 4,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Center(
                        child: SizedBox.square(
                          dimension: 42,
                          // The home artwork includes a gold rim and a lower
                          // bevel. Center the colored face inside the crop.
                          child: ClipOval(
                            child: Transform.translate(
                              offset: const Offset(0, 1.45),
                              child: Transform.scale(
                                scale: 1.18,
                                child: ColorFiltered(
                                  colorFilter: context.skin.iconFilter,
                                  child: Image.asset(
                                    artwork!,
                                    fit: BoxFit.fitWidth,
                                    excludeFromSemantics: true,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : _RoundIcon(
                    icon: icon!,
                    tone: onPressed == null
                        ? GameTone.disabled
                        : context.skin.resolve(tone),
                  ),
          ),
        ),
      ),
    ),
  );
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.tone, required this.icon});
  final GameTone tone;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(2),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: GameMenuTheme.goldEdge,
      boxShadow: [
        BoxShadow(color: tone.edge, offset: const Offset(0, 2)),
        ...GameMenuTheme.panelShadow,
      ],
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-.32, -.62),
          radius: .86,
          colors: [tone.highlight, tone.face, tone.edge],
          stops: const [0, .57, 1],
        ),
      ),
      child: Icon(
        icon,
        size: 27,
        color: GameMenuTheme.cream,
        shadows: [
          Shadow(color: tone.ink, offset: const Offset(0, 2), blurRadius: 2),
        ],
      ),
    ),
  );
}

class GamePrimaryButton extends StatelessWidget {
  const GamePrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.tone = GameTone.primary,
    this.showGoldRim = true,
    this.width = double.infinity,
    this.height = 60,
    this.icon,
    this.detail,
  }) : assert(
         height >= GameMenuTheme.touchSize && width >= GameMenuTheme.touchSize,
       );
  final double width, height;
  final String label;
  final VoidCallback? onPressed;
  final GameTone tone;
  final IconData? icon;
  final String? detail;
  final bool showGoldRim;

  @override
  Widget build(BuildContext context) {
    final surface = onPressed == null
        ? GameTone.disabled
        : context.skin.resolve(tone);
    final style = GameMenuTheme.button(context, height * .42);
    return GamePressable(
      onTap: surface == GameTone.disabled ? null : onPressed,
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _ButtonPainter(surface, showGoldRim),
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, 6, 18, height * .13),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(
                      icon,
                      color: GameMenuTheme.cream,
                      size: height * .48,
                      shadows: [
                        Shadow(offset: const Offset(0, 2), color: surface.ink),
                      ],
                    ),
                    const SizedBox(width: 6),
                  ],
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      // Paint a continuous dark edge around the live level number.
                      ExcludeSemantics(
                        child: RichText(
                          textScaler: MediaQuery.textScalerOf(context),
                          text: TextSpan(
                            text: label,
                            style: DefaultTextStyle.of(context).style
                                .merge(style)
                                .copyWith(
                                  foreground: Paint()
                                    ..style = PaintingStyle.stroke
                                    ..strokeJoin = StrokeJoin.round
                                    ..strokeWidth = height * .038
                                    ..color = surface.ink,
                                  shadows: [
                                    Shadow(
                                      color: surface.ink,
                                      offset: const Offset(0, 2),
                                      blurRadius: 1.5,
                                    ),
                                  ],
                                ),
                          ),
                        ),
                      ),
                      Text(
                        label,
                        style: style.copyWith(color: const Color(0xfffff9dc)),
                      ),
                    ],
                  ),
                  if (detail != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      detail!,
                      style: style.copyWith(
                        color: GameMenuTheme.cream,
                        fontSize: height * .3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ButtonPainter extends CustomPainter {
  const _ButtonPainter(this.tone, this.showGoldRim);
  final bool showGoldRim;
  final GameTone tone;
  @override
  void paint(Canvas canvas, Size size) {
    // Scale uniformly by height so wide actions retain circular corners.
    canvas.save();
    final scale = size.height / 164;
    final width = size.width / scale;
    canvas.scale(scale, scale);
    final rim = RRect.fromLTRBR(0, 0, width, 160, const Radius.circular(42));
    canvas.drawRRect(
      rim.shift(const Offset(0, 9)),
      Paint()
        ..color = showGoldRim ? const Color(0x85432112) : Colors.black54
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawRRect(
      rim.shift(const Offset(0, 5)),
      Paint()..color = showGoldRim ? const Color(0xff9b4d09) : tone.ink,
    );
    void shade(RRect shape, List<Color> colors, List<double> stops) {
      final gradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
        stops: stops,
      );
      canvas.drawRRect(
        shape,
        Paint()..shader = gradient.createShader(shape.outerRect),
      );
    }

    if (showGoldRim) {
      canvas.drawRRect(
        rim,
        Paint()..shader = GameMenuTheme.goldEdge.createShader(rim.outerRect),
      );
    }
    final primary = tone == GameTone.primary;
    shade(
      showGoldRim ? rim.deflate(9) : rim,
      primary && showGoldRim
          ? const [
              Color(0xffac7b04),
              Color(0xff62ad00),
              Color(0xff238700),
              Color(0xff22710b),
            ]
          : [tone.ink, tone.face, tone.edge, tone.ink],
      const [0, .10, .85, 1],
    );
    shade(
      showGoldRim
          ? RRect.fromLTRBR(11, 13, width - 11, 138, const Radius.circular(32))
          : RRect.fromLTRBR(0, 0, width, 144, const Radius.circular(42)),
      [
        tone.highlight,
        primary
            ? const Color(0xffa1e500)
            : Color.lerp(tone.highlight, tone.face, .36)!,
        tone.face,
        primary ? const Color(0xff53ab00) : tone.edge,
        primary ? const Color(0xff439e00) : tone.edge,
      ],
      const [0, .09, .49, .95, 1],
    );
    canvas.translate(32, 32);
    canvas.rotate(-.8);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 23, height: 13),
      Paint()
        ..color = const Color(0x70faff91)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ButtonPainter oldDelegate) =>
      tone != oldDelegate.tone || showGoldRim != oldDelegate.showGoldRim;
}
