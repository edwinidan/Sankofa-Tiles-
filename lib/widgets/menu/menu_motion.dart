import 'package:flutter/material.dart';
import '../../core/theme/game_menu_theme.dart';

// Wait for the opening overlay to release TickerMode before starting the
// entrances. Starting the tween underneath it would skip straight to the end.
class GameMenuEntrance extends StatelessWidget {
  const GameMenuEntrance({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final active = TickerMode.valuesOf(context).enabled;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: active ? 1 : 0),
      duration: GameMotion.duration(context, GameMotion.entrance),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class GameMenuTap extends Notification {
  const GameMenuTap();
}

class GamePressable extends StatefulWidget {
  const GamePressable({super.key, required this.child, required this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  State<GamePressable> createState() => _GamePressableState();
}

class _GamePressableState extends State<GamePressable> {
  bool _down = false;
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final travel = reduced || widget.onTap == null
        ? 0.0
        : _down
        ? 1.0
        : _hover
        ? -.35
        : 0.0;
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          enableFeedback: false,
          onTap: widget.onTap == null
              ? null
              : () {
                  const GameMenuTap().dispatch(context);
                  widget.onTap!();
                },
          onHighlightChanged: (v) => setState(() => _down = v),
          onHover: (v) => setState(() => _hover = v),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: travel),
            duration: reduced
                ? Duration.zero
                : (_down ? GameMotion.press : GameMotion.release),
            curve: _down ? Curves.easeOut : Curves.easeOutBack,
            builder: (context, t, child) => Transform.translate(
              offset: Offset(0, 3 * t),
              child: Transform.scale(scale: 1 - .065 * t, child: child),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
