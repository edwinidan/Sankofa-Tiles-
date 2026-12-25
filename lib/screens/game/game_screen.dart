import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/game_state.dart';
import '../../models/game_launch_config.dart';
import '../../core/economy/economy_models.dart';
import '../../core/monetization/monetization_models.dart';
import '../../core/utils/haptic_service.dart';
import '../../core/utils/audio_service.dart';
import '../../core/utils/analytics_service.dart';
import '../../providers/game_provider.dart';
import '../../providers/economy_provider.dart';
import '../../providers/monetization_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/settings_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/game_skin.dart';
import '../../core/theme/sankofa_game_theme.dart';
import '../../core/theme/game_menu_theme.dart';
import '../../widgets/game_menu_components.dart';
import '../settings/widgets/settings_controls.dart';
import 'widgets/board_widget.dart';
import 'widgets/game_control_dock.dart';
import 'widgets/game_header.dart';
import 'widgets/parchment_background.dart';

class GameScreen extends ConsumerStatefulWidget {
  final GameLaunchConfig launchConfig;

  const GameScreen({super.key, required this.launchConfig});

  int get levelId => launchConfig.levelId;

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen>
    with WidgetsBindingObserver {
  bool _showCombo = false;
  int _displayedStreak = 0;
  late final Stopwatch _levelLoadStopwatch;
  late final AudioService _audioService;
  late final Timer _gameTimer;
  bool _reportedReadyFrame = false;
  bool _pausedForLifecycle = false;
  bool _showingModalOverGame = false;

  Future<void> _leaveGame() async {
    if (!widget.launchConfig.isDeveloperTest) {
      await ref
          .read(storageServiceProvider)
          .saveActiveGame(ref.read(gameProvider));
    }
    if (!mounted) return;
    ref.read(gameProvider.notifier).leaveGame();
    context.go(widget.launchConfig.isDeveloperTest ? '/developer/levels' : '/');
  }

  void _restartLevel() {
    ref
        .read(gameProvider.notifier)
        .startLevel(
          widget.levelId,
          DifficultyMode.relaxed,
          isDeveloperTest: widget.launchConfig.isDeveloperTest,
        );
  }

  Future<void> _confirmQuit() async {
    if (_showingModalOverGame) return;

    final wasPlaying = ref.read(gameProvider).status == GameStatus.playing;
    setState(() => _showingModalOverGame = true);
    if (wasPlaying) {
      ref.read(gameProvider.notifier).pauseGame();
    }

    final game = ref.read(gameProvider);
    final shouldQuit = await _confirm(
      title: 'Leave Game?',
      message: widget.launchConfig.isDeveloperTest
          ? 'Test boards are discarded when you leave.'
          : game.status == GameStatus.paused && game.tiles.isNotEmpty
          ? 'Your board is saved. Resume from Home whenever you like.'
          : 'Return to Home?',
      cancel: 'Stay',
      action: 'Leave',
    );

    if (!mounted) return;
    if (shouldQuit == true) {
      await _leaveGame();
      return;
    }

    setState(() => _showingModalOverGame = false);
    if (wasPlaying && ref.read(gameProvider).status == GameStatus.paused) {
      ref.read(gameProvider.notifier).resumeGame();
    }
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String cancel,
    required String action,
  }) => showGamePanel<bool>(
    context: context,
    title: title,
    closeLabel: 'Cancel $action',
    builder: (dialog) => Column(
      children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        GamePrimaryButton(
          label: cancel,
          tone: GameTone.secondary,
          onPressed: () => Navigator.pop(dialog, false),
        ),
        const SizedBox(height: 10),
        GamePrimaryButton(
          label: action,
          tone: GameTone.danger,
          onPressed: () => Navigator.pop(dialog, true),
        ),
      ],
    ),
  );

  Future<void> _confirmRestart() async {
    if (_showingModalOverGame) return;
    final wasPlaying = ref.read(gameProvider).status == GameStatus.playing;
    setState(() => _showingModalOverGame = true);
    if (wasPlaying) ref.read(gameProvider.notifier).pauseGame();
    final restart = await _confirm(
      title: 'Restart Level?',
      message: 'Start this level again with a new board and reset your score?',
      cancel: 'Cancel',
      action: 'Restart',
    );
    if (!mounted) return;
    setState(() => _showingModalOverGame = false);
    if (restart == true) {
      _restartLevel();
    } else if (wasPlaying) {
      ref.read(gameProvider.notifier).resumeGame();
    }
  }

  Future<void> _openTutorial() async {
    ref.read(gameProvider.notifier).pauseGame();
    await context.push('/tutorial?replay=1');
    if (!context.mounted) return;
    if (ref.read(gameProvider).status == GameStatus.paused) {
      ref.read(gameProvider.notifier).resumeGame();
    }
  }

  Future<void> _openGameSettings() async {
    if (_showingModalOverGame) return;

    AnalyticsService.logSettingsOpened('game');
    final wasPlaying = ref.read(gameProvider).status == GameStatus.playing;
    setState(() => _showingModalOverGame = true);
    if (wasPlaying) {
      ref.read(gameProvider.notifier).pauseGame();
    }

    await showGamePanel<void>(
      context: context,
      title: 'Settings',
      closeLabel: 'Close',
      builder: (_) => const GamePreferences(inGame: true),
    );

    if (!context.mounted) return;
    setState(() => _showingModalOverGame = false);
    if (wasPlaying && ref.read(gameProvider).status == GameStatus.paused) {
      ref.read(gameProvider.notifier).resumeGame();
    }
  }

  void _fireComboHaptic(int streak) {
    final count = streak.clamp(2, 5);
    final delays = List.generate(count, (i) => 70 * i);
    HapticService.sequence(ref.read(settingsProvider).hapticIntensity, delays);
  }

  void _fireWinHaptic() {
    // Two quick doubles then a triple — triumphant celebration
    HapticService.sequence(ref.read(settingsProvider).hapticIntensity, [
      0,
      90,
      180,
      340,
      430,
      580,
    ]);
  }

  void _fireLostHaptic() {
    // Three slow heavy impacts — sombre, deliberate
    HapticService.sequence(ref.read(settingsProvider).hapticIntensity, [
      0,
      200,
      400,
    ]);
  }

  @override
  void dispose() {
    // Stop music whenever we leave the game screen — covers quit dialog,
    // back navigation, and the post-game result redirect.
    _audioService.stopBackgroundMusic();
    _gameTimer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      final game = ref.read(gameProvider);
      if (!widget.launchConfig.isDeveloperTest) {
        unawaited(ref.read(storageServiceProvider).saveActiveGame(game));
      }
      if (game.status == GameStatus.playing) {
        _pausedForLifecycle = true;
        ref.read(gameProvider.notifier).pauseGame();
      }
    } else if (state == AppLifecycleState.resumed && _pausedForLifecycle) {
      _pausedForLifecycle = false;
      if (ref.read(gameProvider).status == GameStatus.paused) {
        ref.read(gameProvider.notifier).resumeGame();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _levelLoadStopwatch = Stopwatch()..start();
    _audioService = ref.read(audioServiceProvider);
    _gameTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => ref.read(gameProvider.notifier).tickSecond(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint(
        '[LEVEL_LOAD] level=${widget.levelId} first game screen frame took '
        '${_levelLoadStopwatch.elapsedMilliseconds} ms',
      );
      final notifier = ref.read(gameProvider.notifier);
      final saved = widget.launchConfig.resumeSavedGame
          ? ref.read(storageServiceProvider).getActiveGame()
          : null;
      final restored =
          saved != null &&
          saved.levelId == widget.levelId &&
          notifier.restoreSavedGame(saved.toGameState());
      if (!restored) {
        notifier.startLevel(
          widget.levelId,
          widget.launchConfig.isDeveloperTest
              ? widget.launchConfig.difficulty
              : DifficultyMode.relaxed,
          isDeveloperTest: widget.launchConfig.isDeveloperTest,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameProvider);
    final showHowToPlay = ref.watch(progressProvider).shouldShowHowToPlayPrompt;
    if (!_reportedReadyFrame && gameState.status == GameStatus.playing) {
      _reportedReadyFrame = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _levelLoadStopwatch.stop();
        debugPrint(
          '[LEVEL_LOAD] level=${widget.levelId} first ready frame took '
          '${_levelLoadStopwatch.elapsedMilliseconds} ms',
        );
      });
    }

    ref.listen<GameState>(gameProvider, (prev, next) {
      if (next.automaticRefreshes > (prev?.automaticRefreshes ?? 0)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No pairs left - board refreshed. No booster or score cost.',
            ),
            duration: Duration(seconds: 3),
          ),
        );
      }
      if (!widget.launchConfig.isDeveloperTest) {
        if (next.status == GameStatus.won) {
          unawaited(ref.read(storageServiceProvider).clearActiveGame());
        } else if (prev == null || prev.secondsElapsed == next.secondsElapsed) {
          // Timer ticks update the header every second; gameplay actions and
          // lifecycle changes persist the latest elapsed time without writing
          // SharedPreferences once per second.
          unawaited(ref.read(storageServiceProvider).saveActiveGame(next));
        }
      }

      // Navigate to result when game ends
      if (prev?.status != next.status &&
          (next.status == GameStatus.won || next.status == GameStatus.lost)) {
        if (next.status == GameStatus.won) {
          _fireWinHaptic();
        } else {
          _fireLostHaptic();
        }
        final capturedNext = next;
        final finishDelay = next.status == GameStatus.won &&
                next.pendingMatchAnimations.isNotEmpty &&
                !MediaQuery.disableAnimationsOf(context)
            ? PendingMatchAnimation.lifetime
            : const Duration(milliseconds: 600);
        Future.delayed(finishDelay, () {
          if (!mounted) return;
          // ignore: use_build_context_synchronously
          context.go(
            '/result',
            extra: GameResultConfig(
              gameState: capturedNext,
              launchConfig: widget.launchConfig,
            ),
          );
        });
      }

      // Reward consecutive correct matches without requiring fast play.
      if (next.currentStreak > (prev?.currentStreak ?? 0)) {
        if (next.currentStreak >= 2) {
          _fireComboHaptic(next.currentStreak);
          setState(() {
            _showCombo = true;
            _displayedStreak = next.currentStreak;
          });
          Future.delayed(const Duration(milliseconds: 1800), () {
            if (mounted) setState(() => _showCombo = false);
          });
        }
      }
    });

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_confirmQuit());
      },
      child: Scaffold(
        backgroundColor: context.skin.dark,
        body: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              // Extend the felt under the home indicator. The dock protects
              // its own controls and labels from the bottom system inset.
              bottom: false,
              child: ParchmentBackground(
                child: Column(
                  children: [
                    GameHeader(
                      levelId: widget.levelId,
                      isDeveloperTest: widget.launchConfig.isDeveloperTest,
                      onBack: _confirmQuit,
                      onSettings: _openGameSettings,
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                        child: Stack(
                          children: [
                            if (gameState.status != GameStatus.loadFailed)
                              Positioned.fill(
                                child: IgnorePointer(
                                  ignoring:
                                      gameState.status == GameStatus.paused,
                                  child: Visibility(
                                    visible:
                                        gameState.status != GameStatus.paused ||
                                        _showingModalOverGame,
                                    maintainState: true,
                                    maintainAnimation: true,
                                    maintainSize: true,
                                    child: BoardWidget(
                                      key: ValueKey(widget.levelId),
                                    ),
                                  ),
                                ),
                              ),
                            if (gameState.blockedTileUid != null &&
                                !gameState.recoveryNeeded)
                              Positioned(
                                left: 20,
                                right: 20,
                                top: 12,
                                child: IgnorePointer(
                                  child: _BlockedTileMessage(
                                    blockerCount:
                                        gameState.blockingTileUids.length,
                                  ),
                                ),
                              ),
                            if (_showCombo)
                              IgnorePointer(
                                child: _ComboOverlay(
                                  key: ValueKey(_displayedStreak),
                                  streak: _displayedStreak,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const GameControlDock(),
                  ],
                ),
              ),
            ),
            if (!_showingModalOverGame &&
                (gameState.status == GameStatus.paused ||
                    gameState.status == GameStatus.loadFailed ||
                    gameState.recoveryNeeded)) ...[
              const ModalBarrier(dismissible: false, color: Color(0xb5061427)),
              if (gameState.status == GameStatus.loadFailed)
                GameDialogFrame(
                  title: 'Board Unavailable',
                  closeLabel: 'Leave level',
                  onClose: _leaveGame,
                  child: Column(
                    children: [
                      Text(
                        gameState.loadError ??
                            'We could not prepare this board.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      GamePrimaryButton(
                        label: 'Try Again',
                        icon: Icons.refresh,
                        onPressed: _restartLevel,
                      ),
                      const SizedBox(height: 10),
                      GamePrimaryButton(
                        label: widget.launchConfig.isDeveloperTest
                            ? 'Back to Levels'
                            : 'Back to Home',
                        tone: GameTone.secondary,
                        onPressed: _leaveGame,
                      ),
                    ],
                  ),
                )
              // A rewarded recovery ad may temporarily pause the app.
              // Keep its request mounted until the player returns.
              else if (!gameState.recoveryNeeded)
                _PausedOverlay(
                  onResume: ref.read(gameProvider.notifier).resumeGame,
                  onRestart: _confirmRestart,
                  showHowToPlay: showHowToPlay,
                  onHowToPlay: _openTutorial,
                  onQuit: _confirmQuit,
                )
              else
                _RecoveryOverlay(
                  onRestart: _confirmRestart,
                  onQuit: _confirmQuit,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BlockedTileMessage extends StatelessWidget {
  const _BlockedTileMessage({required this.blockerCount});

  final int blockerCount;

  @override
  Widget build(BuildContext context) {
    final message = blockerCount == 1
        ? 'This tile is blocked by 1 tile'
        : blockerCount > 1
        ? 'This tile is blocked by $blockerCount tiles'
        : 'Open either side of this tile first';
    final banner = Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: SankofaGameTheme.darkPanelDecoration(context.skin, emphasized: true),
        child: Text(
          message,
          style: AppTextStyles.bodySmall.copyWith(
            color: SankofaGameTheme.parchmentLight,
            fontWeight: FontWeight.w700,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return banner;
    return banner.animate().fadeIn(duration: 160.ms).slideY(begin: -0.2);
  }
}

class _RecoveryOverlay extends ConsumerStatefulWidget {
  const _RecoveryOverlay({required this.onRestart, required this.onQuit});
  final VoidCallback onQuit;

  final VoidCallback onRestart;

  @override
  ConsumerState<_RecoveryOverlay> createState() => _RecoveryOverlayState();
}

class _RecoveryOverlayState extends ConsumerState<_RecoveryOverlay> {
  bool _working = false;

  @override
  Widget build(BuildContext context) {
    final game = ref.watch(gameProvider);
    final economy = ref.watch(economyProvider);
    final shuffleCount = economy.boosterCount(BoosterType.shuffle);
    final openPathCount = economy.boosterCount(BoosterType.openPath);

    return GameDialogFrame(
      title: 'No Available Matches',
      closeLabel: 'Leave game',
      onClose: () {
        if (!_working) widget.onQuit();
      },
      child: Column(
        children: [
          const Text(
            'Your progress is safe. Choose a way to open another path.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          if (game.canUndo) ...[
            GamePrimaryButton(
              label: 'Undo last match (free)',
              icon: Icons.undo_rounded,
              onPressed: _working
                  ? null
                  : () => ref.read(gameProvider.notifier).undoLastMatch(),
            ),
            const SizedBox(height: 10),
          ],
          GamePrimaryButton(
            label: shuffleCount > 0
                ? 'Shuffle ($shuffleCount)'
                : 'Watch ad for a Shuffle',
            icon: shuffleCount > 0
                ? Icons.shuffle_rounded
                : Icons.ondemand_video_outlined,
            tone: shuffleCount > 0 ? GameTone.secondary : GameTone.reward,
            onPressed: _working ? null : _shuffle,
          ),
          if (openPathCount > 0) ...[
            const SizedBox(height: 10),
            GamePrimaryButton(
              label: 'Open Path ($openPathCount)',
              icon: Icons.lock_open_rounded,
              tone: GameTone.collection,
              onPressed: _working ? null : _openPath,
            ),
          ],
          const SizedBox(height: 10),
          GamePrimaryButton(
            label: 'Restart level',
            tone: GameTone.danger,
            icon: Icons.refresh,
            onPressed: _working ? null : widget.onRestart,
          ),
        ],
      ),
    );
  }

  Future<void> _shuffle() async {
    setState(() => _working = true);
    final messenger = ScaffoldMessenger.of(context);
    final economy = ref.read(economyProvider);

    if (economy.boosterCount(BoosterType.shuffle) <= 0) {
      final result = await ref
          .read(monetizationProvider.notifier)
          .completeRewardedAd(placement: RewardedPlacement.freeRescueShuffle);
      if (!mounted) return;
      if (!result.completed) {
        setState(() => _working = false);
        messenger.showSnackBar(SnackBar(content: Text(result.message)));
        return;
      }
    }

    final economyNotifier = ref.read(economyProvider.notifier);
    if (await economyNotifier.spendBooster(BoosterType.shuffle)) {
      final recovered = ref.read(gameProvider.notifier).recoverWithShuffle();
      if (!recovered) {
        await economyNotifier.addBooster(
          BoosterType.shuffle,
          1,
          reason: 'recovery_shuffle_refund',
        );
      }
    }
    if (mounted) setState(() => _working = false);
  }

  Future<void> _openPath() async {
    setState(() => _working = true);
    final economyNotifier = ref.read(economyProvider.notifier);
    if (await economyNotifier.spendBooster(BoosterType.openPath)) {
      final recovered = ref.read(gameProvider.notifier).recoverWithOpenPath();
      if (!recovered) {
        await economyNotifier.addBooster(
          BoosterType.openPath,
          1,
          reason: 'recovery_open_path_refund',
        );
      }
    }
    if (mounted) setState(() => _working = false);
  }
}

class _PausedOverlay extends StatelessWidget {
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final bool showHowToPlay;
  final VoidCallback onHowToPlay;
  final VoidCallback onQuit;

  const _PausedOverlay({
    required this.onResume,
    required this.onRestart,
    required this.showHowToPlay,
    required this.onHowToPlay,
    required this.onQuit,
  });

  @override
  Widget build(BuildContext context) {
    return GameDialogFrame(
      title: 'Paused',
      closeLabel: 'Resume game',
      onClose: onResume,
      child: Column(
        children: [
          const QuickPreferences(),
          const SizedBox(height: 18),
          GamePrimaryButton(
            label: 'Resume',
            icon: Icons.play_arrow_rounded,
            onPressed: onResume,
          ),
          const SizedBox(height: 10),
          GamePrimaryButton(
            label: 'Restart Level',
            icon: Icons.refresh_rounded,
            tone: GameTone.secondary,
            onPressed: onRestart,
          ),
          if (showHowToPlay) ...[
            const SizedBox(height: 10),
            GamePrimaryButton(
              label: 'How to Play',
              icon: Icons.school_rounded,
              tone: GameTone.collection,
              onPressed: onHowToPlay,
            ),
          ],
          const SizedBox(height: 10),
          GamePrimaryButton(
            label: 'Exit to Home',
            icon: Icons.home_rounded,
            tone: GameTone.danger,
            onPressed: onQuit,
          ),
        ],
      ),
    );
  }
}

class _ComboOverlay extends StatelessWidget {
  final int streak;
  const _ComboOverlay({super.key, required this.streak});

  String get _label => '${streak}x Combo!';

  int get _bonus => streak >= 5
      ? 100
      : streak == 4
      ? 50
      : streak == 3
      ? 25
      : 0;

  @override
  Widget build(BuildContext context) {
    final banner = Align(
      alignment: Alignment.topCenter,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
        decoration: BoxDecoration(
          color: AppColors.panelFill.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: AppColors.archiveGoldDeep, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadowWarm.withValues(alpha: 0.20),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _label,
              style: AppTextStyles.archiveDisplayMedium.copyWith(
                color: AppColors.archiveGoldDeep,
                fontSize: 19,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '+$_bonus bonus',
              style: AppTextStyles.archiveDisplaySmall.copyWith(
                color: AppColors.archiveInkLight,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return banner;
    return banner
        .animate()
        .scale(
          begin: const Offset(.2, .2),
          end: const Offset(1, 1),
          duration: 280.ms,
          curve: Curves.elasticOut,
        )
        .shake(hz: 4, duration: 220.ms)
        .then(delay: 620.ms)
        .fade(begin: 1, end: 0, duration: 480.ms);
  }
}
