import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/game_state.dart';
import '../models/tile_model.dart';
import '../core/constants/layout_data.dart';
import '../core/constants/tile_data.dart';
import '../core/constants/level_data.dart';
import '../core/scoring/level_scoring.dart';
import '../core/utils/analytics_service.dart';
import '../core/utils/audio_service.dart';
import '../core/utils/board_solver.dart';
import '../core/utils/face_down_tiles.dart';
import '../core/utils/tray_move.dart';
import '../core/utils/crash_reporting_service.dart';
import '../core/utils/haptic_service.dart';
import 'settings_provider.dart';

final audioServiceProvider = Provider<AudioService>((ref) {
  final settings = ref.read(settingsProvider);
  final service = AudioService(
    tileStyle: settings.tileStyle,
    sound: settings.soundEnabled,
    voice: settings.comboVoiceEnabled,
    music: settings.musicEnabled,
    musicVolume: settings.musicVolume,
  );

  // Keep AudioService in sync whenever the user changes settings.
  ref.listen<SettingsState>(settingsProvider, (prev, next) {
    service.tileStyle = next.tileStyle;
    if (prev?.comboVoiceEnabled != next.comboVoiceEnabled) {
      service.setVoiceEnabled(next.comboVoiceEnabled);
    }
    if (prev?.soundEnabled != next.soundEnabled) {
      service.setSoundEnabled(next.soundEnabled);
    }
    if (prev?.musicEnabled != next.musicEnabled) {
      service.setMusicEnabled(next.musicEnabled);
    }
    if (prev?.musicVolume != next.musicVolume) {
      service.setMusicVolume(next.musicVolume);
    }
  });

  ref.onDispose(service.dispose);
  return service;
});

final developerTrayProvider = StateProvider<bool>((ref) => false);

final gameProvider = StateNotifierProvider<GameNotifier, GameState>((ref) {
  final audio = ref.watch(audioServiceProvider);
  return GameNotifier(audio, ref);
});

class GameNotifier extends StateNotifier<GameState> {
  final AudioService _audio;
  final Ref _ref;
  final int _reverseSolvedAttempts;
  bool _isDeveloperTest = false;
  String? _loadingId;
  int _matchAnimationSequence = 0;
  _UndoSnapshot? _undoSnapshot;

  GameNotifier(
    this._audio,
    this._ref, {
    int reverseSolvedAttempts = _maxReverseSolvedAttempts,
  }) : _reverseSolvedAttempts = reverseSolvedAttempts,
       super(GameState.initial());

  @visibleForTesting
  void replaceStateForTesting(GameState testState) {
    state = testState;
    _undoSnapshot = null;
  }

  bool restoreSavedGame(GameState savedState) {
    if (savedState.tiles.isEmpty || savedState.hasWon) return false;
    _isDeveloperTest = false;
    _undoSnapshot = null;
    state = savedState.copyWith(
      attemptId: savedState.attemptId ?? AnalyticsService.newId(),
      status: GameStatus.playing,
      canUndo: false,
      recoveryNeeded: false,
      clearSelectedTile: true,
      clearBlockedTile: true,
      pendingScorePops: const [],
      pendingMatchAnimations: const [],
    );
    AnalyticsService.gameplay('level_resumed', state, {
      'legacy_save': savedState.attemptId == null,
    });
    _audio.startBackgroundMusic();
    _audio.prepareBoard(state.tiles.map((t) => t.def));
    _checkStuck();
    return true;
  }

  HapticIntensity get _hapticIntensity =>
      _ref.read(settingsProvider).hapticIntensity;

  static const _maxGenerationAttempts = 12;
  static const _maxReverseSolvedAttempts = 100;
  static const _reverseSolvedTileThreshold = 40;
  static const _maxShuffleAttempts = 80;
  static const _generationSearchNodes = 6000;
  static const _moveSearchNodes = 50000;

