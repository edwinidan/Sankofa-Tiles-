import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/level_challenge.dart';
import '../../core/constants/level_data.dart';
import '../../core/constants/tile_data.dart';
import '../../core/constants/tile_unlock_data.dart';
import '../../core/economy/economy_models.dart';
import '../../core/monetization/monetization_models.dart';
import '../../core/scoring/level_scoring.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/game_skin.dart';
import '../../core/theme/tile_style.dart';
import '../../core/theme/sankofa_game_theme.dart';
import '../../core/utils/analytics_service.dart';
import '../../core/utils/audio_service.dart';
import '../../core/utils/haptic_service.dart';
import '../../models/game_launch_config.dart';
import '../../models/game_state.dart';
import '../../models/win_streak.dart';
import '../../providers/economy_provider.dart';
import '../../providers/game_provider.dart';
import '../../providers/monetization_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/adinkra_divider.dart';
import '../../widgets/cowrie_icon.dart';
import '../../widgets/kente_button.dart';
import '../../widgets/menu/menu_buttons.dart';
import '../../widgets/sankofa_background.dart';
import '../../widgets/symbol_story.dart';
import '../../widgets/tile_back.dart';
import '../preview/tile_preview_screen.dart';

part 'unlock_reveal.dart';
part 'win_celebration.dart';

class ResultScreen extends ConsumerStatefulWidget {
  final GameState gameState;
  final GameLaunchConfig launchConfig;

  const ResultScreen({
    super.key,
    required this.gameState,
    required this.launchConfig,
  });

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

/// Opens the production symbol-unlock ceremony without changing progression.
/// Intended only for the developer-tools test button.
Future<void> showDebugUnlockRevealPreview(
  BuildContext context, {
  String tileId = 'nea_onnim',
}) async {
  final tile = _tileById(tileId);
  if (tile == null) return;

  await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0xAD06172C),
    useSafeArea: false,
    builder: (_) =>
        _UnlockRevealDialog(tile: tile, currentIndex: 1, totalCount: 1),
  );
}

