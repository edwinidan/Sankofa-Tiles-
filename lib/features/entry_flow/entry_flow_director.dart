import 'dart:async';

import 'package:flutter/material.dart';

import 'arch_scene.dart';
import '../../core/utils/analytics_service.dart';
import '../../core/theme/game_skin.dart';
import '../../core/utils/storage_service.dart';

class EntryFlowDirector extends StatefulWidget {
  const EntryFlowDirector({
    super.key,
    this.onReady,
    required this.storage,
    required this.child,
  });
  final VoidCallback? onReady;
  final StorageService storage;
  final Widget child;

  @override
  State<EntryFlowDirector> createState() => _EntryFlowDirectorState();
}

class _EntryFlowDirectorState extends State<EntryFlowDirector> {
  late bool _showOverlay;

  @override
  void initState() {
    super.initState();
    _showOverlay = widget.storage.isAnimatedOpeningEnabled();
    if (!_showOverlay) _notifyReady();
  }

  void _notifyReady() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) widget.onReady?.call();
  });

  void _finish() {
    if (!mounted) return;
    setState(() => _showOverlay = false);
    _notifyReady();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      // The destination is deliberately built behind the entry overlay so
      // it is ready as soon as the opening finishes. Keep it inert while
      // covered: otherwise repeating route animations continue ticking and
      // hidden controls can receive accessibility or pointer interaction.
      TickerMode(
        key: const ValueKey('entry-flow-destination'),
        enabled: !_showOverlay,
        child: IgnorePointer(
          ignoring: _showOverlay,
          child: ExcludeSemantics(excluding: _showOverlay, child: widget.child),
        ),
      ),
      if (_showOverlay)
        KeyedSubtree(
          key: const ValueKey('entry-flow-overlay'),
          child: _ArchOpening(storage: widget.storage, onFinished: _finish),
        ),
    ],
  );
}

class _ArchOpening extends StatefulWidget {
  const _ArchOpening({required this.storage, required this.onFinished});
  final StorageService storage;
  final VoidCallback onFinished;

  @override
  State<_ArchOpening> createState() => _ArchOpeningState();
}