  void startLevel(
    int levelId,
    DifficultyMode difficulty, {
    bool isDeveloperTest = false,
    String source = 'new',
    GameState? replacing,
  }) {
    _isDeveloperTest = isDeveloperTest;
    _undoSnapshot = null;
    final totalStopwatch = Stopwatch()..start();
    debugPrint('[LEVEL_LOAD] level=$levelId start');

    final levelDef = getLevelById(levelId);
    _loadingId = isDeveloperTest ? null : AnalyticsService.newId();
    if (_loadingId != null) {
      AnalyticsService.boardLoad(
        'board_requested',
        _loadingId!,
        levelId,
        difficulty.name,
        source: source,
      );
    }
    if (levelDef == null) {
      _handleLevelLoadFailure(levelId, difficulty, totalStopwatch);
      return;
    }

    // Build the configured symbol multiset for this level.
    final tileModelStopwatch = Stopwatch()..start();
    final symbolDeck = _buildSymbolDeck(levelDef);
    if (symbolDeck.isEmpty || symbolDeck.length != levelDef.tileCount) {
      _handleLevelLoadFailure(levelId, difficulty, totalStopwatch);
      return;
    }
    debugPrint(
      '[LEVEL_LOAD] level=$levelId prepareTileDefinitions took '
      '${tileModelStopwatch.elapsedMilliseconds} ms',
    );

    var attemptsUsed = 0;
    var usedFallback = false;
    var generationStrategy = 'random';
    var solverMilliseconds = 0;
    var solverNodes = 0;
    List<TileModel>? tiles;

    final generationStopwatch = Stopwatch()..start();
    try {
      if (levelDef.tileCount >= _reverseSolvedTileThreshold) {
        generationStrategy = 'reverseSolved';
        tiles = _buildReverseSolvedBoard(symbolDeck, levelDef.layout);
      } else {
        for (var attempt = 1; attempt <= _maxGenerationAttempts; attempt++) {
          attemptsUsed = attempt;
          final candidate = _buildRandomBoard(symbolDeck, levelDef.layout);
          final profile = BoardSolver.profileSolvability(
            candidate,
            maxSearchNodes: _generationSearchNodes,
          );
          solverMilliseconds += profile.elapsed.inMilliseconds;
          solverNodes += profile.nodesVisited;
          if (profile.isSolvable) {
            tiles = candidate;
            break;
          }
        }

        if (tiles == null) {
          usedFallback = true;
          generationStrategy = 'reverseSolved';
          tiles = _buildReverseSolvedBoard(symbolDeck, levelDef.layout);
        }
      }

      generationStopwatch.stop();
      debugPrint(
        '[LEVEL_LOAD] level=$levelId generateBoard took '
        '${generationStopwatch.elapsedMilliseconds} ms',
      );
      debugPrint(
        '[LEVEL_LOAD] level=$levelId solvability checks took '
        '$solverMilliseconds ms nodes=$solverNodes attempts=$attemptsUsed '
        'strategy=$generationStrategy fallback=$usedFallback',
      );

      if (tiles == null) {
        _handleLevelLoadFailure(levelId, difficulty, totalStopwatch);
        return;
      }

      final finalProfile = BoardSolver.profileSolvability(tiles);
      debugPrint(
        '[LEVEL_LOAD] level=$levelId final solvability check took '
        '${finalProfile.elapsed.inMilliseconds} ms '
        'nodes=${finalProfile.nodesVisited} solvable=${finalProfile.isSolvable}',
      );
      if (!finalProfile.isSolvable) {
        _handleLevelLoadFailure(levelId, difficulty, totalStopwatch);
        return;
      }

      final trayMode = !isDeveloperTest || _ref.read(developerTrayProvider);

      final stateStopwatch = Stopwatch()..start();
      if (!isDeveloperTest &&
          replacing != null &&
          (replacing.status == GameStatus.playing ||
              replacing.status == GameStatus.paused)) {
        AnalyticsService.gameplay('level_abandoned', replacing, {
          'reason': source == 'restart' ? 'restart' : 'replaced',
        });
      }
      state = GameState(
        attemptId: _loadingId,
        tiles: trayMode ? dealFaceDownTiles(levelId, tiles) : tiles,
        trayMode: trayMode,
        status: GameStatus.playing,
        difficulty: difficulty,
        score: 0,
        moves: 0,
        hintsUsed: 0,
        secondsElapsed: 0,
        levelId: levelId,
      );
      if (!_isDeveloperTest) {
        AnalyticsService.gameplay('level_started', state, {
          'entry_path': source,
          'load_ms': totalStopwatch.elapsedMilliseconds,
        });
      }
      stateStopwatch.stop();
      debugPrint(
        '[LEVEL_LOAD] level=$levelId state update took '
        '${stateStopwatch.elapsedMilliseconds} ms',
      );

      _audio.startBackgroundMusic();
      _audio.prepareBoard(state.tiles.map((t) => t.def));
      totalStopwatch.stop();
      debugPrint(
        '[LEVEL_LOAD] level=$levelId total took '
        '${totalStopwatch.elapsedMilliseconds} ms',
      );
    } catch (error, stackTrace) {
      debugPrint('[LEVEL_LOAD] level=$levelId failed: $error\n$stackTrace');
      CrashReportingService.recordNonFatal(
        error,
        stackTrace,
        reason: 'Unexpected level startup exception',
      );
      _handleLevelLoadFailure(levelId, difficulty, totalStopwatch);
    }
  }