class _ResultScreenState extends ConsumerState<ResultScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnim;
  late final AudioService _audioService;
  int _stars = 0;
  WinStreak? _streak;
  bool _newComboRecord = false;
  bool _newDay = false;
  bool _resultHandled = false;
  bool _unlockRevealInProgress = false;
  bool _skipUnlockReveals = false;
  RewardGrantSummary? _rewardSummary;
  final Set<String> _shownUnlockRevealIds = {};
  Future<void>? _saveResultFuture;
  bool _isFirstSessionCompletion = false;
  bool _tutorialActiveAtCompletion = false;
  bool _primaryActionInProgress = false;

  @override
  void initState() {
    super.initState();
    _audioService = ref.read(audioServiceProvider);
    _controller = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: widget.gameState.status == GameStatus.won ? 2500 : 600,
      ),
    );
    _fadeAnim = _controller.drive(
      CurveTween(
        curve: widget.gameState.status == GameStatus.won
            ? const Interval(0, .16, curve: Curves.easeOut)
            : Curves.easeIn,
      ),
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && _rewardSummary != null) {
        _scheduleUnlockReveal(_rewardSummary!.unlockedSymbols);
      }
    });

    if (widget.gameState.status == GameStatus.won) {
      _saveResultFuture = _saveResult();
      unawaited(_saveResultFuture);
    }

    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _controller.value = 1;
  }

  Future<void> _saveResult() async {
    if (_resultHandled) return;

    final level = getLevelById(widget.gameState.levelId);
    if (level == null) return;
    _resultHandled = true;

    _stars = starsForCompletedLevel(widget.gameState, level);
    if (widget.launchConfig.isDeveloperTest) return;
    final storage = ref.read(storageServiceProvider);
    final previous = storage.winStreak;
    final current = previous.afterWin(
      DateTime.now(),
      widget.gameState.bestStreak,
    );
    _streak = current;
    _newDay = current.lastDay != previous.lastDay;
    _newComboRecord =
        previous.bestCombo > 0 && current.bestCombo > previous.bestCombo;
    final progress = ref.read(progressProvider);
    final previousStars = progress.getStars(widget.gameState.levelId);
    final wasCompleted = progress.isLevelCompleted(widget.gameState.levelId);

    final rewardSummary = await ref
        .read(economyProvider.notifier)
        .grantLevelRewards(
          gameState: widget.gameState,
          previousStars: previousStars,
          wasCompleted: wasCompleted,
        );

    await ref
        .read(progressProvider)
        .saveLevelResult(
          widget.gameState.levelId,
          widget.gameState.score,
          _stars,
        );

    await storage.saveWinStreak(current);
    _isFirstSessionCompletion = !storage.isFirstSessionCompleted();
    _tutorialActiveAtCompletion = !storage.isTutorialComplete();

    await ref
        .read(monetizationProvider.notifier)
        .recordCompletedLevelForInterstitial();

    // Mark first session as completed after recording this result, while
    // retaining the original first-session value for the continue action.
    if (!storage.isFirstSessionCompleted()) {
      await storage.setFirstSessionCompleted();
    }

    if (mounted) {
      setState(() => _rewardSummary = rewardSummary);
      if (_controller.isCompleted) {
        _scheduleUnlockReveal(rewardSummary.unlockedSymbols);
      }
    }
  }

  Future<void> _continueAfterInterstitial(
    FutureOr<void> Function() navigate,
  ) async {
    if (_primaryActionInProgress) return;
    _primaryActionInProgress = true;

    try {
      _skipUnlockReveals = true;
      await _saveResultFuture;
      if (widget.gameState.status == GameStatus.won &&
          !widget.launchConfig.isDeveloperTest) {
        await ref
            .read(monetizationProvider.notifier)
            .maybeShowCompletedLevelInterstitial(
              tutorialActive: _tutorialActiveAtCompletion,
              isFirstSession: _isFirstSessionCompletion,
            );
      }

      if (!mounted) return;
      await navigate();
    } finally {
      _primaryActionInProgress = false;
    }
  }

  void _scheduleUnlockReveal(List<String> unlockedSymbols) {
    if (unlockedSymbols.isEmpty ||
        _unlockRevealInProgress ||
        _primaryActionInProgress ||
        _skipUnlockReveals) {
      return;
    }
    final revealIds = [
      for (final id in unlockedSymbols)
        if (_shownUnlockRevealIds.add(id)) id,
    ];
    if (revealIds.isEmpty) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_showUnlockRevealQueue(revealIds));
    });
  }

  Future<void> _showUnlockRevealQueue(List<String> tileIds) async {
    if (_unlockRevealInProgress) return;
    _unlockRevealInProgress = true;
    try {
      for (var index = 0; index < tileIds.length; index++) {
        if (!mounted || _skipUnlockReveals) return;
        final tile = _tileById(tileIds[index]);
        if (tile == null) continue;
        final skipRemaining = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          barrierColor: const Color(0xAD06172C),
          useSafeArea: false,
          builder: (dialogContext) {
            return _UnlockRevealDialog(
              tile: tile,
              currentIndex: index + 1,
              totalCount: tileIds.length,
            );
          },
        );
        if (skipRemaining == true) _skipUnlockReveals = true;
      }
    } finally {
      _unlockRevealInProgress = false;
    }
  }

  @override
  void dispose() {
    unawaited(_audioService.stopSfx());
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isWin = widget.gameState.status == GameStatus.won;
    final backLocation = widget.launchConfig.isDeveloperTest
        ? '/developer/levels'
        : '/';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) context.go(backLocation);
      },
      child: Scaffold(
        backgroundColor: context.skin.dark,
        bottomNavigationBar: isWin ? _buildPersistentWinActions(context) : null,
        body: SankofaBackground(
          child: DecoratedBox(
            decoration: isWin
                ? const BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0, -.47),
                      radius: .95,
                      colors: [
                        Color(0xBBE99720),
                        Color(0xAA153833),
                        Color(0xCD021713),
                      ],
                      stops: [0, .54, 1],
                    ),
                  )
                : const BoxDecoration(),
            child: SafeArea(
              child: FadeTransition(
                opacity: _fadeAnim,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final padding = isWin
                        ? const EdgeInsets.fromLTRB(16, 6, 16, 6)
                        : const EdgeInsets.fromLTRB(16, 16, 16, 24);
                    return SingleChildScrollView(
                      padding: padding,
                      clipBehavior: Clip.none,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight > padding.vertical
                              ? constraints.maxHeight - padding.vertical
                              : 0,
                        ),
                        child: Align(
                          alignment: Alignment.center,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 520),
                            child: isWin
                                ? _WinContent(
                                    gameState: widget.gameState,
                                    stars: _stars,
                                    streak: _streak,
                                    newDay: _newDay,
                                    newRecord: _newComboRecord,
                                    animation: _controller,
                                    availableHeight: constraints.maxHeight,
                                    rewardSummary: _rewardSummary,
                                    celebrateWithHaptics:
                                        !widget.launchConfig.isDeveloperTest,
                                  )
                                : _LoseContent(
                                    gameState: widget.gameState,
                                    launchConfig: widget.launchConfig,
                                  ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPersistentWinActions(BuildContext context) {
    final gameState = widget.gameState;
    late final Widget actions;

    if (widget.launchConfig.isDeveloperTest) {
      actions = _DeveloperResultActions(
        levelId: gameState.levelId,
        includeNext: gameState.levelId < kLevels.last.id,
      );
    } else {
      final finalLevel = gameState.levelId >= kLevels.last.id;
      actions = GamePrimaryButton(
        label: finalLevel ? 'FINISH' : 'NEXT LEVEL',
        detail: finalLevel
            ? null
            : LevelChallenge.preview(gameState.levelId + 1),
        showGoldRim: finalLevel,
        icon: finalLevel ? Icons.auto_awesome : Icons.arrow_forward_rounded,
        onPressed: () => _continueAfterInterstitial(() {
          if (finalLevel) {
            context.go('/chapter-complete/${gameState.levelId}');
            return;
          }
          final nextLevelId = gameState.levelId + 1;
          AnalyticsService.logNextGamePressed(nextLevelId);
          context.go(
            '/game/$nextLevelId',
            extra: GameLaunchConfig(
              levelId: nextLevelId,
              entryPath: 'next',
              launchMode: GameLaunchMode.normalProgression,
            ),
          );
        }),
      );
    }
    final cowries = _rewardSummary?.cowries ?? 0;
    return ColoredBox(
      color: const Color(0xff041b17),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(22, 8, 22, 14),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: _VictoryPop(
              animation: _controller,
              start: .86,
              end: 1,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (cowries > 0) ...[
                    FractionallySizedBox(
                      widthFactor: .88,
                      child: _DoubleCowriesReward(
                        gameState: gameState,
                        stars: _stars,
                        cowries: cowries,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  actions,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TileDefinition? _tileById(String id) {
  for (final tile in kAllTiles) {
    if (tile.id == id) return tile;
  }
  return null;
}

String _doubleCowriesClaimKey(GameState state, int stars, int cowries) {
  return 'double_cowries:${state.levelId}:${state.score}:$stars:$cowries';
}

String _retryAssistanceClaimKey(GameState state) {
  final tileKey = state.tiles.map((tile) => tile.uid).toList()..sort();
  return 'retry_assistance:${state.levelId}:${state.score}:${state.moves}:'
      '${state.shufflesUsed}:${state.hintsUsed}:${tileKey.join(',')}';
}

class _VictoryPop extends StatelessWidget {
  const _VictoryPop({
    required this.animation,
    required this.start,
    required this.end,
    required this.child,
  });
  final Animation<double> animation;
  final double start, end;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final t = Interval(start, end).transform(animation.value);
      return IgnorePointer(
        ignoring: t == 0,
        child: Opacity(
          opacity: Curves.easeOut.transform(t),
          child: Transform.scale(
            scale: .72 + .28 * Curves.easeOutBack.transform(t),
            child: CustomPaint(
              foregroundPainter: _StarSparklePainter(
                progress: t,
                opacity: t == 1 ? 0 : math.sin(math.pi * t),
              ),
              child: child,
            ),
          ),
        ),
      );
    },
  );
}

class _WinContent extends StatelessWidget {
  const _WinContent({
    required this.animation,
    required this.gameState,
    required this.stars,
    required this.availableHeight,
    required this.rewardSummary,
    required this.streak,
    required this.newDay,
    required this.newRecord,
    required this.celebrateWithHaptics,
  });
  final GameState gameState;
  final int stars;
  final double availableHeight;
  final RewardGrantSummary? rewardSummary;
  final WinStreak? streak;
  final bool newRecord, newDay;
  final bool celebrateWithHaptics;
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final seconds = gameState.secondsElapsed;
    final pairs = gameState.tiles.length ~/ 2 - gameState.remainingPairs;
    String clock(double t) =>
        formatClock((seconds * t).round()).padLeft(5, '0');
    String speed(double t) =>
        pairs > 0 ? '${(seconds * t / pairs).toStringAsFixed(1)}s' : '—';
    String combo(double t) => '${(gameState.bestStreak * t).round()}';
    final clean = gameState.hintsUsed == 0 && gameState.shufflesUsed == 0;
    final stats = [
      ('Time', clock, 'Time'),
      ('Speed', speed, 'Average time per pair'),
      ('Combo', combo, 'Best matching streak'),
    ];
    final reward = rewardSummary;
    final compact = availableHeight < 610;
    final tight = availableHeight < 485;
    final statLabel = TextStyle(
      fontSize: tight
          ? 15
          : compact
          ? 19
          : 22,
      height: 1.08,
      color: Colors.white,
      fontWeight: FontWeight.w900,
    );
    final gap = SizedBox(
      height: tight
          ? 3
          : compact
          ? 9
          : 15,
    );
    const label = TextStyle(
      fontSize: 16,
      color: Colors.white,
      fontWeight: FontWeight.w900,
    );
    final gold = label.copyWith(
      color: const Color(0xffffd352),
      fontSize: 26,
      height: 1.1,
      shadows: const [
        Shadow(color: Color(0xff9d4507), offset: Offset(0, 2)),
        Shadow(color: Colors.black, blurRadius: 5, offset: Offset(0, 3)),
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _VictoryEmblem(
          animation: animation,
          height: tight
              ? 45
              : compact
              ? 82
              : 115,
          levelId: gameState.levelId,
        ),
        _CelebrationStars(
          maxSize: tight
              ? 50
              : compact
              ? 69
              : 85,
          stars: stars,
          celebrateWithHaptics: celebrateWithHaptics,
        ),
        SizedBox(height: compact ? 4 : 9),
        _VictoryPop(
          animation: animation,
          start: .18,
          end: .3,
          child: Container(
            padding: EdgeInsets.symmetric(vertical: compact ? 6 : 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xff304e67), Color(0xff192d46)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white24),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black38,
                  offset: Offset(0, 4),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Row(
              children: [
                for (var i = 0; i < stats.length; i++) ...[
                  if (i > 0)
                    const SizedBox(
                      width: 1,
                      height: 52,
                      child: ColoredBox(color: Colors.white24),
                    ),
                  Expanded(
                    child: _VictoryPop(
                      animation: animation,
                      start: .22 + i * .09,
                      end: .35 + i * .09,
                      child: Semantics(
                        label: '${stats[i].$3} ${stats[i].$2(1)}',
                        excludeSemantics: true,
                        child: Column(
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(stats[i].$1, style: statLabel),
                            ),
                            SizedBox(
                              height: tight
                                  ? 30
                                  : compact
                                  ? 36
                                  : 43,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                child: AnimatedBuilder(
                                  animation: animation,
                                  builder: (context, _) {
                                    final t = Interval(
                                      .22 + i * .09,
                                      .39 + i * .09,
                                      curve: Curves.easeOut,
                                    ).transform(animation.value);
                                    return FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        stats[i].$2(t),
                                        style: gold.copyWith(
                                          fontSize: tight
                                              ? 26
                                              : compact
                                              ? 32
                                              : 38,
                                          letterSpacing: -1.1,
                                          fontFeatures: const [
                                            ui.FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (newRecord)
          _VictoryPop(
            animation: animation,
            start: .51,
            end: .63,
            child: const _RecordTag(),
          ),
        gap,
        _ScoreCounter(
          animation: animation,
          score: gameState.score,
          style: gold.copyWith(
            fontSize: tight
                ? 32
                : compact
                ? 50
                : 62,
          ),
          labelStyle: statLabel,
        ),
        if (!tight)
          _VictoryPop(
            animation: animation,
            start: .68,
            end: .8,
            child: Text(
              clean
                  ? 'Clean win! No hints or shuffles.'
                  : 'Every pair matched!',
              style: label.copyWith(fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ),
        if (streak != null) ...[
          gap,
          _DayRibbon(
            streak: streak!,
            animation: animation,
            newDay: newDay,
            tight: tight,
          ),
        ],
        gap,
        if (reward != null)
          _VictoryPop(
            animation: animation,
            start: .83,
            end: .96,
            child: Column(
              children: [
                if (reward.cowries > 0)
                  CowrieAmount(
                    amount: reward.cowries,
                    prefix: '+',
                    iconSize: tight ? 23 : 30,
                    style: tight ? gold.copyWith(fontSize: 21) : gold,
                  ),
                if (reward.streakBonus > 0)
                  Text(
                    'Includes ${reward.streakBonus} for 5 wins in a row',
                    style: label.copyWith(fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                if (reward.unlockedSymbols.isNotEmpty)
                  Text(
                    reward.unlockedSymbols.length == 1
                        ? 'New symbol added to Collection'
                        : '${reward.unlockedSymbols.length} new symbols added to Collection',
                    style: label.copyWith(fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ScoreCounter extends StatelessWidget {
  const _ScoreCounter({
    required this.animation,
    required this.score,
    required this.style,
    required this.labelStyle,
  });
  final Animation<double> animation;
  final int score;
  final TextStyle style, labelStyle;

  @override
  Widget build(BuildContext context) {
    return _VictoryPop(
      animation: animation,
      start: .53,
      end: .65,
      child: Semantics(
        label: 'Score $score',
        excludeSemantics: true,
        child: Column(
          children: [
            Text('Score', style: labelStyle),
            AnimatedBuilder(
              animation: animation,
              builder: (context, _) {
                final count = const Interval(
                  .55,
                  .85,
                  curve: Curves.easeInOut,
                ).transform(animation.value);
                final finish = const Interval(
                  .85,
                  .98,
                ).transform(animation.value);
                final pulse = math.sin(finish * math.pi);
                final digits = (score * count)
                    .round()
                    .toString()
                    .replaceAllMapped(
                      RegExp(r'(\d)(?=(\d{3})+$)'),
                      (m) => '${m[1]},',
                    );
                return Transform.scale(
                  scale: 1 + .14 * pulse,
                  child: CustomPaint(
                    foregroundPainter: _StarSparklePainter(
                      progress: finish,
                      opacity: pulse,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        digits,
                        key: const ValueKey('result-score-counter'),
                        style: style.copyWith(
                          color: Color.lerp(
                            style.color,
                            Colors.white,
                            pulse * .65,
                          ),
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                          shadows: [
                            ...style.shadows!,
                            Shadow(
                              color: const Color(
                                0xffffb900,
                              ).withValues(alpha: pulse * .9),
                              blurRadius: 25,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CelebrationStars extends ConsumerStatefulWidget {
  final double maxSize;
  const _CelebrationStars({
    required this.maxSize,
    required this.stars,
    required this.celebrateWithHaptics,
  });

  final int stars;
  final bool celebrateWithHaptics;

  @override
  ConsumerState<_CelebrationStars> createState() => _CelebrationStarsState();
}

class _CelebrationStarsState extends ConsumerState<_CelebrationStars>
    with SingleTickerProviderStateMixin {
  static const _revealGap = Duration(milliseconds: 200);
  static const _starDuration = Duration(milliseconds: 460);

  late final AnimationController _controller;
  final List<Timer> _hapticTimers = [];
  bool _started = false;

  int get _earnedStars => widget.stars.clamp(0, 3);

  Duration get _totalDuration => Duration(
    milliseconds:
        _starDuration.inMilliseconds +
        math.max(0, _earnedStars - 1) * _revealGap.inMilliseconds,
  );

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _totalDuration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (_earnedStars == 0 || MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      return;
    }

    _controller.forward();
    if (!widget.celebrateWithHaptics) return;
    final intensity = ref.read(storageServiceProvider).getHapticIntensity();
    for (var index = 0; index < _earnedStars; index++) {
      _hapticTimers.add(
        Timer(_revealGap * index, () {
          if (!mounted) return;
          HapticService.selectionClick(intensity);
          unawaited(ref.read(audioServiceProvider).playStar(index));
        }),
      );
    }
  }

  @override
  void dispose() {
    for (final timer in _hapticTimers) {
      timer.cancel();
    }
    _controller.dispose();
    super.dispose();
  }

  double _progressFor(int index) {
    if (index >= _earnedStars) return 1;
    final elapsed = _controller.value * _totalDuration.inMilliseconds;
    final local =
        (elapsed - index * _revealGap.inMilliseconds) /
        _starDuration.inMilliseconds;
    return local.clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final availableWidth = MediaQuery.sizeOf(context).width;
    final starSize = (availableWidth * .22).clamp(48.0, widget.maxSize);

    return Semantics(
      key: const ValueKey('result-stars'),
      label: '$_earnedStars of 3 stars earned',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (index) {
                final earned = index < _earnedStars;
                return Expanded(
                  child: Center(
                    child: _MetallicResultStar(
                      key: ValueKey('result-star-${index + 1}'),
                      opacityKey: ValueKey('result-star-opacity-${index + 1}'),
                      earned: earned,
                      size: starSize,
                      progress: _progressFor(index),
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }
}

class _MetallicResultStar extends StatelessWidget {
  const _MetallicResultStar({
    super.key,
    required this.opacityKey,
    required this.earned,
    required this.size,
    required this.progress,
  });

  final Key opacityKey;
  final bool earned;
  final double size;
  final double progress;

  double get _scale {
    if (!earned) return 1;
    return TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.66,
          end: 1.14,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 62,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.14,
          end: 0.97,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 22,
      ),
      TweenSequenceItem(tween: Tween(begin: 0.97, end: 1), weight: 16),
    ]).transform(progress);
  }

  @override
  Widget build(BuildContext context) {
    final glow = earned ? math.sin(math.pi * progress).clamp(0.0, 1.0) : 0.0;
    final particleProgress = Curves.easeOut.transform(progress);

    return SizedBox(
      width: size + 18,
      height: size + 12,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (earned)
            Opacity(
              opacity: glow * 0.72,
              child: Container(
                width: size * 1.12,
                height: size * 1.12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(
                        0xFFE9B94F,
                      ).withValues(alpha: 0.52 * glow),
                      blurRadius: 20,
                      spreadRadius: 3,
                    ),
                  ],
                ),
              ),
            ),
          if (earned)
            CustomPaint(
              size: Size.square(size + 18),
              painter: _StarSparklePainter(
                progress: particleProgress,
                opacity: math.sin(math.pi * progress).clamp(0.0, 1.0),
              ),
            ),
          Transform.scale(
            scale: _scale,
            child: Opacity(
              key: opacityKey,
              opacity: earned ? Curves.easeOut.transform(progress) : 1,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Transform.translate(
                    offset: Offset(0, size * 0.075),
                    child: Opacity(
                      opacity: earned ? 0.5 : 0.2,
                      child: ColorFiltered(
                        colorFilter: const ColorFilter.mode(
                          SankofaGameTheme.darkText,
                          BlendMode.srcIn,
                        ),
                        child: Image.asset(
                          'assets/images/level_complete_star.png',
                          width: size,
                          height: size,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                  ),
                  if (earned)
                    Image.asset(
                      'assets/images/level_complete_star.png',
                      width: size,
                      height: size,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                    )
                  else
                    Opacity(
                      opacity: 0.42,
                      child: ColorFiltered(
                        colorFilter: const ColorFilter.mode(
                          SankofaGameTheme.mutedText,
                          BlendMode.srcIn,
                        ),
                        child: Image.asset(
                          'assets/images/level_complete_star.png',
                          width: size,
                          height: size,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StarSparklePainter extends CustomPainter {
  const _StarSparklePainter({required this.progress, required this.opacity});

  final double progress;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * (0.24 + progress * 0.22);
    const angles = [-2.7, -1.8, -0.8, 0.15, 0.9, 2.15];
    final paint = Paint()
      ..color = const Color(0xFFE7B84E).withValues(alpha: opacity * 0.82);

    for (var index = 0; index < angles.length; index++) {
      final point =
          center +
          Offset(math.cos(angles[index]), math.sin(angles[index])) * radius;
      final particleSize = index.isEven ? 2.2 : 1.5;
      canvas.save();
      canvas.translate(point.dx, point.dy);
      canvas.rotate(math.pi / 4);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: particleSize * 1.25,
          height: particleSize * 1.25,
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _StarSparklePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.opacity != opacity;
}

class _DoubleCowriesReward extends ConsumerStatefulWidget {
  const _DoubleCowriesReward({
    required this.gameState,
    required this.stars,
    required this.cowries,
  });

  final GameState gameState;
  final int stars;
  final int cowries;

  @override
  ConsumerState<_DoubleCowriesReward> createState() =>
      _DoubleCowriesRewardState();
}

class _DoubleCowriesRewardState extends ConsumerState<_DoubleCowriesReward> {
  bool _offerReported = false;
  bool _loading = false;
  bool _rewardGranted = false;

  @override
  Widget build(BuildContext context) {
    final claimKey = _doubleCowriesClaimKey(
      widget.gameState,
      widget.stars,
      widget.cowries,
    );
    final availability = ref
        .read(monetizationProvider.notifier)
        .rewardedAdAvailability(
          RewardedPlacement.doubleCompletionCowries,
          claimKey: claimKey,
        );
    final canRequest = availability.canRequest && !_rewardGranted && !_loading;
    final doubledReward = widget.cowries * 2;
    if (!_offerReported && canRequest) {
      _offerReported = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          AnalyticsService.offerShown(
            RewardedPlacement.doubleCompletionCowries.name,
          );
        }
      });
    }
    final label = _loading
        ? 'LOADING REWARDED VIDEO…'
        : canRequest
        ? 'X2 CLAIM $doubledReward COWRIES'
        : 'X2 REWARD CLAIMED';

    return _RewardedCowriesButton(
      label: label,
      loading: _loading,
      claimed: !availability.canRequest || _rewardGranted,
      doubledReward: doubledReward,
      onTap: canRequest ? () => _watchAd(claimKey) : null,
    );
  }

  Future<void> _watchAd(String claimKey) async {
    if (_loading || _rewardGranted) return;
    setState(() {
      _loading = true;
    });
    final result = await ref
        .read(monetizationProvider.notifier)
        .completeRewardedAd(
          placement: RewardedPlacement.doubleCompletionCowries,
          claimKey: claimKey,
          baseCowries: widget.cowries,
        );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _rewardGranted = result.completed;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(result.message)));
  }
}

class _RewardedCowriesButton extends StatelessWidget {
  const _RewardedCowriesButton({
    required this.label,
    required this.loading,
    required this.claimed,
    required this.doubledReward,
    required this.onTap,
  });

  final String label;
  final bool loading;
  final bool claimed;
  final int doubledReward;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final radius = BorderRadius.circular(15);
    final foreground = enabled
        ? context.skin.dark
        : SankofaGameTheme.mutedText.withValues(alpha: 0.82);

    return Semantics(
      button: true,
      enabled: enabled,
      label: claimed
          ? 'Double Cowries reward already claimed'
          : loading
          ? 'Loading rewarded video'
          : 'Watch a rewarded video to claim $doubledReward Cowries total',
      child: Container(
        key: const ValueKey('double-cowries-reward-button'),
        width: double.infinity,
        height: 48,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: const Color(
                0xFFCE9A35,
              ).withValues(alpha: enabled ? 0.25 : 0.08),
              blurRadius: enabled ? 16 : 8,
              spreadRadius: enabled ? 1 : 0,
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: enabled ? 0.28 : 0.16),
              blurRadius: 8,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              color: enabled
                  ? const Color(0xFFD9A43B)
                  : SankofaGameTheme.parchmentDark.withValues(alpha: 0.68),
              borderRadius: radius,
              border: Border.all(
                color: enabled
                    ? const Color(0xFFFFEDAE).withValues(alpha: 0.92)
                    : SankofaGameTheme.mutedText.withValues(alpha: 0.26),
                width: 1.5,
              ),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (loading)
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: foreground,
                        ),
                      )
                    else
                      Icon(
                        claimed
                            ? Icons.check_circle_outline_rounded
                            : Icons.play_circle_fill_rounded,
                        size: 23,
                        color: foreground,
                      ),
                    const SizedBox(width: 9),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 16,
                            color: foreground,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.55,
                          ),
                        ),
                      ),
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

class _LoseContent extends StatelessWidget {
  final GameState gameState;
  final GameLaunchConfig launchConfig;

  const _LoseContent({required this.gameState, required this.launchConfig});

  @override
  Widget build(BuildContext context) {
    final pairsMatched = gameState.tiles.length ~/ 2 - gameState.remainingPairs;

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
      decoration: SankofaGameTheme.appParchmentPanelDecoration,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '◌',
            style: TextStyle(fontSize: 58, color: SankofaGameTheme.mutedGold),
          ),
          const SizedBox(height: 12),
          Text(
            gameState.trayFull ? 'Tray Full' : 'No More Moves',
            style: AppTextStyles.archiveDisplayMedium.copyWith(
              color: SankofaGameTheme.darkText,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '"Se wo were firi na wosan kofa a, yenkyiri"\n\n'
              'Go back and try again!',
              style: AppTextStyles.archiveBodyMedium.copyWith(
                color: SankofaGameTheme.mutedGold,
                fontStyle: FontStyle.italic,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 20),
          const AdinkraDivider(),
          const SizedBox(height: 18),
          _ScoreRow(label: 'Score reached', value: '', score: gameState.score),
          _ScoreRow(label: 'Pairs matched', value: '', score: pairsMatched),
          const SizedBox(height: 22),
          if (!launchConfig.isDeveloperTest) ...[
            _RetryAssistReward(gameState: gameState),
            const SizedBox(height: 10),
          ],
          if (launchConfig.isDeveloperTest)
            _DeveloperResultActions(
              levelId: gameState.levelId,
              includeNext: false,
            )
          else
            _ResultActions(
              primaryLabel: 'RETRY',
              primaryIcon: Icons.refresh,
              onPrimary: () {
                AnalyticsService.logLevelRetried(gameState.levelId);
                context.go(
                  '/game/${gameState.levelId}',
                  extra: GameLaunchConfig(
                    levelId: gameState.levelId,
                    entryPath: 'retry',
                    launchMode: GameLaunchMode.normalProgression,
                  ),
                );
              },
              levelId: gameState.levelId,
            ),
        ],
      ),
    );
  }
}

class _RetryAssistReward extends ConsumerStatefulWidget {
  const _RetryAssistReward({required this.gameState});

  final GameState gameState;

  @override
  ConsumerState<_RetryAssistReward> createState() => _RetryAssistRewardState();
}

class _RetryAssistRewardState extends ConsumerState<_RetryAssistReward> {
  bool _offerReported = false;
  bool _isLoading = false;
  bool _rewardGranted = false;
  bool _adUnavailable = false;

  @override
  Widget build(BuildContext context) {
    final claimKey = _retryAssistanceClaimKey(widget.gameState);
    final availability = ref
        .read(monetizationProvider.notifier)
        .rewardedAdAvailability(
          RewardedPlacement.retryAssistance,
          claimKey: claimKey,
        );
    final canRequest = availability.canRequest && !_rewardGranted;
    if (!_offerReported && canRequest) {
      _offerReported = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          AnalyticsService.offerShown(RewardedPlacement.retryAssistance.name);
        }
      });
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: SankofaGameTheme.darkPanelDecoration(
        context.skin,
        emphasized: true,
      ),
      child: Column(
        children: [
          Text(
            'Retry with help',
            style: AppTextStyles.archiveTitleLarge.copyWith(
              color: SankofaGameTheme.parchmentLight,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Watch an ad to retry this level with one free Shuffle.',
            style: AppTextStyles.bodySmall.copyWith(
              color: SankofaGameTheme.mutedLightText,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          KenteButton(
            label: _isLoading
                ? 'LOADING…'
                : _adUnavailable
                ? 'AD UNAVAILABLE'
                : canRequest
                ? 'WATCH AD & RETRY'
                : 'ALREADY CLAIMED',
            icon: _isLoading
                ? Icons.hourglass_top
                : canRequest && !_adUnavailable
                ? Icons.ondemand_video_outlined
                : Icons.check,
            width: double.infinity,
            onTap: canRequest && !_isLoading && !_adUnavailable
                ? () => _onTap(claimKey)
                : null,
          ),
        ],
      ),
    );
  }

  Future<void> _onTap(String claimKey) async {
    if (_isLoading || _rewardGranted) return;
    setState(() => _isLoading = true);

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final result = await ref
        .read(monetizationProvider.notifier)
        .completeRewardedAd(
          placement: RewardedPlacement.retryAssistance,
          claimKey: claimKey,
        );

    if (!mounted) return;

    if (result.completed) {
      setState(() => _rewardGranted = true);
      AnalyticsService.logLevelRetried(widget.gameState.levelId);
      router.go(
        '/game/${widget.gameState.levelId}',
        extra: GameLaunchConfig(
          levelId: widget.gameState.levelId,
          entryPath: 'retry_assisted',
          launchMode: GameLaunchMode.normalProgression,
        ),
      );
    } else {
      setState(() {
        _isLoading = false;
        _adUnavailable =
            result.status != PurchaseStatus.unavailable &&
            result.status != PurchaseStatus.loading;
      });
      messenger.showSnackBar(SnackBar(content: Text(result.message)));
    }
  }
}

class _ResultActions extends StatelessWidget {
  const _ResultActions({
    required this.primaryLabel,
    required this.primaryIcon,
    required this.onPrimary,
    required this.levelId,
  });

  final String primaryLabel;
  final IconData primaryIcon;
  final FutureOr<void> Function() onPrimary;
  final int levelId;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        KenteButton(
          label: primaryLabel,
          icon: primaryIcon,
          width: double.infinity,
          onTap: onPrimary,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: KenteButton(
                label: 'REPLAY',
                icon: Icons.refresh,
                small: true,
                onTap: () => context.go(
                  '/game/$levelId',
                  extra: GameLaunchConfig(
                    levelId: levelId,
                    launchMode: GameLaunchMode.normalProgression,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: KenteButton(
                label: 'HOME',
                icon: Icons.home_outlined,
                small: true,
                onTap: () => context.go('/'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DeveloperResultActions extends StatelessWidget {
  const _DeveloperResultActions({
    required this.levelId,
    required this.includeNext,
  });

  final int levelId;
  final bool includeNext;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (includeNext) ...[
          KenteButton(
            label: 'NEXT TEST LEVEL',
            icon: Icons.arrow_forward,
            width: double.infinity,
            onTap: () => _openTestLevel(context, levelId + 1),
          ),
          const SizedBox(height: 10),
        ],
        KenteButton(
          label: 'RETRY TEST LEVEL',
          icon: Icons.refresh,
          width: double.infinity,
          onTap: () => _openTestLevel(context, levelId),
        ),
        const SizedBox(height: 10),
        KenteButton(
          label: 'BACK TO LEVEL TESTER',
          icon: Icons.grid_view_outlined,
          width: double.infinity,
          onTap: () => context.go('/developer/levels'),
        ),
      ],
    );
  }

  void _openTestLevel(BuildContext context, int levelId) {
    context.go(
      '/game/$levelId',
      extra: GameLaunchConfig(
        levelId: levelId,
        launchMode: GameLaunchMode.developerTest,
      ),
    );
  }
}

class _ScoreRow extends StatelessWidget {
  final String label;
  final String value;
  final int score;

  const _ScoreRow({
    required this.label,
    required this.value,
    required this.score,
  });

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.archiveBodyMedium.copyWith(
      color: SankofaGameTheme.darkText,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(label, style: style),
          const Spacer(),
          Text(value.isNotEmpty ? value : score.toString(), style: style),
        ],
      ),
    );
  }
}
