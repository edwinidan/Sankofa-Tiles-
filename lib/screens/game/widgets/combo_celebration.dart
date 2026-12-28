import 'dart:math';
import 'package:flutter/material.dart';

import '../../../core/theme/game_skin.dart';

class ComboCelebration extends StatelessWidget {
  const ComboCelebration({super.key, required this.streak});
  final int streak;
  static const duration = Duration(milliseconds: 1050);

  @override
  Widget build(BuildContext context) {
    final tier = switch (streak) {
      >= 30 => 5,
      >= 20 => 4,
      >= 15 => 3,
      >= 10 => 2,
      >= 5 => 1,
      _ => 0,
    };
    final reduced = MediaQuery.disableAnimationsOf(context);
    final accent = const [
      0xffffb329,
      0xffff8e08,
      0xffff6218,
      0xffff4066,
      0xfffa2364,
      0xff14c894,
    ][tier];
    final compact = MediaQuery.sizeOf(context).height < 670;
    final title = Semantics(
      label: 'Combo $streak',
      excludeSemantics: true,
      child: SizedBox(
        height: compact ? 47 : 63,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              _GoldType('Combo ', 27 + tier * 2.0, const Color(0xffffa300)),
              _GoldType(
                '$streak',
                42 + tier * 4.0,
                Color(accent),
                number: true,
              ),
            ],
          ),
        ),
      ),
    );
    if (reduced) return Align(alignment: Alignment.topCenter, child: title);
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: duration,
        child: title,
        builder: (context, progress, child) {
          final t = progress;
          final scale =
              .34 + .66 * Curves.easeOutBack.transform(min(1.0, t * 5.4));
          return CustomPaint(
            painter: _Burst(t, tier, streak),
            child: Align(
              alignment: Alignment.topCenter,
              child: Transform.translate(
                offset: Offset(0, 2 - 12 * t * t),
                child: Transform.scale(
                  scale: scale,
                  child: Opacity(
                    opacity: ((1 - t) * 3.5).clamp(0.0, 1.0),
                    child: child,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GoldType extends StatelessWidget {
  const _GoldType(this.text, this.size, this.accent, {this.number = false});
  final bool number;
  final String text;
  final double size;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      letterSpacing: -.6,
      height: 1.15,
      fontStyle: FontStyle.italic,
    );
    final edge = number ? const Color(0xff9b1035) : const Color(0xff79300a);
    return Stack(
      children: [
        Transform.translate(
          offset: const Offset(0, 3),
          child: Text(
            text,
            style: style.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeJoin = StrokeJoin.round
                ..strokeWidth = size * .21
                ..color = number
                    ? const Color(0xff460522)
                    : const Color(0xff441307),
            ),
          ),
        ),
        Text(
          text,
          style: style.copyWith(
            shadows: const [
              Shadow(
                color: Colors.black87,
                offset: Offset(0, 3),
                blurRadius: 5,
              ),
            ],
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeJoin = StrokeJoin.round
              ..strokeWidth = size * .14
              ..color = edge,
          ),
        ),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white,
              const Color(0xfffff6ad),
              number
                  ? Color.lerp(accent, const Color(0xffffd96a), .7)!
                  : accent,
              const Color(0xffffef84),
            ],
            stops: const [0, .37, .72, 1],
          ).createShader(bounds),
          child: Text(text, style: style),
        ),
      ],
    );
  }
}

class _Burst extends CustomPainter {
  const _Burst(this.t, this.tier, this.seed);
  final double t;
  final int tier, seed;
  static const colors = [
    0xffffde42,
    0xfffff6bf,
    0xff43edbe,
    0xffff567d,
    0xff51dfff,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final random = Random(seed);
    final paint = Paint();
    final origin = Offset(size.width / 2, 24 + tier * 3.0);
    final spread = min(size.width, 460.0);
    for (int i = 0; i < 12 + tier * 10; i++) {
      final angle = random.nextDouble() * 2 * pi;
      final speed = .18 + random.nextDouble() * .42;
      final u = t * (1.02 + random.nextDouble() * .65);
      if (u >= 1) continue;
      final p =
          origin +
          Offset.fromDirection(angle, spread * speed * u * (2 - u)) +
          Offset(0, spread * (.16 + .09 * tier) * u * u);
      final confetti = tier >= 2 && i.isEven;
      final radius = (1.6 + speed * 4) * sin(pi * sqrt(u));
      paint.color = Color(
        colors[i % (tier >= 3 ? 5 : 2)],
      ).withValues(alpha: min(1.0, (1 - u) * 3));
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(angle + u * 9);
      if (confetti) {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: radius * 1.5,
            height: radius * 3 * cos(u * 10 + angle).abs(),
          ),
          paint,
        );
      } else {
        canvas.drawOval(
          Rect.fromLTRB(
            -radius * 1.8,
            -radius * .32,
            radius * 1.8,
            radius * .32,
          ),
          paint,
        );
        canvas.drawOval(
          Rect.fromLTRB(
            -radius * .32,
            -radius * 1.8,
            radius * .32,
            radius * 1.8,
          ),
          paint,
        );
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Burst old) => old.t != t || old.seed != seed;
}