  void _handleLevelLoadFailure(
    int levelId,
    DifficultyMode difficulty,
    Stopwatch totalStopwatch,
  ) {
    totalStopwatch.stop();
    debugPrint(
      '[LEVEL_LOAD] level=$levelId failed safely after '
      '${totalStopwatch.elapsedMilliseconds} ms',
    );
    if (!_isDeveloperTest) {
      AnalyticsService.boardLoad(
        'board_load_failed',
        _loadingId!,
        levelId,
        difficulty.name,
        elapsed: totalStopwatch.elapsedMilliseconds,
      );
    }
    CrashReportingService.recordNonFatal(
      StateError('Board generation failed for level $levelId'),
      StackTrace.current,
      reason: 'Board generation load failure',
    );
    state = GameState(
      tiles: const [],
      status: GameStatus.loadFailed,
      difficulty: difficulty,
      score: 0,
      moves: 0,
      hintsUsed: 0,
      secondsElapsed: 0,
      levelId: levelId,
      loadError: 'We could not prepare this board. Please try again.',
    );
  }

  List<TileDefinition> _buildSymbolDeck(LevelDefinition levelDef) {
    final copyCounts = levelDef.symbolCopyCounts;
    final ids = levelDef.tileIds;
    final defsById = {for (final def in kAllTiles) def.id: def};
    final deck = <TileDefinition>[];
    for (var i = 0; i < ids.length; i++) {
      final def = defsById[ids[i]];
      if (def == null) continue;
      deck.addAll(List.filled(copyCounts[i], def));
    }
    deck.shuffle();
    return deck;
  }

  List<TileModel> _buildRandomBoard(
    List<TileDefinition> symbolDeck,
    List<TilePosition> layout,
  ) {
    final finalDefs = [...symbolDeck]..shuffle();
    final safeLength = layout.length.clamp(0, finalDefs.length);

    return List.generate(
      safeLength,
      (i) => TileModel(
        def: finalDefs[i],
        row: layout[i].row,
        col: layout[i].col,
        layer: layout[i].layer,
      ),
    );
  }

  List<TileModel>? _buildReverseSolvedBoard(
    List<TileDefinition> symbolDeck,
    List<TilePosition> layout,
  ) {
    final seedDef = symbolDeck.first;
    final rng = Random();
    final pairDefs = _pairDefinitionsFromDeck(symbolDeck);

    for (var attempt = 1; attempt <= _reverseSolvedAttempts; attempt++) {
      var remaining = [
        for (final position in layout)
          TileModel(
            def: seedDef,
            row: position.row,
            col: position.col,
            layer: position.layer,
          ),
      ];
      final removalOrder = <({int row, int col, int layer})>[];

      while (remaining.isNotEmpty) {
        final freeTiles = BoardSolver.getFreeTiles(remaining)..shuffle(rng);
        if (freeTiles.length < 2) break;

        final first = freeTiles[0];
        final second = freeTiles[1];
        removalOrder.add((row: first.row, col: first.col, layer: first.layer));
        removalOrder.add((
          row: second.row,
          col: second.col,
          layer: second.layer,
        ));

        remaining = remaining
            .where((tile) => tile.uid != first.uid && tile.uid != second.uid)
            .toList();
      }

      if (remaining.isNotEmpty) continue;

      final shuffledPairs = [...pairDefs]..shuffle(rng);
      final tiles = <TileModel>[];
      for (var i = 0; i < shuffledPairs.length; i++) {
        final def = shuffledPairs[i];
        final first = removalOrder[i * 2];
        final second = removalOrder[i * 2 + 1];
        tiles
          ..add(
            TileModel(
              def: def,
              row: first.row,
              col: first.col,
              layer: first.layer,
            ),
          )
          ..add(
            TileModel(
              def: def,
              row: second.row,
              col: second.col,
              layer: second.layer,
            ),
          );
      }

      debugPrint(
        'Used reverse-solved board generation in $attempt attempt(s).',
      );
      return tiles;
    }

    debugPrint(
      'Reverse-solved generation exhausted $_reverseSolvedAttempts attempt(s).',
    );
    return null;
  }

  List<TileDefinition> _pairDefinitionsFromDeck(List<TileDefinition> deck) {
    final counts = <String, ({TileDefinition def, int count})>{};
    for (final def in deck) {
      final current = counts[def.id];
      counts[def.id] = (def: def, count: (current?.count ?? 0) + 1);
    }

    final pairs = <TileDefinition>[];
    for (final entry in counts.values) {
      if (entry.count.isOdd) {
        throw StateError('Symbol ${entry.def.id} has odd count ${entry.count}');
      }
      pairs.addAll(List.filled(entry.count ~/ 2, entry.def));
    }
    return pairs;
  }

