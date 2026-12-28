import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/game_skin.dart';
import '../../../core/scoring/level_scoring.dart';
import '../../../models/game_state.dart';
import '../../../models/tile_model.dart';
import '../../../providers/game_provider.dart';
import 'board_widget.dart' show ScorePopOverlay;
import 'tile_widget.dart';
import 'wood_impact.dart';
import '../../../providers/settings_provider.dart';

const _slotSize = Size(42, 50);
const _slotCenters = [42.0, 86.0, 130.0, 174.0];

class TileTray extends StatelessWidget {
  const TileTray(this.game, {super.key, this.landed, this.streak = 0});
  final int streak;
  final TrayFlight? landed;
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final color = streak >= 10
        ? const Color(0xff6effee)
        : const Color(0xffffd441);
    final tray = SizedBox(
      width: 216,
      height: 72,
      child: Stack(
        children: [
          Positioned.fill(
            top: 5,
            bottom: 5,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    skin.disc[1],
                    skin.disc[2],
                    skin.panel,
                    skin.disc[3],
                  ],
                  stops: const [0, .08, .9, 1],
                ),
                boxShadow: [
                  if (streak >= 3)
                    BoxShadow(
                      color: color.withValues(alpha: .72),
                      blurRadius: streak >= 10 ? 19 : 10,
                      spreadRadius: 1,
                    ),
                  BoxShadow(
                    color: skin.dark,
                    offset: const Offset(0, 3),
                    blurRadius: 1,
                  ),
                ],
              ),
            ),
          ),
          Positioned.fill(
            left: 16,
            right: 16,
            top: 8,
            bottom: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: skin.middle,
                borderRadius: BorderRadius.circular(9),
                boxShadow: [
                  BoxShadow(color: skin.disc[1], offset: const Offset(0, 1.5)),
                ],
              ),
            ),
          ),
          for (final x in _slotCenters)
            Positioned(
              left: x - _slotSize.width / 2,
              top: 11,
              width: _slotSize.width,
              height: _slotSize.height,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      skin.dark,
                      Color.lerp(skin.middle, skin.border, .6)!,
                      Color.lerp(skin.middle, skin.border, .4)!,
                    ],
                    stops: const [0, .12, 1],
                  ),
                  border:
                      landed == null &&
                          game.tray.length == GameState.trayCapacity - 1 &&
                          x == _slotCenters.last
                      ? Border.all(color: const Color(0xffffac60), width: 1.5)
                      : null,
                ),
              ),
            ),
          for (var i = 0; i < game.tray.length; i++)
            if (i != landed?.slot)
              Positioned(
                key: ValueKey(game.tray[i].uid),
                left: _slotCenters[i] - _slotSize.width / 2,
                top: 11,
                child: _TrayFace(game.tray[i]),
              ),
        ],
      ),
    );
    // Keep the same render box while an incoming tile targets the tray.
    final multiplier = (pairScore + comboBonusForStreak(streak)) / pairScore;
    return Semantics(
      label: streak > 0
          ? '$streak consecutive pairs, $multiplier times points'
          : null,
      child: tray,
    );
  }
}

class _TrayFace extends StatelessWidget {
  const _TrayFace(this.tile);
  final TileModel tile;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SizedBox.fromSize(
      size: _slotSize,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        // Fill the recess without showing the transparent margin of the tile art.
        child: OverflowBox(
          minWidth: 48,
          maxWidth: 48,
          minHeight: 58,
          maxHeight: 58,
          child: TileWidget(
            tile: tile,
            width: 48,
            height: 58,
            showSuitCode: false,
            forceHideName: true,
            isAvailable: true,
          ),
        ),
      ),
    ),
  );
}

class TrayStrike extends ConsumerWidget {
  const TrayStrike({
    super.key,
    required this.flight,
    required this.rack,
    required this.landed,
    required this.onLanding,
    required this.onArrival,
    required this.onFinished,
  });
  final TrayFlight flight;
  final GlobalKey rack;
  final bool landed;
  final VoidCallback onLanding, onArrival, onFinished;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(settingsProvider.select((s) => s.tileStyle));
    final box = rack.currentContext!.findRenderObject() as RenderBox;
    Offset slotCenter(int index) =>
        box.localToGlobal(Offset(_slotCenters[index], 36));
    final destination = slotCenter(flight.landingSlot);
    final partner = slotCenter(flight.slot);
    final center = Offset.lerp(partner, destination, .5)!;