class _ArchOpeningState extends State<_ArchOpening>
    with SingleTickerProviderStateMixin {
  late final _timeline = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );
  bool _started = false;
  bool _finished = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.storage.hasCompletedEntryDiscovery()) {
      AnalyticsService.logEntryFlowShown('returning');
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _timeline.duration = const Duration(milliseconds: 400);
    }
    _timeline.forward().then((_) => _finish(false));
  }

  void _finish(bool tapped) {
    if (!mounted || _finished) return;
    _finished = true;
    if (widget.storage.hasCompletedEntryDiscovery()) {
      final immediate = tapped && _timeline.value < .09;
      unawaited(
        widget.storage.recordReturningSplashCompletion(immediate: immediate),
      );
      AnalyticsService.logEntryReturningSplashCompleted(
        skipped: tapped,
        immediate: immediate,
      );
    }
    widget.onFinished();
  }

  @override
  void dispose() {
    _timeline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Adinkra Tiles. Skip opening',
    button: true,
    child: GestureDetector(
      onTap: () => _finish(true),
      behavior: HitTestBehavior.opaque,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-.35, -.45),
            radius: 1.35,
            colors: [context.skin.panel,context.skin.middle],
          ),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final size = box.biggest;
            final unit = size.width.clamp(0.0, size.height * .6);
            final reduced = MediaQuery.disableAnimationsOf(context);
            return AnimatedBuilder(
              animation: _timeline,
              child: const ArchScene(),
              builder: (context, scene) {
                final t = reduced ? 0.0 : _timeline.value;
                final logo = 1 - const Interval(.18, .25).transform(t);
                final reveal = const Interval(.245, .34).transform(t);
                // First approach the picture, then let the nearer rim
                // accelerate past the viewport as the landscape settles.
                final approach = const Interval(
                  .55,
                  .77,
                  curve: Cubic(.42, 0, .76, .62),
                ).transform(t);
                final pass = const Interval(
                  .77,
                  1,
                  curve: Cubic(.35, .16, .76, .8),
                ).transform(t);
                final initialWidth = unit * .74;
                final screenWidth = size.width * 1.5;
                final frameWidth =
                    initialWidth +
                    (screenWidth - initialWidth) * approach +
                    (size.longestSide * 2.1 - screenWidth) * pass;
                final frame = Rect.fromCenter(
                  center: Offset(
                    size.width / 2,
                    size.height * (.39 + .11 * approach),
                  ),
                  width: frameWidth,
                  height: frameWidth * 4 / 3,
                );
                // Overlap the recessed lip by a few pixels on all sides.
                final oval = Rect.fromCenter(
                  center:
                      frame.center +
                      Offset(-frame.width * .005, frame.height * .008),
                  width: frame.width * .68,
                  height: frame.height * .72,
                );
                // Keep a small overlap under the lip, including its slight left offset.
                final ratio = (frame.width * .69 / size.width).clamp(.51, 1.0);
                final scale = ratio < .65
                    ? ratio
                    : .65 +
                          .35 *
                              Curves.easeOutSine.transform(
                                ((ratio - .65) / .35).clamp(0.0, 1.0),
                              );
                final picture = Rect.fromLTWH(
                  size.width * .5 * (1 - scale),
                  size.height * .39 * (1 - scale),
                  size.width * scale,
                  size.height * scale,
                ).expandToInclude(oval.intersect(Offset.zero & size));
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(
                      child: Opacity(
                        opacity: logo,
                        child: Image.asset(
                          'assets/menu/adinkra_tiles_logo.png',
                          key: const ValueKey('entry-opening-wordmark'),
                          width: unit * .54,
                        ),
                      ),
                    ),
                    Opacity(
                      opacity: reveal,
                      child: Stack(
                        key: const ValueKey('arch-frame'),
                        children: [
                          Positioned.fromRect(
                            rect: frame,
                            child: const FractionallySizedBox(
                              widthFactor: .93,
                              heightFactor: .87,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.all(
                                    Radius.elliptical(900, 1100),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black54,
                                      blurRadius: 16,
                                      offset: Offset(1, 13),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned.fromRect(
                            rect: oval,
                            child: ClipOval(
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Positioned.fromRect(
                                    rect: picture.shift(-oval.topLeft),
                                    child: scene!,
                                  ),
                                  const DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: RadialGradient(
                                        transform: _OvalShading(),
                                        colors: [
                                          Colors.transparent,
                                          Color(0x330d1221),
                                          Color(0x990d1221),
                                        ],
                                        stops: [.77, .91, 1],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Positioned.fromRect(
                            rect: frame,
                            child: Image.asset(
                              'assets/menu/arch_frame.webp',
                              fit: BoxFit.fill,
                              excludeFromSemantics: true,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                          Positioned(
                            bottom: size.height * .065,
                            left: size.width * .14,
                            right: size.width * .14,
                            child: Opacity(
                              opacity:
                                  1 - const Interval(.55, .66).transform(t),
                              child: _LoadingRail(
                                progress: const Interval(
                                  .245,
                                  .55,
                                ).transform(t),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    ),
  );
}

// A soft shadow just inside the gold lip follows its elliptical opening.
class _OvalShading extends GradientTransform {
  const _OvalShading();
  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.identity()
        ..translateByDouble(0.0, bounds.center.dy, 0.0, 1.0)
        ..scaleByDouble(1.0, bounds.height / bounds.width, 1.0, 1.0)
        ..translateByDouble(0.0, -bounds.center.dy, 0.0, 1.0);
}

class _LoadingRail extends StatelessWidget {
  const _LoadingRail({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) => Container(
    height: 16,
    padding: const EdgeInsets.all(2.5),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xfffffaaf),
          Color(0xffffad0a),
          Color(0xffad5304),
          Color(0xffffcb32),
        ],
      ),
      boxShadow: const [
        BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 2)),
      ],
    ),
    child: Container(
      padding: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        color: context.skin.dark,
        borderRadius: BorderRadius.circular(10),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: progress,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: context.skin.surface,
          ),
        ),
      ),
    ),
  );
}