  void selectTile(String uid) {
    if (state.status != GameStatus.playing) return;
    if (state.animatingMatchedTileIds.contains(uid)) return;

    if (state.tiles.any((tile) => tile.isHinted)) {
      state = state.copyWith(
        tiles: state.tiles
            .map(
              (tile) => tile.isHinted ? tile.copyWith(isHinted: false) : tile,
            )
            .toList(),
      );
    }

    final tile = state.tiles.firstWhere(
      (t) => t.uid == uid,
      orElse: () => throw StateError('Tile not found'),
    );
    if (tile.isMatched) return;

    // Mahjong rule: tile must be free (not covered, one side open)
    if (!state.freeTileUids.contains(uid)) {
      final blockingUids = BoardSolver.blockingTileUids(tile, state.tiles);
      HapticService.denied(_hapticIntensity);
      _audio.playBlocked();
      state = state.copyWith(
        tiles: state.tiles.map((candidate) {
          if (candidate.uid == uid || blockingUids.contains(candidate.uid)) {
            return candidate.copyWith(isMismatched: true);
          }
          return candidate;
        }).toList(),
        blockedTileUid: uid,
        blockingTileUids: blockingUids,
      );
      Future.delayed(const Duration(milliseconds: 1100), () {
        if (!mounted || state.blockedTileUid != uid) return;
        state = state.copyWith(
          tiles: state.tiles.map((candidate) {
            if (candidate.uid == uid || blockingUids.contains(candidate.uid)) {
              return candidate.copyWith(isMismatched: false);
            }
            return candidate;
          }).toList(),
          clearBlockedTile: true,
        );
      });
      return;
    }

    if (!state.trayMode && state.selectedTileUid == uid) {
      _audio.playDeselect();
    } else {
      _audio.playTileTap(tile.def);
    }
    if (state.trayMode) {
      if (tile.isCovered) {
        state = state.copyWith(
          tiles: _hidePeekedTiles(state.tiles)
              .map(
                (candidate) => candidate.uid == uid
                    ? candidate.copyWith(
                        isPeeked: true,
                        visibility: TileVisibility.revealed,
                      )
                    : candidate,
              )
              .toList(),
        );
        return;
      }
      _collectTile(tile);
      return;
    }

    if (tile.isCovered && state.selectedTileUid == null) {
      state = state.copyWith(
        tiles: _updateTile(
          uid,
          isSelected: true,
          isPeeked: true,
          visibility: TileVisibility.revealed,
        ),
        selectedTileUid: uid,
      );
      return;
    }

    if (!tile.isRevealed && !tile.isCovered) return;

    // No tile selected yet
    if (state.selectedTileUid == null) {
      state = state.copyWith(
        tiles: _updateTile(uid, isSelected: true),
        selectedTileUid: uid,
      );
      return;
    }

    // Same tile tapped — deselect
    if (state.selectedTileUid == uid) {
      state = state.copyWith(
        tiles: _hidePeekedTiles(
          _updateTile(uid, isSelected: false),
          onlyTileUids: {uid},
        ),
        clearSelectedTile: true,
      );
      return;
    }

    // Two different tiles selected
    final firstUid = state.selectedTileUid!;
    final firstTile = state.tiles.firstWhere((t) => t.uid == firstUid);
    final secondTile = tile;

    final updatedTiles = _updateTile(
      uid,
      isSelected: true,
      isPeeked: tile.isCovered ? true : null,
      visibility: tile.isCovered ? TileVisibility.revealed : null,
    );

    if (firstTile.def.id == secondTile.def.id) {
      _undoSnapshot = _UndoSnapshot.fromState(state);
      final matchedTiles = updatedTiles.map((t) {
        if (t.uid == firstUid || t.uid == uid) {
          return t.copyWith(
            isMatched: true,
            isSelected: false,
            isHinted: false,
            isPeeked: false,
          );
        }
        return t;
      }).toList();

      final newStreak = state.currentStreak + 1;
      final matchAnimationId = _matchAnimationSequence++;
      final matchAnimationStyle = matchAnimationId % 4 == 3
          ? MatchAnimationStyle.secondHitsFirst
          : MatchAnimationStyle.directCollision;
      final points = pairScore + comboBonusForStreak(newStreak);

      state = state.copyWith(
        tiles: matchedTiles,
        score: state.score + points,
        moves: state.moves + 1,
        clearSelectedTile: true,
        currentStreak: newStreak,
        bestStreak: newStreak > state.bestStreak ? newStreak : state.bestStreak,
        pendingScorePops: [
          (row: firstTile.row, col: firstTile.col, layer: firstTile.layer),
          (row: secondTile.row, col: secondTile.col, layer: secondTile.layer),
        ],
        pendingMatchAnimations: [
          ...state.pendingMatchAnimations,
          PendingMatchAnimation(
            id: matchAnimationId,
            points: points,
            firstTileUid: firstUid,
            secondTileUid: uid,
            style: matchAnimationStyle,
          ),
        ],
        canUndo: true,
        recoveryNeeded: false,
      );

      final finalPair = state.hasWon;
      Future.delayed(PendingMatchAnimation.impact, () {
        if (!mounted ||
            !state.pendingMatchAnimations.any(
              (match) => match.id == matchAnimationId,
            )) {
          return;
        }
        if (!finalPair) {
          HapticService.smash(_hapticIntensity, milestone: newStreak % 5 == 0);
        }
        _audio.playMatch(newStreak);
        if (finalPair) _audio.playWin();
      });

      _debugFinalTileState();
      _checkWin();
      _checkStuck();

      Future.delayed(PendingMatchAnimation.lifetime, () {
        if (!mounted) return;
        state = state.copyWith(
          pendingScorePops: const [],
          pendingMatchAnimations: state.pendingMatchAnimations
              .where((animation) => animation.id != matchAnimationId)
              .toList(),
        );
      });
    } else {
      // No match — sharp "denied" slam
      HapticService.denied(_hapticIntensity);
      _audio.playNoMatch();

      final mismatchedTiles = updatedTiles.map((t) {
        if (t.uid == firstUid || t.uid == uid) {
          return t.copyWith(isMismatched: true);
        }
        return t;
      }).toList();

      state = state.copyWith(
        tiles: mismatchedTiles,
        moves: state.moves + 1,
        clearSelectedTile: true,
        currentStreak: 0,
      );

      Future.delayed(const Duration(milliseconds: 600), () {
        if (!mounted) return;
        final deselected = state.tiles.map((t) {
          if (t.uid == firstUid || t.uid == uid) {
            return t.copyWith(isSelected: false, isMismatched: false);
          }
          return t;
        }).toList();
        state = state.copyWith(
          tiles: _hidePeekedTiles(deselected, onlyTileUids: {firstUid, uid}),
        );
        _checkStuck();
      });
    }
  }