/// Full-screen accents stay at the perimeter so tiles remain easy to read.
class MilestoneGlow extends StatelessWidget {
  const MilestoneGlow({
    super.key,
    required this.streak,
    this.finalPair = false,
  });
  final bool finalPair;
  final int streak;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: ComboCelebration.duration,
      builder: (context, progress, _) {
        if (progress >= 1) return const SizedBox.shrink();
        return CustomPaint(
          painter: _EdgeBurst(progress, finalPair ? 30 : streak),
        );
      },
    ),
  );
}

class _EdgeBurst extends CustomPainter {
  const _EdgeBurst(this.t, this.streak);
  final double t;
  final int streak;

  @override
  void paint(Canvas canvas, Size size) {
    final level = (streak ~/ 5).clamp(1, 6);
    final color = Color(
      const [
        0xffffce50,
        0xff44ffe3,
        0xff65dcff,
        0xff50ffdf,
        0xffbe95ff,
        0xffffcd41,
      ][level - 1],
    );
    final power = min(1.0, t * 8) * pow(1 - t, 1.35).toDouble();
    final width = min(54.0, size.shortestSide * (.052 + .009 * level));
    final paint = Paint();
    final rng = Random(streak);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final right in [false, true]) {
      canvas.save();
      if (right) {
        canvas.translate(size.width, 0);
        canvas.scale(-1, 1);
      }
      final bounds = Rect.fromLTWH(0, 0, width, size.height);
      paint.shader = LinearGradient(
        colors: [
          Color.lerp(color, Colors.white, .65)!.withValues(alpha: power),
          color.withValues(alpha: power * .67),
          color.withAlpha(0),
        ],
        stops: const [0, .18, 1],
      ).createShader(bounds);
      canvas.drawRect(bounds, paint);
      paint.shader = null;
      // Woven streamers run independently of the next combo number.
      for (var j = 0; j < min(4, level + 1); j++) {
        final hue = const [
          Color(0xffff375f),
          Color(0xffffcc27),
          Color(0xff23ebac),
          Color(0xff63cfff),
        ][j];
        final path = Path();
        for (var k = 0; k <= 24; k++) {
          final u = (t * 1.20 - k * .013 - j * .025).clamp(0.0, 1.0);
          final x =
              size.width * (.21 + j * .015) * sin(pi * u) + 5 * sin(26 * u + j);
          final y = size.height * (.28 + j * .04 - .38 * u + .9 * u * u);
          if (k == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        final fade = min(1.0, (1 - t) * 3);
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = hue.withValues(alpha: fade);
        canvas.drawPath(path, paint);
        canvas.drawPath(
          path,
          paint
            ..strokeWidth = 1.1
            ..color = Colors.white.withValues(alpha: .75 * fade),
        );
        paint.style = PaintingStyle.fill;
      }
      // Two opposed arcs shoot in from the sides, then fall under gravity.
      for (int i = 0; i < 12 + level * 5; i++) {
        final phase = rng.nextDouble();
        final u = t * (.92 + phase * .38);
        final arc = rng.nextDouble();
        final spin = rng.nextDouble() * pi + u * (6 + phase * 9);
        final spark = i % 3 == 0;
        final x = spark ? width * arc : width * (.4 + arc * 3.7) * sin(pi * u);
        final y =
            size.height *
            (spark
                ? (phase - .16 * u)
                : .28 + .47 * phase - (.55 + .28 * arc) * u + .95 * u * u);
        final r = (1.8 + 2 * phase) * min(1.0, t * 10);
        final tint = level == 1 && spark
            ? color
            : Color(_Burst.colors[i % _Burst.colors.length]);
        paint.color = Color.lerp(
          tint,
          Colors.white,
          spark ? .82 : .35 * pow(cos(spin), 6),
        )!.withValues(alpha: min(1.0, (1 - t) * 2.6));
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(spin);
        if (spark) {
          final ray = r * (.5 + sin(spin).abs());
          canvas.drawOval(Rect.fromLTRB(-ray, -.7, ray, .7), paint);
          canvas.drawOval(Rect.fromLTRB(-.7, -ray, .7, ray), paint);
        } else {
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset.zero,
              width: r * 1.4,
              height: r * 2.9 * cos(spin).abs(),
            ),
            paint,
          );
        }
        canvas.restore();
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EdgeBurst old) => old.t != t || old.streak != streak;
}

/// Separate from the number so an incoming pair never cuts off the praise.
class ComboPraise extends StatelessWidget {
  const ComboPraise({super.key, required this.text, required this.finalPair});
  final String text;
  final bool finalPair;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 670;
    final title = _GoldType(
      text,
      finalPair ? 39 : (compact ? 17 : 22),
      const Color(0xffffa938),
      number: !finalPair,
    );
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Align(
      alignment: finalPair ? const Alignment(0, -.2) : Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          finalPair ? 0 : (compact ? 49 : 65),
          18,
          0,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: reduced
              ? title
              : TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1250),
                  child: title,
                  builder: (context, t, child) {
                    final enter = const Interval(
                      .12,
                      .33,
                      curve: Curves.easeOutBack,
                    ).transform(t);
                    return Opacity(
                      opacity:
                          enter.clamp(0.0, 1.0) *
                          (finalPair
                              ? 1
                              : 1 - const Interval(.72, 1).transform(t)),
                      child: Transform.scale(
                        scale: .7 + .3 * enter,
                        child: child,
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

/// One painter for the whole perimeter. Repaint without rebuilding the board.
class StreakLight extends StatefulWidget {
  const StreakLight({
    super.key,
    required this.streak,
    required this.active,
    required this.finalPair,
  });
  final int streak;
  final bool active, finalPair;
  @override
  State<StreakLight> createState() => _StreakLightState();
}

class _StreakLightState extends State<StreakLight>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  );
  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final showSparkles = widget.active && !reduced;
    final intensity = widget.finalPair
        ? 1.0
        : switch (widget.streak) {
            < 5 => 0.0,
            < 10 => .32,
            < 15 => .51,
            < 20 => .68,
            < 25 => .8,
            < 30 => .93,
            _ => 1.0,
          };
    return TweenAnimationBuilder<double>(
      tween: Tween(end: intensity),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 470),
      builder: (context, power, _) {
        if (power == 0 || !showSparkles) {
          _clock.stop();
        } else if (!_clock.isAnimating) {
          _clock.repeat();
        }
        if (power == 0) return const SizedBox.shrink();
        return RepaintBoundary(
          child: CustomPaint(
            painter: _LightPainter(
              _clock,
              power,
              context.skin == GameSkin.blue,
              showSparkles,
            ),
          ),
        );
      },
    );
  }
}

class _LightPainter extends CustomPainter {
  _LightPainter(this.clock, this.power, this.blue, this.showSparkles)
    : super(repaint: clock);
  final Animation<double> clock;
  final double power;
  final bool blue, showSparkles;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final pulse = .8 + .18 * sin(4 * pi * t);
    final strength = power * pulse;
    final tint = Color.lerp(
      const Color(0xffffcf4f),
      blue ? const Color(0xff56eaff) : const Color(0xff45ffd8),
      ((power - .31) * 3).clamp(0.0, 1.0),
    )!;
    final width = min(68.0, size.width * (.06 + .105 * power));
    final paint = Paint()..blendMode = BlendMode.plus;
    final zone = Rect.fromLTWH(0, 0, width, size.height);
    final light = LinearGradient(
      colors: [
        Colors.white.withValues(alpha: strength * .67),
        tint.withValues(alpha: strength * .48),
        tint.withValues(alpha: strength * .13),
        tint.withAlpha(0),
      ],
      stops: const [0, .085, .45, 1],
    ).createShader(zone);
    for (var side = 0; side < 2; side++) {
      canvas.save();
      if (side == 1) {
        canvas.translate(size.width, 0);
        canvas.scale(-1, 1);
      }
      canvas.drawRect(zone, paint..shader = light);
      paint.shader = null;
      if (showSparkles) {
        for (var i = 0; i < 12 + 24 * power; i++) {
          final u = (i * .618 + side * .3 + t * (1 + i % 2)) % 1;
          final phase = i * 5.832 + side;
          final x =
              width *
              (.1 + .84 * ((i * .371) % 1) + .09 * sin(phase + t * 2 * pi));
          final pos = Offset(x, size.height * (1 - u));
          final sparkle = pow(.5 + .5 * sin(phase + 8 * pi * t), 3).toDouble();
          final r = (1.1 + 3 * sparkle) * sin(pi * u);
          paint.color = (i % 3 == 0 ? const Color(0xffffdb50) : Colors.white)
              .withValues(alpha: (.5 + .5 * power) * sin(pi * u));
          canvas.drawCircle(pos, .41 * r, paint);
          if (sparkle > .25) {
            canvas.drawOval(
              Rect.fromCenter(center: pos, width: 3 * r, height: .42 * r),
              paint,
            );
            canvas.drawOval(
              Rect.fromCenter(center: pos, width: .42 * r, height: 3 * r),
              paint,
            );
          }
        }
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_LightPainter old) =>
      old.power != power ||
      old.blue != blue ||
      old.showSparkles != showSparkles;
}
