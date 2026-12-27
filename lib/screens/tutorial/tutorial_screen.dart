import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_text_styles.dart';
import '../../core/theme/game_menu_theme.dart';
import '../../core/theme/game_skin.dart';
import '../../core/theme/sankofa_game_theme.dart';
import '../../core/utils/analytics_service.dart';
import '../../core/utils/haptic_service.dart';
import '../../models/tile_model.dart';
import '../../providers/game_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/menu/menu_buttons.dart';
import '../../widgets/menu/menu_motion.dart';
import '../../widgets/sankofa_background.dart';
import '../game/widgets/tile_widget.dart';
import 'tutorial_controller.dart';
import '../game/widgets/tile_tray.dart';

class TutorialScreen extends ConsumerStatefulWidget {
  const TutorialScreen({super.key, this.replay = false});
  final bool replay;
  @override
  ConsumerState<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends ConsumerState<TutorialScreen> {
  final _controller = TutorialController();
  final _rack = GlobalKey();
  TrayFlight? _flight;
  bool _dealt = false;
  bool _landed = false, _arrived = false, _leaving = false;

  @override
  void initState() {
    super.initState();
    AnalyticsService.logTutorialStarted(replay: widget.replay);
  }

  Future<void> _finish({required bool skipped}) async {
    if (_leaving) return;
    _leaving = true;
    if (!widget.replay) {
      await ref.read(storageServiceProvider).setTutorialComplete();
      if (!mounted) return;
    }
    if (skipped) {
      AnalyticsService.logTutorialSkipped(
        _controller.lessonNumber,
        widget.replay,
      );
    } else {
      AnalyticsService.logTutorialCompleted(widget.replay);
    }
    if (widget.replay && context.canPop()) {
      context.pop();
    } else {
      unawaited(ref.read(audioServiceProvider).stopGameAudio());
      context.go(skipped || widget.replay ? '/' : '/game/1');
    }
  }

  void _tap(TileModel tile, Offset origin) {
    if (_flight != null || _leaving) return;
    final before = _controller.game;
    if (!_controller.collect(tile.uid)) return;
    final after = _controller.game;
    final slot = before.tray.indexWhere((t) => t.def.id == tile.def.id);
    HapticService.tilePress(ref.read(settingsProvider).hapticIntensity);
    ref.read(audioServiceProvider).playTileTap();
    setState(() {
      _flight = TrayFlight(
        tile,
        origin,
        slot < 0 ? before.tray.length : slot,
        before.tray,
        _controller.cleared,
        after.score - before.score,
      );
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _arrive();
      if (_flight != null) _finishFlight();
    }
  }

  void _arrive() {
    if (_arrived || _flight == null) return;
    if (!_flight!.matches) {
      _finishFlight();
      return;
    }
    setState(() => _arrived = true);
    ref.read(audioServiceProvider).playMatch();
    HapticService.sequence(ref.read(settingsProvider).hapticIntensity, [0, 80]);
  }

  void _finishFlight() {
    setState(() {
      _flight = null;
      _landed = _arrived = false;
      final game = _controller.game;
      if (game.moves == 2 || game.hasWon) {
        AnalyticsService.logTutorialStepCompleted(
          game.hasWon ? 2 : 1,
          widget.replay,
        );
      }
      if (game.hasWon) ref.read(audioServiceProvider).playWin();
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final game = _controller.game;
    final flight = _flight;
    final (text, emphasis) = _controller.instruction;
    return Scaffold(
      backgroundColor: context.skin.dark,
      body: Stack(
        fit: StackFit.expand,
        children: [
          SankofaBackground(
            child: SafeArea(
              child: _controller.cleared && flight == null
                  ? _TutorialCompletion(
                      replay: widget.replay,
                      score: game.score,
                      pairs: game.tiles.length ~/ 2,
                      onPlay: () => _finish(skipped: false),
                    )
                  : Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'LEVEL 0',
                                  style: AppTextStyles.archiveLabelSmall
                                      .copyWith(
                                        color: SankofaGameTheme.antiqueGold,
                                      ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => _finish(skipped: true),
                                child: Text(
                                  'Skip',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: SankofaGameTheme.parchmentLight,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        TileTray(
                          flight != null && !_arrived
                              ? game.copyWith(tray: flight.before)
                              : game,
                          key: _rack,
                          landed: _landed && !_arrived ? flight : null,
                        ),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: _InstructionBanner(
                              text: text,
                              emphasis: emphasis,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: TutorialBoard(
                              controller: _controller,
                              dealt: reduced || _dealt,
                              onDealt: () => setState(() => _dealt = true),
                              reducedMotion: reduced,
                              busy: flight != null,
                              onTapTile: _tap,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          if (flight != null)
            TrayStrike(
              key: ValueKey(flight.tile.uid),
              flight: flight,
              rack: _rack,
              landed: _landed,
              onLanding: () => setState(() => _landed = true),
              onArrival: _arrive,
              onFinished: _finishFlight,
            ),
        ],
      ),
    );
  }
}

class _InstructionBanner extends StatelessWidget {
  const _InstructionBanner({required this.text, required this.emphasis});
  final String text, emphasis;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    header: true,
    label: text,
    excludeSemantics: true,
    child: AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 260),
      child: Container(
        key: ValueKey(text),
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 66),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              SankofaGameTheme.parchmentLight,
              SankofaGameTheme.parchmentDark,
            ],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: SankofaGameTheme.antiqueGold, width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Colors.black38,
              blurRadius: 12,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: text.split(emphasis).first),
              TextSpan(
                text: emphasis,
                style: const TextStyle(
                  color: Color(0xff943608),
                  fontWeight: FontWeight.w900,
                ),
              ),
              TextSpan(text: text.split(emphasis).last),
            ],
          ),
          textAlign: TextAlign.center,
          style: AppTextStyles.archiveTitleLarge.copyWith(
            color: SankofaGameTheme.darkText,
            fontSize: 18,
          ),
        ),
      ),
    ),
  );
}

class TutorialBoard extends StatelessWidget {
  const TutorialBoard({
    super.key,
    required this.controller,
    required this.dealt,
    required this.onDealt,
    required this.reducedMotion,
    required this.busy,
    required this.onTapTile,
  });
  final TutorialController controller;
  final bool reducedMotion, busy, dealt;
  final VoidCallback onDealt;
  final void Function(TileModel, Offset) onTapTile;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final w = min(110.0, min(c.maxWidth / 3.4, c.maxHeight / 3.1));
      final h = w * 1.31;
      final target = controller.target;
      final raised = dealt && !busy ? target : null;
      final tiles = controller.game.tiles.where((t) => !t.isMatched).toList()
        ..sort((a, b) {
          if (a == b) return 0;
          if (a == raised) return 1;
          if (b == raised) return -1;
          return a.layer.compareTo(b.layer);
        });
      Offset position(TileModel t) => Offset(t.col * w / 2, t.row * h / 2);
      return Align(
        alignment: const Alignment(0, -.16),
        child: IgnorePointer(
          ignoring: busy,
          child: SizedBox(
            width: w * 3,
            height: h * 2,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final tile in tiles)
                  Positioned(
                    key: ValueKey(tile.uid),
                    left: position(tile).dx,
                    top: position(tile).dy,
                    width: w,
                    height: h,
                    child: _LayerEntrance(
                      layer: tile.layer,
                      reduced: reducedMotion,
                      child: Builder(
                        builder: (ctx) {
                          final active = !busy && tile == target;
                          return Semantics(
                            button: true,
                            enabled: active && controller.isFree(tile),
                            label:
                                '${tile.def.name}. ${active && controller.isFree(tile)
                                    ? "Tap to move to the tray."
                                    : controller.isFree(tile)
                                    ? "Wait for the hand."
                                    : "Blocked."}',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: !active
                                  ? null
                                  : () {
                                      final box =
                                          ctx.findRenderObject() as RenderBox;
                                      onTapTile(
                                        tile,
                                        box.localToGlobal(
                                          box.size.center(Offset.zero),
                                        ),
                                      );
                                    },
                              child: IgnorePointer(
                                child: TileWidget(
                                  tile: tile,
                                  width: w,
                                  height: h,
                                  isAvailable: controller.isFree(tile),
                                  isIdleHint: tile == raised,
                                  selectionOutline: const Color(0xff74ff48),
                                  forceHideName: true,
                                  showSuitCode: false,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                if (target != null)
                  AnimatedPositioned(
                    duration: reducedMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 260),
                    curve: Curves.easeInOut,
                    left: position(target).dx,
                    top: position(target).dy,
                    width: w,
                    height: h,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: busy ? .25 : 1,
                        duration: reducedMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 120),
                        child: _LayerEntrance(
                          layer: 1,
                          onEnd: dealt ? null : onDealt,
                          reduced: reducedMotion,
                          child: TutorialPointer(reducedMotion: reducedMotion),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _LayerEntrance extends StatelessWidget {
  const _LayerEntrance({
    this.onEnd,
    required this.layer,
    required this.reduced,
    required this.child,
  });
  final VoidCallback? onEnd;
  final int layer;
  final bool reduced;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduced) return child;
    final distance = MediaQuery.sizeOf(context).width;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 780),
      onEnd: onEnd,
      curve: Interval(
        layer * .40,
        .60 + layer * .40,
        curve: Curves.easeOutCubic,
      ),
      builder: (_, t, child) => IgnorePointer(
        ignoring: t < 1,
        child: Transform.translate(
          offset: Offset((t - 1) * distance, 0),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class TutorialPointer extends StatefulWidget {
  const TutorialPointer({super.key, required this.reducedMotion});
  final bool reducedMotion;
  @override
  State<TutorialPointer> createState() => _TutorialPointerState();
}

class _TutorialPointerState extends State<TutorialPointer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (!widget.reducedMotion && !kRunningTests) _animation.repeat();
  }

  @override
  void didUpdateWidget(covariant TutorialPointer old) {
    super.didUpdateWidget(old);
    if (widget.reducedMotion) {
      _animation.stop();
    } else if (!_animation.isAnimating && !kRunningTests) {
      _animation.repeat();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _animation,
      builder: (_, __) {
        final value = widget.reducedMotion ? .35 : _animation.value;
        final pulse = sin(value * pi);
        return Align(
          alignment: const Alignment(.36, .44),
          child: Transform.translate(
            offset: Offset(8, 15 + 8 * (1 - pulse)),
            child: Transform.rotate(
              angle: -.42,
              child: Transform.scale(
                scale: 1 - .12 * pulse,
                child: const Icon(
                  Icons.touch_app_rounded,
                  size: 54,
                  color: Colors.white,
                  shadows: [
                    Shadow(
                      color: Colors.black87,
                      blurRadius: 6,
                      offset: Offset(1, 3),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _TutorialCompletion extends StatelessWidget {
  const _TutorialCompletion({
    required this.onPlay,
    required this.replay,
    required this.score,
    required this.pairs,
  });
  final VoidCallback onPlay;
  final bool replay;
  final int score, pairs;

  Widget _completionStar(double angle) => Transform.rotate(
    angle: angle,
    child: Image.asset(
      'assets/images/level_complete_star.png',
      width: 28,
      excludeFromSemantics: true,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 374),
          child: GameMenuEntrance(
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                gradient: GameMenuTheme.goldEdge,
                borderRadius: BorderRadius.circular(28),
                boxShadow: const [
                  BoxShadow(color: Color(0xff87480c), offset: Offset(0, 3)),
                  BoxShadow(
                    color: Colors.black54,
                    blurRadius: 24,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(25),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [skin.panel, skin.border, skin.middle],
                    stops: const [0, .48, 1],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        _completionStar(-.24),
                        Expanded(
                          child: Semantics(
                            liveRegion: true,
                            header: true,
                            child: Text(
                              'Tutorial Complete',
                              textAlign: TextAlign.center,
                              style: GameMenuTheme.panelTitle.copyWith(
                                fontSize: 23,
                                shadows: [
                                  Shadow(
                                    color: skin.dark,
                                    offset: const Offset(0, 2),
                                    blurRadius: 3,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        _completionStar(.24),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 6,
                      ),
                      decoration: BoxDecoration(
                        color: skin.dark.withValues(alpha: .52),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0x55ffe8a5)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _TutorialStat(
                              value: pairs,
                              label: 'Pairs matched',
                            ),
                          ),
                          const SizedBox(
                            height: 42,
                            child: VerticalDivider(
                              width: 1,
                              color: Color(0x55ffe8a5),
                            ),
                          ),
                          Expanded(
                            child: TweenAnimationBuilder<int>(
                              tween: IntTween(
                                begin: reduced ? score : 0,
                                end: score,
                              ),
                              duration: reduced
                                  ? Duration.zero
                                  : const Duration(milliseconds: 650),
                              curve: Curves.easeOutCubic,
                              builder: (_, points, child) => _TutorialStat(
                                value: points,
                                label: 'Points',
                                finalValue: score,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    GamePrimaryButton(
                      label: replay ? 'DONE' : 'PLAY LEVEL 1',
                      icon: replay
                          ? Icons.check_rounded
                          : Icons.play_arrow_rounded,
                      onPressed: onPlay,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TutorialStat extends StatelessWidget {
  const _TutorialStat({
    required this.value,
    required this.label,
    this.finalValue,
  });
  final int value;
  final int? finalValue;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${finalValue ?? value} $label',
    excludeSemantics: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$value',
          style: GameMenuTheme.panelTitle.copyWith(
            color: GameMenuTheme.gold,
            fontSize: 30,
            shadows: const [
              Shadow(color: Color(0xff76390b), offset: Offset(0, 2)),
            ],
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: GameMenuTheme.caption.copyWith(color: GameMenuTheme.cream),
        ),
      ],
    ),
  );
}