  void _collectTile(TileModel tile) {
    if (state.trayFull || tile.isHidden) return;
    _undoSnapshot = _UndoSnapshot.fromState(state);
    final before = state.tray.length;
    state = collectTrayTile(
      state.copyWith(tiles: _hidePeekedTiles(state.tiles)),
      tile,
    );
    final matched = state.tray.length < before;
    final full = state.trayFull;
    if (full) {
      AnalyticsService.gameplay('level_failed', state, {'reason': 'tray_full'});
      _audio.playLose();
      _audio.stopBackgroundMusic();
    } else if (matched) {
      _checkWin();
    }
  }

  bool useHint() {
    if (state.status != GameStatus.playing) return false;

    if (state.trayMode) {
      final ids = state.trayHintUids;
      if (ids.isEmpty) return false;
      state = state.copyWith(
        tiles: [
          for (final t in state.tiles)
            t.copyWith(isHinted: ids.contains(t.uid)),
        ],
        hintsUsed: state.hintsUsed + 1,
        score: max(0, state.score - hintScorePenalty),
      );
      HapticService.hint(_hapticIntensity);
      _audio.playHint();
      if (!_isDeveloperTest) {
        AnalyticsService.gameplay('hint_used', state);
      }
      return true;
    }
    final pairs = _findRevealedMatchingPairs(state.tiles);
    if (pairs.isEmpty) {
      return _hintPeekableTiles();
    }

    HapticService.hint(_hapticIntensity);
    _audio.playHint();

    TilePair pair = pairs.first;
    for (final candidate in pairs) {
      if (BoardSolver.isSafeMove(
        state.tiles,
        candidate.first,
        candidate.second,
        maxSearchNodes: _moveSearchNodes,
      )) {
        pair = candidate;
        break;
      }
    }

    final isSafe = BoardSolver.isSafeMove(
      state.tiles,
      pair.first,
      pair.second,
      maxSearchNodes: _moveSearchNodes,
    );
    if (!isSafe) {
      debugPrint('Hint fallback selected an available but unsafe move.');
    }

    final hintedIds = {pair.first.uid, pair.second.uid};
    final hintedTiles = state.tiles.map((t) {
      if (hintedIds.contains(t.uid)) return t.copyWith(isHinted: true);
      return t;
    }).toList();

    state = state.copyWith(
      tiles: hintedTiles,
      score: (state.score - hintScorePenalty).clamp(0, 999999),
      hintsUsed: state.hintsUsed + 1,
    );
    if (!_isDeveloperTest) {
      AnalyticsService.gameplay('hint_used', state);
    }

    return true;
  }

