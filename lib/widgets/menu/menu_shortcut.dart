import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/game_menu_theme.dart';
import 'menu_motion.dart';

class GameShortcut extends StatelessWidget {
  const GameShortcut({
    super.key,
    required this.label,
    required this.artwork,
    required this.order,
    required this.color,
    required this.size,
    required this.onPressed,
  });
  final String label;
  final Widget artwork;
  final int order;
  final Color color;
  final double size;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final active = TickerMode.valuesOf(context).enabled;
    final delay = (order % 3) * .14;
    return GamePressable(
      onTap: onPressed,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            Positioned(
              bottom: 12,
              width: size * .77,
              height: size * .48,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black54,
                      blurRadius: 7,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: size * .19,
              width: size * .95,
              height: size * .84,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: active ? 1 : 0),
                duration: GameMotion.duration(context, GameMotion.shortcut),
                builder: (context, t, child) {
                  final rise = Interval(
                    delay,
                    delay + .66,
                    curve: Curves.easeOutBack,
                  ).transform(t);
                  return Transform.rotate(
                    angle: (1 - rise) * .23,
                    alignment: Alignment.bottomCenter,
                    child: Transform.scale(
                      scale: .6 + .4 * rise,
                      alignment: Alignment.bottomCenter,
                      child: child,
                    ),
                  );
                },
                child: _IdleLift(
                  order: order,
                  child: ColorFiltered(
                    colorFilter: GameArtworkFilter.soft,
                    child: artwork,
                  ),
                ),
              ),
            ),
            Container(
              height: size * .30,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: GameMenuTheme.lightGold, width: 1.4),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.lerp(color, Colors.white, .36)!,
                    color,
                    Color.lerp(color, const Color(0xff32265e), .55)!,
                  ],
                  stops: const [0, .32, 1],
                ),
                boxShadow: const [
                  BoxShadow(color: Color(0xff93624f), offset: Offset(0, 1.5)),
                  BoxShadow(
                    color: Colors.black38,
                    blurRadius: 4,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: GameMenuTheme.badge),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Only one object stirs at a time. Sleep between lifts so an idle menu
// doesn't continuously schedule frames or animate a covered route.
class _IdleLift extends StatefulWidget {
  const _IdleLift({required this.order, required this.child});
  final int order;
  final Widget child;
  @override
  State<_IdleLift> createState() => _IdleLiftState();
}

class _IdleLiftState extends State<_IdleLift>
    with SingleTickerProviderStateMixin {
  late final _lift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 920),
  );
  Timer? _timer;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled ||
        MediaQuery.disableAnimationsOf(context)) {
      _timer?.cancel();
      _timer = null;
      _lift.reset();
      return;
    }
    _timer ??= Timer(Duration(seconds: 4 + 4 * widget.order), _animate);
  }

  void _animate() {
    _lift.forward(from: 0);
    _timer = Timer(const Duration(seconds: 12), _animate);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _lift,
    child: widget.child,
    builder: (context, child) {
      final phase = _lift.value * math.pi;
      final lift = math.pow(math.sin(phase), 2).toDouble();
      return Transform.translate(
        offset: Offset(0, -3.5 * lift),
        child: Transform.rotate(
          angle: .10 * lift * math.sin(phase * 2),
          alignment: Alignment.bottomCenter,
          child: child,
        ),
      );
    },
  );
}
