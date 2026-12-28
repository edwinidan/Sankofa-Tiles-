import 'dart:async';

import 'package:flutter/material.dart';
import 'widgets/combo_celebration.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/game_state.dart';
import '../../models/game_launch_config.dart';
import '../../core/economy/economy_models.dart';
import '../../core/scoring/combo.dart';
import '../../core/monetization/monetization_models.dart';
import '../../core/utils/haptic_service.dart';
import '../../core/utils/audio_service.dart';
import '../../core/utils/analytics_service.dart';
import '../../providers/game_provider.dart';
import '../../providers/economy_provider.dart';
import '../../providers/monetization_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/settings_provider.dart';
import '../../core/theme/game_skin.dart';
import '../../core/theme/game_menu_theme.dart';
import '../../widgets/game_menu_components.dart';
import '../../widgets/tile_back.dart';
import '../settings/widgets/settings_controls.dart';
import 'widgets/board_widget.dart';
import 'widgets/tile_tray.dart';
import 'widgets/tile_widget.dart' show TrayFlight;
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
  Timer? _comboTimer, _praiseTimer, _voiceTimer, _legacyImpact;
  String? _praise;
  int _litStreak = 0;
  bool _holdingExtra = false;
  bool _finalImpact = false;
  Timer? _voiceCooldown;
  final _trayKey = GlobalKey();
  final _flying = <TrayFlight>[];
  final _strikes = <TrayFlight>[];
  TrayFlight? _landed;
  VoidCallback? _showTrayResult;
  void _finishStrike(TrayFlight flight) {
    setState(() => _strikes.remove(flight));
    if (_strikes.isEmpty) {
      _showTrayResult?.call();
      _showTrayResult = null;
    }
  }

  // Keep quick taps in order across a pending match.
  Iterable<TrayFlight> get _visibleStrikes sync* {
    for (final flight in _strikes) {
      yield flight;
      if (flight.matches && _flying.contains(flight)) {
        break;
      }
    }
  }

  void _trayImpact(int streak, {required bool finalPair, bool clear = false}) {
    final game = ref.read(gameProvider);
    if (game.status != GameStatus.playing && game.status != GameStatus.won) {
      return;
    }
    _audioService.playMatch(streak);
    if (finalPair) {
      _audioService.playWin();
      _fireWinHaptic();
    } else {
      HapticService.sequence(
        ref.read(settingsProvider).hapticIntensity,
        streak % 5 == 0 ? [0, 65, 155] : [0, 55],
      );
    }
    _celebrate(streak, finalPair: finalPair, clear: clear);
  }

  void _clearCelebration() {
    _comboTimer?.cancel();
    _praiseTimer?.cancel();
    _voiceTimer?.cancel();
    _legacyImpact?.cancel();
    _displayedStreak = _milestone = 0;
    _finalImpact = false;
    _praise = null;
  }

  // Started by the collision itself. A queued tap must not announce its
  // combo while the previous pair is still travelling to the tray.
  void _celebrate(int streak, {required bool finalPair, bool clear = false}) {
    final cheer = ComboCheer.forRun(streak, finalPair: finalPair);
    _comboTimer?.cancel();
    setState(() {
      _litStreak = streak;
      _displayedStreak = streak >= 2 ? streak : 0;
      _finalImpact = finalPair;
      if (cheer != null) _milestone = streak;
      if (cheer != null || clear) {
        _praise = cheer == null ? 'Perfect clear!' : '${cheer.title}!';
      }
    });
    if (cheer != null || clear) {
      _praiseTimer?.cancel();
      _praiseTimer = Timer(const Duration(milliseconds: 1300), () {
        if (mounted) setState(() => _praise = null);
      });
    }
    if (cheer != null && _voiceCooldown == null) {
      _voiceTimer?.cancel();
      _voiceTimer = Timer(const Duration(milliseconds: 160), () {
        if (!mounted || ref.read(gameProvider).status == GameStatus.paused) {
          return;
        }
        _voiceCooldown = Timer(const Duration(milliseconds: 1850), () {
          _voiceCooldown = null;
        });
        unawaited(_audioService.playCheer(cheer));
      });
    }
    if (finalPair) return;
    _comboTimer = Timer(ComboCelebration.duration, () {
      if (!mounted) return;
      setState(() {
        _displayedStreak = 0;
        _milestone = 0;
      });
    });
  }

  void _arrive(TrayFlight flight) {
    if (!_flying.contains(flight)) return;
    setState(() {
      _flying.remove(flight);

      if (_landed == flight) _landed = null;
    });
    if (flight.matches) {
      final empty = flight.before.length == 1;
      _trayImpact(
        flight.streak,
        finalPair: flight.finalPair,
        clear: empty && _holdingExtra,
      );
      _holdingExtra = !empty;
      if (ref.read(gameProvider).currentStreak == 0) _litStreak = 0;
    } else {
      if (flight.before.isNotEmpty) _holdingExtra = true;
      _finishStrike(flight);
    }
  }

  int _displayedStreak = 0;
  int _milestone = 0;
  late final Stopwatch _levelLoadStopwatch;
  late final AudioService _audioService;
  late final Timer _gameTimer;
  bool _reportedReadyFrame = false;
  bool _pausedForLifecycle = false;
  bool _showingModalOverGame = false;
  bool _readingFaceDownTip = false;

  Future<void> _introduceFaceDownTiles() async {
    final game = ref.read(gameProvider);
    if (widget.launchConfig.isDeveloperTest ||
        !game.trayMode ||
        !game.tiles.any((tile) => !tile.isMatched && tile.isCovered)) {
      return;
    }
    final storage = ref.read(storageServiceProvider);
    if (storage.faceDownTipSeen) return;
    _readingFaceDownTip = true;
    final style = ref.read(settingsProvider).tileStyle;
    await showGamePanel<void>(
      context: context,
      title: 'Face-down tiles',
      closeLabel: 'Close tip',
      builder: (dialog) => Column(
        children: [
          TileBackWidget(style: style),
          const SizedBox(height: 12),
          const Text(
            'Tap a free face-down tile to peek. Tap it again to collect it. '
            'Tap another tile to hide the first one. Peeking costs no moves or tray slots.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          GamePrimaryButton(
            label: 'Got it',
            onPressed: () => Navigator.pop(dialog),
          ),
        ],
      ),
    );
    _readingFaceDownTip = false;
    await storage.markFaceDownTipSeen();
  }

  Future<void> _leaveGame() async {
    if (!widget.launchConfig.isDeveloperTest) {
      await ref
          .read(storageServiceProvider)
          .saveActiveGame(ref.read(gameProvider));
    }
    if (!mounted) return;
    AnalyticsService.gameplay('level_suspended', ref.read(gameProvider), {
      'reason': 'home',
    });
    ref.read(gameProvider.notifier).leaveGame();
    context.go(widget.launchConfig.isDeveloperTest ? '/developer/levels' : '/');
  }

  void _restartLevel() {
    _reportedReadyFrame = false;
    _levelLoadStopwatch
      ..reset()
      ..start();
    ref
        .read(gameProvider.notifier)
        .startLevel(
          widget.levelId,
          DifficultyMode.relaxed,
          source: 'restart',
          replacing: ref.read(gameProvider),
          isDeveloperTest: widget.launchConfig.isDeveloperTest,
        );
    unawaited(_introduceFaceDownTiles());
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
      showGoldRim: false,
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
    bool showGoldRim = true,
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
          showGoldRim: showGoldRim,
          tone: GameTone.secondary,
          onPressed: () => Navigator.pop(dialog, false),
        ),
        const SizedBox(height: 10),
        GamePrimaryButton(
          label: action,
          showGoldRim: showGoldRim,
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

  void _openGameSettings() {
    if (_showingModalOverGame ||
        ref.read(gameProvider).status != GameStatus.playing) {
      return;
    }
    AnalyticsService.logSettingsOpened('game');
    ref.read(gameProvider.notifier).pauseGame();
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
    _clearCelebration();
    _voiceCooldown?.cancel();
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
        AnalyticsService.gameplay('level_suspended', game, {
          'reason': 'background',
        });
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
    _gameTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_readingFaceDownTip) ref.read(gameProvider.notifier).tickSecond();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint(
        '[LEVEL_LOAD] level=${widget.levelId} first game screen frame took '
        '${_levelLoadStopwatch.elapsedMilliseconds} ms',
      );
      final notifier = ref.read(gameProvider.notifier);
      final saved = widget.launchConfig.isDeveloperTest
          ? null
          : ref.read(storageServiceProvider).getActiveGame();
      final restored =
          widget.launchConfig.resumeSavedGame &&
          saved != null &&
          saved.levelId == widget.levelId &&
          notifier.restoreSavedGame(saved.toGameState());
      if (!restored) {
        if (widget.launchConfig.resumeSavedGame &&
            !widget.launchConfig.isDeveloperTest) {
          AnalyticsService.logRestoreMiss(widget.levelId);
        }
        notifier.startLevel(
          widget.levelId,
          widget.launchConfig.isDeveloperTest
              ? widget.launchConfig.difficulty
              : DifficultyMode.relaxed,
          replacing: saved?.toGameState(),
          source: widget.launchConfig.resumeSavedGame
              ? 'resume_fallback'
              : widget.launchConfig.entryPath,
          isDeveloperTest: widget.launchConfig.isDeveloperTest,
        );
      }
      unawaited(_introduceFaceDownTiles());
    });
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameProvider);
    final showHowToPlay = ref.watch(progressProvider).shouldShowHowToPlayPrompt;
    if (!_reportedReadyFrame && gameState.status == GameStatus.playing) {
      _reportedReadyFrame = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            gameState.attemptId != ref.read(gameProvider).attemptId) {
          return;
        }
        _levelLoadStopwatch.stop();
        AnalyticsService.gameplay('board_ready', gameState, {
          'elapsed_ms': _levelLoadStopwatch.elapsedMilliseconds,
        });
        debugPrint(
          '[LEVEL_LOAD] level=${widget.levelId} first ready frame took '
          '${_levelLoadStopwatch.elapsedMilliseconds} ms',
        );
      });
    }

    ref.listen<GameState>(gameProvider, (prev, next) {
      if (prev != null &&
          (prev.attemptId != next.attemptId ||
              next.moves < prev.moves ||
              next.shufflesUsed != prev.shufflesUsed ||
              (next.currentStreak == 0 && prev.currentStreak > 0))) {
        _clearCelebration();
        _litStreak = next.currentStreak;
        _holdingExtra = next.tray.length >= 2;
      }
      if (next.trayMode && prev != null) {
        if (next.moves < prev.moves ||
            next.moves == 0 ||
            next.shufflesUsed != prev.shufflesUsed) {
          _landed = null;
          _showTrayResult = null;
          _flying.clear();
          _strikes.clear();
        } else if (next.moves > prev.moves && _flying.isEmpty) {
          // Reduced motion skips the flight and resolves on the tap.
          if (next.tray.length < prev.tray.length) {
            _trayImpact(
              next.currentStreak,
              finalPair: next.hasWon,
              clear: next.tray.isEmpty && _holdingExtra,
            );
            _holdingExtra = next.tray.isNotEmpty;
          } else if (next.tray.length >= 2) {
            _holdingExtra = true;
          }
        }
      }
      if (next.attemptId == prev?.attemptId &&
          next.automaticRefreshes > (prev?.automaticRefreshes ?? 0)) {
        AnalyticsService.gameplay('board_refreshed', next);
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
        if (next.status == GameStatus.won || next.status == GameStatus.lost) {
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
          if (!next.trayMode) _fireWinHaptic();
        } else {
          _fireLostHaptic();
        }
        final capturedNext = next;
        void showResult() {
          if (!mounted) return;
          // ignore: use_build_context_synchronously
          context.go(
            '/result',
            extra: GameResultConfig(
              gameState: capturedNext,
              launchConfig: widget.launchConfig,
            ),
          );
        }

        if (next.trayMode &&
            _strikes.isNotEmpty &&
            next.status == GameStatus.won) {
          _showTrayResult = showResult;
        } else {
          final animatedWin =
              next.status == GameStatus.won &&
              next.pendingMatchAnimations.isNotEmpty &&
              !MediaQuery.disableAnimationsOf(context);
          Future.delayed(
            animatedWin
                ? PendingMatchAnimation.lifetime
                : const Duration(milliseconds: 600),
            showResult,
          );
        }
      }

      if (!next.trayMode &&
          prev != null &&
          next.currentStreak >= 2 &&
          next.currentStreak == prev.currentStreak + 1 &&
          next.moves == prev.moves + 1 &&
          next.pendingMatchAnimations.isNotEmpty) {
        _legacyImpact?.cancel();
        _legacyImpact = Timer(PendingMatchAnimation.impact, () {
          if (mounted && ref.read(gameProvider).status != GameStatus.paused) {
            _celebrate(next.currentStreak, finalPair: next.hasWon);
          }
        });
      }
    });

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (gameState.status == GameStatus.paused &&
            !gameState.recoveryNeeded) {
          ref.read(gameProvider.notifier).resumeGame();
        } else {
          unawaited(_confirmQuit());
        }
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
                      tray: gameState.trayMode
                          ? TileTray(
                              _flying.isEmpty
                                  ? gameState
                                  : gameState.copyWith(
                                      tray: _flying.first.before,
                                    ),
                              key: _trayKey,
                              streak: _litStreak,
                              landed: _landed,
                            )
                          : null,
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
                                    child: NotificationListener<TrayFlight>(
                                      onNotification: (flight) {
                                        setState(() {
                                          _flying.add(flight);
                                          _strikes.add(flight);
                                        });
                                        return true;
                                      },
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          top: gameState.trayMode
                                              ? (MediaQuery.sizeOf(
                                                          context,
                                                        ).height <
                                                        670
                                                    ? 24
                                                    : 40)
                                              : 0,
                                        ),
                                        child: BoardWidget(
                                          key: ValueKey(widget.levelId),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (gameState.trayMode &&
                        widget.launchConfig.isDeveloperTest)
                      const TrayControls()
                    else
                      const GameControlDock(),
                  ],
                ),
              ),
            ),
            if (gameState.status == GameStatus.playing ||
                gameState.status == GameStatus.won)
              Positioned.fill(
                child: IgnorePointer(
                  child: StreakLight(
                    streak: _litStreak,
                    // The earned combo persists while the player thinks.
                    // Only the short celebration should animate the edges.
                    active: _displayedStreak > 0 || _finalImpact,
                    finalPair: _finalImpact,
                  ),
                ),
              ),
            for (final flight in _visibleStrikes)
              TrayStrike(
                key: ObjectKey(flight),
                flight: flight,
                rack: _trayKey,
                landed: flight == _landed || !_flying.contains(flight),
                onLanding: () => setState(() => _landed = flight),
                onArrival: () => _arrive(flight),
                onFinished: () => _finishStrike(flight),
              ),
            if (gameState.status != GameStatus.paused &&
                (_displayedStreak > 0 || _praise != null))
              Positioned.fill(
                top:
                    MediaQuery.paddingOf(context).top +
                    (gameState.trayMode
                        ? (MediaQuery.sizeOf(context).height < 670 ? 66 : 61)
                        : 69),
                child: IgnorePointer(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_displayedStreak > 0)
                        ComboCelebration(
                          key: ValueKey(_displayedStreak),
                          streak: _displayedStreak,
                        ),
                      if (_praise != null)
                        ComboPraise(
                          key: ValueKey(_praise),
                          text: _praise!,
                          finalPair: _finalImpact,
                        ),
                    ],
                  ),
                ),
              ),
            if (_milestone > 0 &&
                !MediaQuery.disableAnimationsOf(context) &&
                gameState.status != GameStatus.paused)
              IgnorePointer(
                child: MilestoneGlow(
                  key: ValueKey(_milestone),
                  streak: _milestone,
                  finalPair: _finalImpact,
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

class _RecoveryOverlay extends ConsumerStatefulWidget {
  const _RecoveryOverlay({required this.onRestart, required this.onQuit});
  final VoidCallback onQuit;

  final VoidCallback onRestart;

  @override
  ConsumerState<_RecoveryOverlay> createState() => _RecoveryOverlayState();
}

class _RecoveryOverlayState extends ConsumerState<_RecoveryOverlay> {
  bool _offerReported = false;
  bool _working = false;

  @override
  Widget build(BuildContext context) {
    final game = ref.watch(gameProvider);
    final economy = ref.watch(economyProvider);
    final shuffleCount = economy.boosterCount(BoosterType.shuffle);
    final openPathCount = economy.boosterCount(BoosterType.openPath);
    if (!_offerReported && shuffleCount == 0) {
      _offerReported = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          AnalyticsService.offerShown(RewardedPlacement.freeRescueShuffle.name);
        }
      });
    }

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

  const _PausedOverlay({
    required this.onResume,
    required this.onRestart,
    required this.showHowToPlay,
    required this.onHowToPlay,
  });

  @override
  Widget build(BuildContext context) {
    return GameDialogFrame(
      title: 'Paused',
      closeLabel: 'Close',
      onClose: onResume,
      child: Column(
        children: [
          const GamePreferences(inGame: true),
          const SizedBox(height: 10),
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
        ],
      ),
    );
  }
}