  bool shuffleRemaining() {
    return _shuffleRemaining();
  }

  bool undoLastMatch({bool useBooster = false}) {
    final snapshot = _undoSnapshot;
    if (state.status != GameStatus.playing ||
        !state.canUndo ||
        (!useBooster && state.freeUndosRemaining <= 0) ||
        snapshot == null) {
      return false;
    }

    _undoSnapshot = null;
    state = state.copyWith(
      tiles: snapshot.tiles,
      tray: snapshot.tray,
      score: snapshot.score,
      moves: snapshot.moves,
      currentStreak: snapshot.currentStreak,
      bestStreak: snapshot.bestStreak,
      extraUndosUsed: state.extraUndosUsed + (useBooster ? 1 : 0),
      freeUndosRemaining: state.freeUndosRemaining - (useBooster ? 0 : 1),
      canUndo: false,
      recoveryNeeded: false,
      clearSelectedTile: true,
      pendingScorePops: const [],
      pendingMatchAnimations: const [],
    );
    AnalyticsService.gameplay('undo_used', state, {'booster': useBooster});
    HapticService.selectionClick(_hapticIntensity);
    return true;
  }

  bool recoverWithShuffle() {
    if (!state.recoveryNeeded) return false;
    return _shuffleRemaining();
  }

  bool recoverWithOpenPath() {
    if (!state.recoveryNeeded && !(state.trayMode && state.isStuck)) {
      return false;
    }
    final shuffled = _shuffleRemaining(penalizeScore: false);
    if (!shuffled) return false;
    return useOpenPath();
  }

  bool useOpenPath() {
    if (state.status != GameStatus.playing) return false;
    final pairs = BoardSolver.findAvailableMatchingPairs(state.tiles);
    if (pairs.isEmpty) return false;

    TilePair? chosen;
    for (final pair in pairs) {
      if (BoardSolver.isSafeMove(
        state.tiles,
        pair.first,
        pair.second,
        maxSearchNodes: _moveSearchNodes,
      )) {
        chosen = pair;
        break;
      }
    }
    chosen ??= pairs.first;

    final removedIds = {chosen.first.uid, chosen.second.uid};
    final updatedTiles = state.tiles.map((tile) {
      if (removedIds.contains(tile.uid)) {
        return tile.copyWith(
          isMatched: true,
          isSelected: false,
          isHinted: false,
          isPeeked: false,
        );
      }
      return tile;
    }).toList();
    final newStreak = state.currentStreak + 1;

    HapticService.smash(_hapticIntensity);
    _audio.playMatch(newStreak);
    state = state.copyWith(
      tiles: updatedTiles,
      score: state.score + pairScore,
      moves: state.moves + 1,
      currentStreak: newStreak,
      bestStreak: newStreak > state.bestStreak ? newStreak : state.bestStreak,
      clearSelectedTile: true,
      canUndo: false,
      recoveryNeeded: false,
    );
    _undoSnapshot = null;
    _checkWin(assisted: true);
    _checkStuck();
    return true;
  }

  bool continueFullTray() {
    if (!state.trayMode || !state.trayFull || state.status != GameStatus.lost) {
      return false;
    }
    if (!_shuffleRemaining(continuing: true, penalizeScore: false)) {
      return false;
    }
    _audio.startBackgroundMusic();
    AnalyticsService.gameplay('level_continued', state);
    return true;
  }

  // Deal the remaining pairs in a known removal order. This avoids searching
  // many random deals on large boards and preserves each tile's identity.
  List<TileModel>? _dealTrayShuffle(List<TileModel> tiles) {
    final byFace = <String, List<TileModel>>{};
    for (final tile in tiles) {
      (byFace[tile.def.id] ??= []).add(tile);
    }
    if (byFace.values.any((group) => group.length.isOdd)) return null;
    final deal = _buildReverseSolvedBoard(
      [for (final tile in tiles) tile.def],
      [for (final tile in tiles) TilePosition(tile.row, tile.col, tile.layer)],
    );
    return deal?.map((position) {
      final original = byFace[position.def.id]!.removeLast();
      return TileModel(
        uid: original.uid,
        def: original.def,
        row: position.row,
        col: position.col,
        layer: position.layer,
        visibility: original.isPeeked
            ? TileVisibility.covered
            : original.visibility,
      );
    }).toList();
  }