    // Keep the windup below the status bar now that the rack is at the top.
    final clearance = (center.dy - MediaQuery.paddingOf(context).top - 28)
        .clamp(0.0, 30.0);
    final lift = flight.landingSlot - flight.slot > 1 ? -clearance : -5.0;
    final impact = center + Offset(0, lift);
    if (!landed) {
      const duration = PendingMatchAnimation.impact;
      return IgnorePointer(
        child: TweenAnimationBuilder<double>(
          key: const ValueKey('tray-pickup'),
          tween: Tween(begin: 0, end: 1),
          duration: duration,
          onEnd: flight.matches ? onLanding : onArrival,
          child: _TrayFace(flight.tile),
          builder: (_, progress, child) {
            final t = Curves.easeOutCubic.transform(progress);
            final size = Size.lerp(_slotSize * 1.16, _slotSize, t)!;
            final artwork = FittedBox(fit: BoxFit.fill, child: child);
            return Stack(
              children: [
                Positioned.fromRect(
                  rect: Rect.fromCenter(
                    center: destination,
                    width: 46,
                    height: 54,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: const Color(0xffbcffef),
                        width: 2,
                      ),
                      boxShadow: const [
                        BoxShadow(color: Color(0xaf1effc3), blurRadius: 11),
                      ],
                    ),
                  ),
                ),
                if (t < .99)
                  CustomPaint(
                    size: Size.infinite,
                    painter: _FlightTrail(flight.origin, destination, t),
                  ),
                Positioned.fromRect(
                  rect: Rect.fromCenter(
                    center: Offset.lerp(flight.origin, destination, t)!,
                    width: size.width,
                    height: size.height,
                  ),
                  child: artwork,
                ),
              ],
            );
          },
        ),
      );
    }
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: PendingMatchAnimation.impact,
            onEnd: onArrival,
            builder: (_, t, child) {
              if (t >= 1) return const SizedBox.shrink();
              // Both faces settle in their own slots before winding up.
              final phase = ((t - .38) / .62).clamp(0.0, 1.0);
              final windup = Curves.easeOut.transform(
                (phase / .36).clamp(0.0, 1.0),
              );
              final rush = Curves.easeInQuad.transform(
                ((phase - .36) / .64).clamp(0.0, 1.0),
              );
              Widget face(TileModel tile, Offset start, double direction) {
                final from = start + Offset(6 * direction, lift) * windup;
                final to = center + Offset(10 * direction, lift);
                return Positioned.fromRect(
                  rect: Rect.fromCenter(
                    center: Offset.lerp(from, to, rush)!,
                    width: _slotSize.width,
                    height: _slotSize.height,
                  ),
                  child: Transform.scale(
                    scale: 1 + .1 * windup,
                    child: _TrayFace(tile),
                  ),
                );
              }

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  face(flight.before[flight.slot], partner, -1),
                  face(flight.tile, destination, 1),
                ],
              );
            },
          ),
          WoodImpact(
            streak: flight.streak,
            center: impact,
            tileSize: const Size(48, 64),
            assetPath: style.face(flight.tile.def),
            seed: flight.tile.uid.hashCode,
            style: style,
            finalPair: flight.finalPair,
          ),
          ScorePopOverlay(
            points: flight.points,
            x: impact.dx - _slotSize.width / 2,
            y: impact.dy - _slotSize.height / 2,
            tileW: _slotSize.width,
            tileH: _slotSize.height,
            startDelay: PendingMatchAnimation.impact,
          ),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: flight.finalPair
                ? const Duration(milliseconds: 1540)
                : PendingMatchAnimation.lifetime,
            onEnd: onFinished,
            builder: (_, t, child) {
              final ms =
                  t *
                      (flight.finalPair
                          ? 1540
                          : PendingMatchAnimation.lifetime.inMilliseconds) -
                  PendingMatchAnimation.impact.inMilliseconds;
              if (ms < 0 || ms > 170) return const SizedBox.shrink();
              final fade = 1 - ms / 170;
              return Stack(
                children: [
                  Positioned.fromRect(
                    rect: Rect.fromCenter(
                      center: slotCenter(0) + const Offset(66, 0),
                      width: 216,
                      height: 64,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(
                            0xfffff9bc,
                          ).withValues(alpha: fade),
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xffffce36,
                            ).withValues(alpha: .7 * fade),
                            blurRadius: 18,
                            spreadRadius: 3,
                            blurStyle: BlurStyle.outer,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.topLeft,
                    child: Transform.translate(
                      offset: impact - const Offset(55, 55),
                      child: Opacity(
                        opacity: fade,
                        child: Transform.scale(scale: 1.6 - fade, child: child),
                      ),
                    ),
                  ),
                ],
              );
            },
            child: const DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Colors.white, Color(0xffffce57), Color(0x00ff9900)],
                ),
              ),
              child: SizedBox.square(dimension: 110),
            ),
          ),
        ],
      ),
    );
  }
}

class TrayControls extends ConsumerWidget {
  const TrayControls({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final game = ref.watch(gameProvider);
    final notifier = ref.read(gameProvider.notifier);
    final active = game.status == GameStatus.playing;
    return SafeArea(
      top: false,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white54,
              ),
              onPressed: active && game.canUndo ? notifier.undoLastMatch : null,
              icon: const Icon(Icons.undo),
              label: Text(game.freeUndosRemaining > 0 ? 'Undo' : 'Undo used'),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: !active
                  ? null
                  : () {
                      if (!notifier.useHint()) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'No immediate pair. Use Undo or restart from the menu.',
                            ),
                          ),
                        );
                      }
                    },
              icon: const Icon(Icons.lightbulb_outline),
              label: const Text('Hint'),
            ),
          ),
        ],
      ),
    );
  }
}

class _FlightTrail extends CustomPainter {
  const _FlightTrail(this.from, this.to, this.t);
  final Offset from, to;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final tail = Offset.lerp(from, to, (t - .24).clamp(0.0, 1.0))!;
    final head = Offset.lerp(from, to, t)!;
    if ((head - tail).distance < 8) return;
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..shader = const LinearGradient(
        colors: [Color(0x00ffe469), Color(0xbbfff9ba)],
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
      ).createShader(Rect.fromPoints(head, tail));
    for (final dx in [-10.0, 10.0]) {
      canvas.drawLine(
        tail.translate(dx, 0),
        head.translate(dx, 0),
        paint..strokeWidth = 2,
      );
    }
    canvas.drawLine(tail, head, paint..strokeWidth = 7);
  }

  @override
  bool shouldRepaint(_FlightTrail old) =>
      old.t != t || from != old.from || to != old.to;
}
