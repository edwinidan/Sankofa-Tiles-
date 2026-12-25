import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../models/game_state.dart';

/// Both halves of a pair share one impact. Resolve the cached tile texture
/// during flight, then draw its broken faces in a single canvas pass.
class WoodImpact extends StatefulWidget {
  const WoodImpact({
    super.key,
    required this.center,
    required this.tileSize,
    required this.assetPath,
    required this.seed,
  });
  final Offset center;
  final Size tileSize;
  final String? assetPath;
  final int seed;

  @override
  State<WoodImpact> createState() => _WoodImpactState();
}

class _WoodImpactState extends State<WoodImpact>
    with SingleTickerProviderStateMixin {
  late final _Debris debris = _Debris(widget.seed);
  late final AnimationController clock = AnimationController(
    vsync: this,
    duration: PendingMatchAnimation.lifetime,
  )..forward();
  ImageStream? stream;
  ImageInfo? texture;
  late final listener = ImageStreamListener((info, synchronous) {
    texture?.dispose();
    texture = info;
    if (!synchronous) setState(() {});
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final path = widget.assetPath;
    if (path == null) return;
    final next = AssetImage(
      path,
    ).resolve(createLocalImageConfiguration(context));
    if (next.key == stream?.key) return;
    stream?.removeListener(listener);
    stream = next..addListener(listener);
  }

  @override
  void dispose() {
    stream?.removeListener(listener);
    texture?.dispose();
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _ImpactPainter(
        clock,
        widget.center,
        widget.tileSize,
        debris,
        texture?.image,
      ),
    ),
  );
}

class _Chip {
  _Chip(List<Offset> corners, Random rng) {
    center = corners.reduce((a, b) => a + b) / corners.length.toDouble();
    shape = Path()..addPolygon(corners.map((p) => p - center).toList(), true);
    final angle = center.direction + (rng.nextDouble() - .5) * 1.25;
    velocity =
        Offset.fromDirection(angle, 1.1 + rng.nextDouble() * 1.9) -
        Offset(0, 1.35 + rng.nextDouble() * .95);
    spin = (rng.nextDouble() - .5) * 11;
    roll = 3 + rng.nextDouble() * 8;
    life = .72 + rng.nextDouble() * .28;
  }
  late final Offset center, velocity;
  late final Path shape;
  late final double spin, roll, life;
}

class _Debris {
  final chips = <_Chip>[];
  final flecks = <({Offset velocity, double size, double phase})>[];

  _Debris(int seed) {
    final rng = Random(seed);
    // Adjacent faces share jagged edges. Coordinates are relative to tile size.
    double edge(int i) =>
        i / 4 - .5 + (i == 0 || i == 4 ? 0 : (rng.nextDouble() - .5) * .17);
    final grid = List.generate(
      5,
      (j) => List.generate(5, (i) => Offset(edge(i), edge(j))),
    );
    for (var j = 0; j < 4; j++) {
      for (var i = 0; i < 4; i++) {
        final a = grid[j][i],
            b = grid[j][i + 1],
            c = grid[j + 1][i + 1],
            d = grid[j + 1][i];
        if (rng.nextBool()) {
          chips.add(_Chip([a, b, c], rng));
          chips.add(_Chip([a, c, d], rng));
        } else {
          chips.add(_Chip([a, b, c, d], rng));
        }
      }
    }
    for (var i = 0; i < 38; i++) {
      flecks.add((
        velocity:
            Offset.fromDirection(
              rng.nextDouble() * pi * 2,
              1.4 + rng.nextDouble() * 2.8,
            ) -
            const Offset(0, 1.8),
        size: .012 + rng.nextDouble() * .03,
        phase: rng.nextDouble() * pi,
      ));
    }
  }
}

class _ImpactPainter extends CustomPainter {
  _ImpactPainter(
    this.clock,
    this.center,
    this.tileSize,
    this.debris,
    this.texture,
  ) : super(repaint: clock);
  final Animation<double> clock;
  final Offset center;
  final Size tileSize;
  final _Debris debris;
  final ui.Image? texture;