  bool _shuffleRemaining({
    bool penalizeScore = true,
    bool logUsage = true,
    bool continuing = false,
  }) {
    if (!continuing && state.status != GameStatus.playing) return false;

    // Include held tiles so the solver sees complete pairs during a shuffle.
    final held = state.tray.map((tile) => tile.uid).toSet();
    final unmatched = <TileModel>[];
    final matched = <TileModel>[];
    for (final tile in state.tiles) {
      if (tile.isMatched && !held.contains(tile.uid)) {
        matched.add(tile);
      } else {
        unmatched.add(tile);
      }
    }
    if (unmatched.length < 2) return false;

    final deal = state.trayMode ? _dealTrayShuffle(unmatched) : null;
    List<TileModel>? solvableShuffle = deal == null
        ? null
        : [...matched, ...deal];
    for (
      var attempt = 1;
      solvableShuffle == null && attempt <= _maxShuffleAttempts;
      attempt++
    ) {
      // Shuffle (row, col, layer) triples to preserve pyramid structure.
      final positions = unmatched.map((t) => (t.row, t.col, t.layer)).toList()
        ..shuffle();

      final reshuffled = List.generate(unmatched.length, (i) {
        final (row, col, layer) = positions[i];
        return TileModel(
          uid: unmatched[i].uid,
          def: unmatched[i].def,
          row: row,
          col: col,
          layer: layer,
          isSelected: false,
          isHinted: false,
          isPeeked: false,
          visibility: unmatched[i].isPeeked
              ? TileVisibility.covered
              : unmatched[i].visibility,
        );
      });

      final candidate = [...matched, ...reshuffled];
      if (BoardSolver.isSolvable(candidate, maxSearchNodes: _moveSearchNodes)) {
        solvableShuffle = candidate;
        debugPrint('Shuffle produced solvable board in $attempt attempt(s).');
        break;
      }
    }

    if (solvableShuffle == null) {
      debugPrint('Shuffle refused: no solvable board found.');
      return false;
    }

    if (logUsage) HapticService.shuffle(_hapticIntensity);
    _audio.playShuffle();

    state = state.copyWith(
      status: GameStatus.playing,
      tiles: solvableShuffle,
      tray: const [],
      score: penalizeScore
          ? (state.score - shuffleScorePenalty).clamp(0, 999999)
          : state.score,
      clearSelectedTile: true,
      currentStreak: 0,
      shufflesUsed: logUsage ? state.shufflesUsed + 1 : state.shufflesUsed,
      canUndo: false,
      recoveryNeeded: false,
    );
    _undoSnapshot = null;
    if (logUsage && !_isDeveloperTest) {
      AnalyticsService.gameplay('shuffle_used', state);
    }
    return true;
  }

  void pauseGame() {
    if (state.status != GameStatus.playing) return;
    state = state.copyWith(status: GameStatus.paused);
    if (!_isDeveloperTest) {
      AnalyticsService.gameplay('pause_used', state);
    }
  }

  void leaveGame() {
    _audio.stopGameAudio();
    state = GameState.initial();
    _isDeveloperTest = false;
    _undoSnapshot = null;
  }

  void resumeGame() {
    if (state.status != GameStatus.paused) return;
    state = state.copyWith(status: GameStatus.playing);
    AnalyticsService.gameplay('pause_ended', state);
  }

  void _checkWin({bool assisted = false}) {
    // Called after each successful pair, including the final pair.
    if (!state.recordedFirstMatch && state.attemptId != null) {
      state = state.copyWith(recordedFirstMatch: true);
      AnalyticsService.gameplay('first_match', state, {'assisted': assisted});
    }
    if (!state.hasWon) return;
    final level = getLevelById(state.levelId);
    final completionBonus = level == null
        ? 0
        : completionBonusForState(state, level);
    state = state.copyWith(
      status: GameStatus.won,
      score: state.score + completionBonus,
      recoveryNeeded: false,
      canUndo: false,
    );
    _undoSnapshot = null;

    AnalyticsService.gameplay('level_completed', state, {
      if (level != null) 'stars': starsForCompletedLevel(state, level),
    });
    // Animated pairs play the win cue at impact, after the tiles meet.
    if (assisted) _audio.playWin();
    _audio.stopBackgroundMusic();
  }

  void _checkStuck() {
    // Tray players choose whether to shuffle, even after restoring a dead end.
    if (state.trayMode || state.status != GameStatus.playing) return;
    _debugFinalTileState();
    if (state.isStuck) {
      final recoveredAutomatically = _shuffleRemaining(
        penalizeScore: false,
        logUsage: false,
      );
      if (recoveredAutomatically) {
        state = state.copyWith(
          automaticRefreshes: state.automaticRefreshes + 1,
        );
        debugPrint(
          'No moves remained; automatically prepared a solvable continuation.',
        );
        return;
      }

      state = state.copyWith(
        recoveryNeeded: true,
        canUndo: state.canUndo && _undoSnapshot != null,
      );
      debugPrint(
        'No moves remained and automatic recovery failed; '
        'waiting for player recovery choice.',
      );
    }
  }

