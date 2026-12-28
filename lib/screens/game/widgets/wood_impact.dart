import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/tile_style.dart';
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
    required this.style,
    this.finalPair = false,
    this.streak = 1,
  });
  final int streak;
  final Offset center;
  final Size tileSize;
  final String? assetPath;
  final TileStyle style;
  final bool finalPair;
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
        widget.style,
        widget.finalPair,
        widget.streak,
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
        Offset.fromDirection(angle, 1.6 + rng.nextDouble() * 2.9) -
        Offset(0, 1.65 + rng.nextDouble() * 1.4);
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
    for (var i = 0; i < 54; i++) {
      flecks.add((
        velocity:
            Offset.fromDirection(
              rng.nextDouble() * pi * 2,
              1.7 + rng.nextDouble() * 4.0,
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
    this.style,
    this.finalPair,
    this.streak,
  ) : super(repaint: clock);
  final Animation<double> clock;
  final int streak;
  final Offset center;
  final Size tileSize;
  final _Debris debris;
  final ui.Image? texture;
  final TileStyle style;
  final bool finalPair;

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
    final material = switch (style) {
      TileStyle.wood => const (
        edge: Color(0xff703208),
        cut: Color(0xffeeac55),
        highlight: Color(0xffffebae),
        rim: Color(0xffffefb5),
        streak: Color(0xffffda74),
        dust: Color(0xffffedac),
        glow: Color(0xffffdc53),
        halo: Color(0xffff9d15),
      ),
      TileStyle.jade => const (
        edge: Color(0xff013921),
        cut: Color(0xff197249),
        highlight: Color(0xff9ce5bc),
        rim: Color(0xffd6fff0),
        streak: Color(0xff62daaa),
        dust: Color(0xffc2ffe1),
        glow: Color(0xff81efbd),
        halo: Color(0xff17a771),
      ),
      TileStyle.ivory => const (
        edge: Color(0xff977e61),
        cut: Color(0xffddc5a5),
        highlight: Color(0xfffff6e7),
        rim: Color(0xfffffcf4),
        streak: Color(0xffecd6ba),
        dust: Color(0xfffff6e5),
        glow: Color(0xfffff0ce),
        halo: Color(0xffe5c396),
      ),
    };
    final w = tileSize.width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (finalPair) {
      final radius = size.longestSide * (1 - pow(1 - t, 2));
      final gold = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 + 7 * (1 - t)
        ..color = const Color(0xffffdf68).withValues(alpha: .85 * (1 - t));
      canvas.drawCircle(center, radius, gold);
      canvas.drawCircle(center, radius * .92, gold..strokeWidth = 1.5);
      gold.style = PaintingStyle.fill;
      for (final (index, fleck) in debris.flecks.indexed) {
        final pos =
            center +
            fleck.velocity * (radius * .14) +
            Offset(0, size.height * .62 * t * t);
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(fleck.phase + 8 * t);
        gold.color =
            (index.isEven ? const Color(0xffffcc27) : const Color(0xfffff6ad))
                .withValues(alpha: min(1.0, (1 - t) * 3));
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: 5,
            height: 11 * cos(12 * t + fleck.phase).abs(),
          ),
          gold,
        );
        canvas.restore();
      }
    }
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
    final energy = finalPair ? 1.0 : (streak / 20).clamp(0.0, 1.0);
    final gravity = Offset(0, (6.4 + 3.4 * energy) * t * t);
    final flight = t * (1.55 - .55 * t);
    for (final chip in debris.chips) {
      final fade = ((chip.life - t) / .32).clamp(0.0, 1.0);
      if (fade <= 0) continue;
      final angle = chip.roll * t;
      final roll = cos(angle);
      final scale = (1.13 - .29 * t) * sqrt(fade);
      final pos =
          chip.center +
          chip.velocity * flight +
          gravity +
          Offset(chip.velocity.dx.sign * energy * 1.55 * t, 0);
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
        paint..color = material.edge.withValues(alpha: fade),
      );
      canvas.restore();

      // Turning pieces expose a light cut surface behind the carved face.
      final surface = Color.lerp(
        material.cut,
        material.highlight,
        .5 + .5 * sin(angle),
      )!;
      canvas.drawPath(
        chip.shape,
        paint..color = surface.withValues(alpha: fade),
      );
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
      // Light catches the turning facets briefly as they face the viewer.
      final glint = pow(max(0.0, sin(angle * 2)), 10).toDouble();
      if (glint > .04) {
        canvas.drawPath(
          chip.shape,
          paint..color = material.rim.withValues(alpha: .72 * fade * glint),
        );
      }
      canvas.drawPath(
        chip.shape,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = .019
          ..color = material.rim.withValues(
            alpha: fade * (.8 + .2 * sin(angle)),
          ),
      );
      canvas.restore();
    }

    paint.style = PaintingStyle.fill;
    for (final (i, fleck) in debris.flecks.indexed) {
      final fade = ((1 - t - fleck.size * 3) * 2.4).clamp(0.0, 1.0);
      if (fade <= 0) continue;
      final pos =
          (fleck.velocity * flight + gravity) * w +
          Offset(fleck.velocity.dx.sign * energy * 72 * t, 0);
      final radius = w * fleck.size;
      if (i % 4 == 0) {
        final pulse = .5 + .5 * sin(19 * t + fleck.phase * 2);
        final r = radius * (1.4 + (3.6 + energy * 2) * pulse);
        paint.color = material.rim.withValues(alpha: fade * pulse);
        canvas.drawOval(
          Rect.fromCenter(center: pos, width: r * 2, height: r * .35),
          paint,
        );
        canvas.drawOval(
          Rect.fromCenter(center: pos, width: r * .35, height: r * 2),
          paint,
        );
        canvas.drawCircle(
          pos,
          r * .28,
          paint..color = Colors.white.withValues(alpha: fade),
        );
      } else if (i % 3 == 0) {
        final delta = Offset.fromDirection(fleck.phase + 9 * t, radius * 2.4);
        canvas.drawLine(
          pos - delta,
          pos + delta,
          paint
            ..strokeWidth = radius
            ..color = material.streak.withValues(alpha: fade),
        );
      } else {
        canvas.drawCircle(
          pos,
          radius,
          paint..color = material.dust.withValues(alpha: fade),
        );
      }
    }

    if (t < .32) {
      final u = t / .32;
      final r = w * (.8 + .68 * u);
      final bounds = Rect.fromCircle(center: Offset.zero, radius: r);
      canvas.drawCircle(
        Offset.zero,
        w * (.25 + u * 1.35),
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * .055 * (1 - u)
          ..color = material.rim.withValues(alpha: .85 * (1 - u)),
      );
      paint.style = PaintingStyle.fill;
      canvas.drawCircle(
        Offset.zero,
        r,
        paint
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 1 - u),
              material.glow.withValues(alpha: .92 * (1 - u)),
              material.halo.withAlpha(0),
            ],
            stops: const [0, .48, 1],
          ).createShader(bounds),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ImpactPainter old) =>
      old.streak != streak ||
      old.finalPair != finalPair ||
      old.style != style ||
      old.clock != clock ||
      old.center != center ||
      old.tileSize != tileSize ||
      old.texture != texture ||
      old.debris != debris;
}