  @override
  void paint(Canvas canvas, Size size) {
    final elapsed =
        clock.value * PendingMatchAnimation.lifetime.inMilliseconds -
        PendingMatchAnimation.impact.inMilliseconds;
    if (elapsed < 0) return;
    final t =
        elapsed /
        (PendingMatchAnimation.lifetime - PendingMatchAnimation.impact)
            .inMilliseconds;
    if (t >= 1) return;
    final w = tileSize.width;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    final paint = Paint()..filterQuality = FilterQuality.low;
    final source = texture == null
        ? Rect.zero
        : Rect.fromLTWH(
            0,
            0,
            texture!.width.toDouble(),
            texture!.height.toDouble(),
          );
    final gravity = Offset(0, 4.8 * t * t);
    final flight = t * (1.55 - .55 * t);
    for (final chip in debris.chips) {
      final fade = ((chip.life - t) / .32).clamp(0.0, 1.0);
      if (fade <= 0) continue;
      final angle = chip.roll * t;
      final roll = cos(angle);
      final scale = (1.13 - .29 * t) * sqrt(fade);
      final pos = chip.center + chip.velocity * flight + gravity;
      final tilt = .26 + .74 * roll.abs();
      canvas.save();
      canvas.translate(w * pos.dx, w * pos.dy);
      // A short cast shadow keeps chips legible over the remaining tiles.
      canvas.save();
      canvas.translate(0, w * .075);
      canvas.rotate(chip.spin * flight);
      canvas.scale(w * scale, tileSize.height * scale * tilt);
      canvas.drawPath(
        chip.shape,
        paint
          ..style = PaintingStyle.fill
          ..color = Colors.black.withValues(alpha: .34 * fade),
      );
      canvas.restore();

      canvas.rotate(chip.spin * flight);
      canvas.scale(w * scale, tileSize.height * scale * tilt);
      canvas.save();
      canvas.translate(0, .045 / tilt);
      canvas.drawPath(
        chip.shape,
        paint..color = const Color(0xff703208).withValues(alpha: fade),
      );
      canvas.restore();

      // Turning pieces expose a light cut surface behind the carved face.
      final wood = Color.lerp(
        const Color(0xffeeac55),
        const Color(0xffffebae),
        .5 + .5 * sin(angle),
      )!;
      canvas.drawPath(chip.shape, paint..color = wood.withValues(alpha: fade));
      if (texture != null && roll > 0) {
        canvas.save();
        canvas.clipPath(chip.shape, doAntiAlias: false);
        canvas.drawImageRect(
          texture!,
          source,
          Rect.fromLTWH(-.5 - chip.center.dx, -.5 - chip.center.dy, 1, 1),
          paint..color = Colors.white.withValues(alpha: fade),
        );
        canvas.restore();
      }
      canvas.drawPath(
        chip.shape,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = .019
          ..color = const Color(
            0xffffefb5,
          ).withValues(alpha: fade * (.8 + .2 * sin(angle))),
      );
      canvas.restore();
    }

    paint.style = PaintingStyle.fill;
    for (final (i, fleck) in debris.flecks.indexed) {
      final fade = (1 - t * (1 + fleck.size * 11)).clamp(0.0, 1.0);
      if (fade <= 0) continue;
      final pos = (fleck.velocity * flight + gravity) * w;
      final radius = w * fleck.size;
      if (i % 3 == 0) {
        final delta = Offset.fromDirection(fleck.phase + 9 * t, radius * 2.4);
        canvas.drawLine(
          pos - delta,
          pos + delta,
          paint
            ..strokeWidth = radius
            ..color = const Color(0xffffda74).withValues(alpha: fade),
        );
      } else {
        canvas.drawCircle(
          pos,
          radius,
          paint..color = const Color(0xffffedac).withValues(alpha: fade),
        );
      }
    }

    if (t < .32) {
      final u = t / .32;
      final r = w * (.8 + .68 * u);
      final bounds = Rect.fromCircle(center: Offset.zero, radius: r);
      canvas.drawCircle(
        Offset.zero,
        r,
        paint
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 1 - u),
              const Color(0xffffdc53).withValues(alpha: .92 * (1 - u)),
              const Color(0x00ff9d15),
            ],
            stops: const [0, .48, 1],
          ).createShader(bounds),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ImpactPainter old) =>
      old.clock != clock ||
      old.center != center ||
      old.tileSize != tileSize ||
      old.texture != texture ||
      old.debris != debris;
}