  void _debugFinalTileState() {
    final remaining = state.tiles.where((t) => !t.isMatched).toList();
    if (remaining.length != 2) return;

    if (!BoardSolver.isFinalPairPlayable(state.tiles)) {
      debugPrint(
        'Invalid final pair: ${remaining[0].def.id} free='
        '${BoardSolver.isTileFree(remaining[0], state.tiles)} and '
        '${remaining[1].def.id} free='
        '${BoardSolver.isTileFree(remaining[1], state.tiles)}',
      );
    }
  }

  List<TileModel> _updateTile(
    String uid, {
    bool? isSelected,
    bool? isMatched,
    bool? isHinted,
    bool? isPeeked,
    TileVisibility? visibility,
  }) {
    return state.tiles.map((t) {
      if (t.uid == uid) {
        return t.copyWith(
          isSelected: isSelected,
          isMatched: isMatched,
          isHinted: isHinted,
          isPeeked: isPeeked,
          visibility: visibility,
        );
      }
      return t;
    }).toList();
  }

  List<TilePair> _findRevealedMatchingPairs(List<TileModel> tiles) {
    return BoardSolver.findAvailableMatchingPairs(
      tiles,
    ).where((pair) => pair.first.isRevealed && pair.second.isRevealed).toList();
  }

  bool _hintPeekableTiles() {
    final peekable = BoardSolver.getFreeTiles(
      state.tiles,
    ).where((tile) => tile.isCovered).toList();
    if (peekable.isEmpty) return false;

    final pair = _findPeekableMatchingPair(peekable);
    final hintedIds = pair != null
        ? {pair.first.uid, pair.second.uid}
        : peekable.take(2).map((tile) => tile.uid).toSet();

    HapticService.hint(_hapticIntensity);
    _audio.playHint();
    final hintedTiles = state.tiles.map((tile) {
      if (hintedIds.contains(tile.uid)) {
        return tile.copyWith(isHinted: true);
      }
      return tile;
    }).toList();

    state = state.copyWith(
      tiles: hintedTiles,
      score: (state.score - hintScorePenalty).clamp(0, 999999),
      hintsUsed: state.hintsUsed + 1,
    );
    if (!_isDeveloperTest) {
      AnalyticsService.gameplay('hint_used', state);
    }

    return true;
  }

  TilePair? _findPeekableMatchingPair(List<TileModel> peekable) {
    for (var i = 0; i < peekable.length; i++) {
      for (var j = i + 1; j < peekable.length; j++) {
        final first = peekable[i];
        final second = peekable[j];
        if (first.def.id == second.def.id) {
          return (first: first, second: second);
        }
      }
    }
    return null;
  }

  List<TileModel> _hidePeekedTiles(
    List<TileModel> tiles, {
    Set<String>? onlyTileUids,
  }) {
    return tiles.map((tile) {
      final shouldConsider =
          onlyTileUids == null || onlyTileUids.contains(tile.uid);
      if (shouldConsider && tile.isPeeked && !tile.isMatched) {
        return tile.copyWith(
          isSelected: false,
          isHinted: false,
          isPeeked: false,
          visibility: TileVisibility.covered,
        );
      }
      return tile;
    }).toList();
  }

  void tickSecond() {
    if (state.status == GameStatus.playing) {
      state = state.copyWith(secondsElapsed: state.secondsElapsed + 1);
    }
  }
}

class _UndoSnapshot {
  final List<TileModel> tray;
  const _UndoSnapshot({
    required this.tray,
    required this.tiles,
    required this.score,
    required this.moves,
    required this.currentStreak,
    required this.bestStreak,
  });

  factory _UndoSnapshot.fromState(GameState state) {
    return _UndoSnapshot(
      tray: state.tray,
      tiles: state.tiles.map((tile) {
        return tile.copyWith(
          isSelected: false,
          isHinted: false,
          isMismatched: false,
          isPeeked: false,
          visibility: tile.isPeeked ? TileVisibility.covered : tile.visibility,
        );
      }).toList(),
      score: state.score,
      moves: state.moves,
      currentStreak: state.currentStreak,
      bestStreak: state.bestStreak,
    );
  }

  final List<TileModel> tiles;
  final int score;
  final int moves;
  final int currentStreak;
  final int bestStreak;
}
