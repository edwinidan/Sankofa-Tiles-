import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/game_skin.dart';

/// The rim uses the same cached artwork as the face. No pixel readback or
/// assumed PNG padding, even when a heritage portrait has different margins.
class TileSelectionLight extends StatefulWidget {
  const TileSelectionLight({
    super.key,
    required this.assetPath,
    required this.child,
    required this.reduced,
    this.outline,
  });

  final String? assetPath;
  final Widget child;
  final bool reduced;
  final Color? outline;

  @override
  State<TileSelectionLight> createState() => _TileSelectionLightState();
}

class _TileSelectionLightState extends State<TileSelectionLight> {
  ImageStream? _stream;
  ImageInfo? _texture;
  late final _listener = ImageStreamListener((info, synchronous) {
    _texture?.dispose();
    _texture = info;
    if (!synchronous) setState(() {});
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(TileSelectionLight oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetPath != widget.assetPath) _resolve();
  }

  void _resolve() {
    final path = widget.assetPath;
    final next = path == null
        ? null
        : AssetImage(path).resolve(createLocalImageConfiguration(context));
    if (next?.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _texture?.dispose();
    _texture = null;
    _stream = next;
    _stream?.addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _texture?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.outline ??
        (context.skin == GameSkin.green
            ? const Color(0xff74ff48)
            : const Color(0xff41daff));
    // Keep the tutorial outline visible even while the texture is loading.
    final face = widget.outline == null
        ? widget.child
        : DecoratedBox(
            key: const ValueKey('tile-selection-outline'),
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: color, width: 3),
            ),
            child: widget.child,
          );
    final image = _texture?.image;
    if (image == null && widget.assetPath != null) return face;
    return TweenAnimationBuilder<double>(
      duration: widget.reduced
          ? Duration.zero
          : const Duration(milliseconds: 1450),
      tween: Tween(begin: 0, end: 1),
      builder: (context, t, face) {
        final phase = widget.reduced ? 1.0 : t;
        return CustomPaint(
          painter: _TileLightPainter(image, color, phase, behind: true),
          foregroundPainter: _TileLightPainter(
            image,
            color,
            phase,
            behind: false,
          ),
          child: face,
        );
      },
      child: face,
    );
  }
}

class _TileLightPainter extends CustomPainter {
  const _TileLightPainter(
    this.image,
    this.color,
    this.t, {
    required this.behind,
  });
  final ui.Image? image;
  final Color color;
  final double t;
  final bool behind;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final texture = image;
    final unit = (size.width / 64).clamp(.65, 1.5);
    final pulse = sin(t * pi * 3).abs() * (1 - t);
    void mask(
      Rect dest,
      Color tint, {
      double blur = 0,
      BlendMode mode = BlendMode.srcOver,
    }) {
      final brush = Paint()..blendMode = mode;
      if (blur > 0) {
        brush.imageFilter = ui.ImageFilter.blur(
          sigmaX: blur,
          sigmaY: blur,
          tileMode: TileMode.decal,
        );
      }
      if (texture == null) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(dest, const Radius.circular(4)),
          brush..color = tint,
        );
      } else {
        brush.colorFilter = ColorFilter.mode(tint, BlendMode.srcIn);
        canvas.drawImageRect(
          texture,
          Rect.fromLTWH(
            0,
            0,
            texture.width.toDouble(),
            texture.height.toDouble(),
          ),
          dest,
          brush,
        );
      }
    }

    if (behind) {
      mask(box.shift(Offset(0, 5 * unit)), Colors.black87, blur: 3 * unit);
      mask(
        box,
        color.withValues(alpha: .74 + .24 * pulse),
        blur: (3.3 + 1.3 * pulse) * unit,
      );
      return;
    }

    // Subtract a soft inset silhouette, biased toward the light source.
    // This leaves more illuminated wood on the bottom and right bevels.
    canvas.saveLayer(box, Paint());
    mask(box, color.withValues(alpha: .92));
    mask(
      box.deflate(3 * unit).shift(const Offset(-1.2, -1.4) * unit),
      Colors.white,
      blur: 1.45 * unit,
      mode: BlendMode.dstOut,
    );
    canvas.restore();

    if (t >= .92) return;
    canvas.saveLayer(box, Paint());
    final paint = Paint();
    final sweep = ((t - .04) / .36).clamp(0.0, 1.0);
    if (sweep > 0 && sweep < 1) {
      final x = size.width * (sweep * 2 - .5);
      canvas.drawRect(
        box,
        paint
          ..shader =
              const LinearGradient(
                begin: Alignment(-.8, -.2),
                end: Alignment(.8, .2),
                colors: [
                  Colors.transparent,
                  Colors.white38,
                  Colors.white10,
                  Colors.transparent,
                ],
                stops: [0, .46, .58, 1],
              ).createShader(
                Rect.fromCenter(
                  center: Offset(x, size.height / 2),
                  width: size.width * .62,
                  height: size.height,
                ),
              ),
      );
    }
    paint.shader = null;
    for (final (x, y, start) in const [
      (.14, .17, .04),
      (.84, .35, .16),
      (.66, .9, .32),
      (.15, .68, .57),
    ]) {
      final strength = sin(pi * ((t - start) / .32).clamp(0.0, 1.0));
      if (strength < .01) continue;
      final radius = min(5.5, size.width * .11) * strength;
      canvas.save();
      canvas.translate(size.width * x, size.height * y);
      canvas.rotate(t * .9);
      canvas.drawPath(
        Path()
          ..moveTo(0, -radius * 1.3)
          ..lineTo(radius * .23, -radius * .2)
          ..lineTo(radius, 0)
          ..lineTo(radius * .23, radius * .2)
          ..lineTo(0, radius * 1.3)
          ..lineTo(-radius * .23, radius * .2)
          ..lineTo(-radius, 0)
          ..lineTo(-radius * .23, -radius * .2)
          ..close(),
        paint..color = const Color(0xfffffbd1),
      );
      canvas.restore();
    }

    mask(box, Colors.white, mode: BlendMode.dstIn);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TileLightPainter old) =>
      old.t != t ||
      old.color != color ||
      old.image != image ||
      old.behind != behind;
}
