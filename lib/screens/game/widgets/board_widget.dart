import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/level_data.dart';
import '../../../core/constants/layout_data.dart';
import '../../../core/theme/sankofa_game_theme.dart';
import '../../../core/utils/board_layout_geometry.dart';
import '../../../core/utils/board_solver.dart';
import '../../../models/game_state.dart';
import '../../../models/tile_model.dart';
import '../../../providers/game_provider.dart';
import '../../../providers/settings_provider.dart';
import 'tile_widget.dart';
import 'wood_impact.dart';

@visibleForTesting
bool shouldRenderBoardTile(
  TileModel tile,
  List<PendingMatchAnimation> matchAnimations,
) {
  if (tile.isHidden) return false;
  if (!tile.isMatched) return true;
  return matchAnimations.any((animation) => animation.containsTile(tile.uid));
}

PendingMatchAnimation? _matchAnimationForTile(
  TileModel tile,
  List<PendingMatchAnimation> matchAnimations,
) {
  for (final animation in matchAnimations) {
    if (animation.containsTile(tile.uid)) return animation;
  }
  return null;
}

class BoardWidget extends ConsumerStatefulWidget {
  const BoardWidget({
    super.key,
    this.previewState,
    this.animateEntrance = true,
  });

  /// Developer/golden rendering hook. Gameplay leaves this null and continues
  /// to watch [gameProvider] exactly as before.
  final GameState? previewState;
  final bool animateEntrance;

  @override
  ConsumerState<BoardWidget> createState() => _BoardWidgetState();
}

class _BoardWidgetState extends ConsumerState<BoardWidget> {
  String? _pressedTileUid;
  Set<String> _idleHintUids = const {};
  int _idleSeconds = 0;

  // Use the gameplay clock so pauses don't count. The board already watches
  // this provider, so each change also rebuilds the presentation below.
  void _trackIdleHint(GameState? previous, GameState next) {
    if (previous == null ||
        (next.trayMode && previous.moves != next.moves) ||
        previous.levelId != next.levelId ||
        next.secondsElapsed < previous.secondsElapsed ||
        previous.remainingPairs != next.remainingPairs ||
        next.recoveryNeeded) {
      _idleSeconds = 0;
      _idleHintUids = const {};
      return;
    }
    if (next.status != GameStatus.playing || previous.tiles != next.tiles) {
      _idleHintUids = const {};
    }
    if (next.status != GameStatus.playing ||
        next.secondsElapsed == previous.secondsElapsed) {
      return;
    }

    _idleSeconds++;
    if (_idleSeconds == 2) _idleHintUids = const {};
    final interval = next.levelId <= 3
        ? 15
        : next.levelId <= 10
        ? 30
        : 60;
    if (_idleSeconds < interval) return;
    if (_pressedTileUid != null ||
        next.blockedTileUid != null ||
        next.tiles.any((t) => t.isHinted || t.isMismatched)) {
      return;
    }

    _idleSeconds = 0;
    if (next.trayMode) {
      _idleHintUids = next.trayHintUids;
      return;
    }
    final pairs = BoardSolver.findAvailableMatchingPairs(
      next.tiles,
    ).where((p) => !p.first.isHidden && !p.second.isHidden);
    final selected = next.selectedTileUid;
    final pair =
        pairs
            .where((p) => p.first.uid == selected || p.second.uid == selected)
            .firstOrNull ??
        pairs
            .where((p) => p.first.isRevealed && p.second.isRevealed)
            .firstOrNull ??
        pairs.firstOrNull;
    if (pair != null) {
      _idleHintUids = {pair.first.uid, pair.second.uid};
    }
  }

  int _visualPriority(
    TileModel tile,
    List<PendingMatchAnimation> matchAnimations,
  ) {
    if (_matchAnimationForTile(tile, matchAnimations) != null) return 3;
    if (tile.uid == _pressedTileUid) return 2;
    if (tile.isSelected || tile.isHinted || _idleHintUids.contains(tile.uid)) {
      return 1;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.previewState == null) {
      ref.listen(gameProvider, _trackIdleHint);
    }
    final GameState gameState =
        widget.previewState ?? ref.watch<GameState>(gameProvider);
    final levelDef = getLevelById(gameState.levelId);
    if ((levelDef == null && widget.previewState == null) ||
        gameState.status == GameStatus.idle) {
      return const SizedBox.shrink();
    }

    final style = ref.watch(settingsProvider.select((s) => s.tileStyle));
    final reduced = MediaQuery.disableAnimationsOf(context);
    final freeUids = gameState.freeTileUids;
    final matchAnimations = gameState.pendingMatchAnimations;
    final indexedTiles = gameState.tiles.indexed.toList()
      ..sort((a, b) {
        final layerComparison = a.$2.layer.compareTo(b.$2.layer);
        if (layerComparison != 0) return layerComparison;
        return a.$1.compareTo(b.$1);
      });
    final baseOrder = indexedTiles
        .map((entry) => entry.$2)
        .where((tile) => shouldRenderBoardTile(tile, matchAnimations))
        .toList();
    final sortedTiles = [
      ...baseOrder.where((tile) => _visualPriority(tile, matchAnimations) == 0),
      ...baseOrder.where((tile) => _visualPriority(tile, matchAnimations) == 1),
      ...baseOrder.where((tile) => _visualPriority(tile, matchAnimations) == 2),
      ...baseOrder.where((tile) => _visualPriority(tile, matchAnimations) == 3),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final positions = [
          for (final tile in gameState.tiles)
            TilePosition(tile.row, tile.col, tile.layer),
        ];
        final geometry = BoardLayoutGeometry.fromPositions(positions);
        final fit = geometry.fit(
          availableWidth: constraints.maxWidth,
          availableHeight: constraints.maxHeight,
        );
        final tileW = fit.tileWidth;
        final tileH = fit.tileHeight;
        final boardW = fit.boardWidth;
        final boardH = fit.boardHeight;
        final boardLeft = (constraints.maxWidth - boardW) / 2;
        final boardTop = (constraints.maxHeight - boardH) / 2;

        Offset tileOffset(int row, int col, int layer) {
          final projected = geometry.project(
            TilePosition(row, col, layer),
            tileW,
          );
          return Offset(
            boardLeft + projected.x - geometry.minX * tileW,
            boardTop + projected.y - geometry.minY * tileW,
          );
        }

        TileModel? tileForUid(String uid) {
          for (final tile in gameState.tiles) {
            if (tile.uid == uid) return tile;
          }
          return null;
        }

        Offset? offsetForUid(String uid) {
          final tile = tileForUid(uid);
          if (tile == null) return null;
          return tileOffset(tile.row, tile.col, tile.layer);
        }

        Offset? collisionOffsetFor(PendingMatchAnimation animation) {
          final firstMatchOffset = offsetForUid(animation.firstTileUid);
          final secondMatchOffset = offsetForUid(animation.secondTileUid);
          if (firstMatchOffset == null || secondMatchOffset == null) {
            return null;
          }
          return animation.style == MatchAnimationStyle.secondHitsFirst
              ? firstMatchOffset
              : Offset(
                  (firstMatchOffset.dx + secondMatchOffset.dx) / 2,
                  (firstMatchOffset.dy + secondMatchOffset.dy) / 2,
                );
        }

        final blockedUid = gameState.recoveryNeeded
            ? null
            : gameState.blockedTileUid;
        final target = blockedUid == null ? null : offsetForUid(blockedUid);

        Widget blockerSign(Offset tapped, Offset blocker) {
          // The midpoint between centres lands on the shared edge for
          // neighbours and inside the overlap for a covering tile.
          final center = (tapped + blocker + Offset(tileW, tileH)) / 2;
          final size = min(tileW * .5, 36.0);
          return Positioned(
            left: center.dx - size / 2,
            top: center.dy - size / 2,
            child: IgnorePointer(
              child: Icon(
                Icons.block,
                semanticLabel: 'Tile blocked',
                color: const Color(0xFFFF3038),
                size: size,
                shadows: const [
                  Shadow(
                    color: Colors.black87,
                    blurRadius: 3,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
            ),
          );
        }

        Widget enterBoard(Widget child, int index) {
          if (!widget.animateEntrance) return child;
          return child
              .animate(delay: (index * 25).ms)
              .fadeIn(duration: 300.ms)
              .slideY(begin: 0.4, duration: 300.ms, curve: Curves.easeOut);
        }

        // Paint each layer's shadows before any of its faces. Lifted tiles
        // keep their own shadow so it follows their animated transform.
        bool restsOnBoard(TileModel tile) =>
            !tile.isHinted && _visualPriority(tile, matchAnimations) == 0;

        final shadowsByLayer = <int, List<Widget>>{};
        final scale = (tileW / 48).clamp(.65, 1.5);
        for (final (index, tile) in sortedTiles.indexed) {
          final offset = tileOffset(tile.row, tile.col, tile.layer);
          final z = tile.layer.clamp(0, 6).toDouble();

          final shadow = DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(SankofaGameTheme.tileRadius),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .62 + .02 * z),
                  offset: Offset(.5 + z * .22, 1.7 + z * .72) * scale,
                  blurRadius: (9 + z * .9) * scale,
                  spreadRadius: 1.2 * scale,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: .54),
                  offset: Offset(.4, 1.4 + z * .2) * scale,
                  blurRadius: 4 * scale,
                  spreadRadius: -1.5 * scale,
                ),
              ],
            ),
          );
          (shadowsByLayer[tile.layer] ??= []).add(
            Positioned(
              key: ValueKey(('shadow', tile.uid)),
              left: offset.dx,
              top: offset.dy,
              width: tileW,
              height: tileH,
              child: IgnorePointer(
                child: enterBoard(
                  restsOnBoard(tile) ? shadow : const SizedBox.shrink(),
                  index,
                ),
              ),
            ),
          );
        }

        Widget board = SizedBox(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              ...sortedTiles.asMap().entries.expand((entry) {
                final index = entry.key;
                final tile = entry.value;
                final offset = tileOffset(tile.row, tile.col, tile.layer);
                final isAvail = freeUids.contains(tile.uid);
                final matchAnimation = _matchAnimationForTile(
                  tile,
                  matchAnimations,
                );
                final isFirstMatchTile =
                    tile.uid == matchAnimation?.firstTileUid;
                final isSecondMatchTile =
                    tile.uid == matchAnimation?.secondTileUid;
                final isCoordinatedMatch =
                    isFirstMatchTile || isSecondMatchTile;
                final collisionOffset = matchAnimation == null
                    ? null
                    : collisionOffsetFor(matchAnimation);

                Widget child = TileWidget(
                  shadowBehindLayer: restsOnBoard(tile),
                  style: style,
                  tile: tile,
                  width: tileW,
                  height: tileH,
                  isAvailable: isAvail,
                  isCoordinatedMatch: isCoordinatedMatch,
                  isHinted: tile.isHinted,
                  isIdleHint: _idleHintUids.contains(tile.uid),
                  isBlockedTarget: tile.uid == blockedUid,
                  onPressChanged: (isPressed) {
                    setState(() {
                      _pressedTileUid = isPressed ? tile.uid : null;
                    });
                  },
                );

                final activeMatchAnimation = matchAnimation;
                if (activeMatchAnimation != null && collisionOffset != null) {
                  final travel = collisionOffset - offset;
                  final sign = isFirstMatchTile ? -1.0 : 1.0;
                  final away = travel.distance < .01
                      ? Offset.zero
                      : -travel / travel.distance;
                  final recoil = away * min(tileW * .32, travel.distance * .42);
                  child = IgnorePointer(
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(
                        'match_${activeMatchAnimation.id}_${tile.uid}',
                      ),
                      tween: Tween(begin: 0, end: 1),
                      duration: PendingMatchAnimation.impact,
                      builder: (context, t, face) {
                        if (t >= 1) return const SizedBox.shrink();
                        if (reduced) {
                          return Opacity(opacity: 1 - t, child: face);
                        }
                        final drawBack = Curves.easeOutCubic.transform(
                          min(1, t / .36),
                        );
                        final slam = Curves.easeInCubic.transform(
                          ((t - .36) / .64).clamp(0.0, 1.0),
                        );
                        final lift =
                            (isFirstMatchTile ? 1.0 : drawBack) * (1 - slam);
                        final delta =
                            travel * slam +
                            recoil * (drawBack * (1 - slam)) -
                            Offset(0, min(10, tileH * .13) * lift);
                        final x = (offset.dx + delta.dx).clamp(
                          0.0,
                          max(0.0, constraints.maxWidth - tileW),
                        );
                        final y = (offset.dy + delta.dy).clamp(
                          0.0,
                          max(0.0, constraints.maxHeight - tileH),
                        );
                        return Transform.translate(
                          offset: Offset(x.toDouble(), y.toDouble()) - offset,
                          child: Transform.rotate(
                            angle: sign * sin(t * pi) * .095,
                            child: Transform.scale(
                              scale: 1 + .16 * lift,
                              child: face,
                            ),
                          ),
                        );
                      },
                      child: child,
                    ),
                  );
                }

                return [
                  ...?shadowsByLayer.remove(tile.layer),
                  Positioned(
                    key: ValueKey(tile.uid),
                    left: offset.dx,
                    top: offset.dy,
                    width: tileW,
                    height: tileH,
                    child: isCoordinatedMatch
                        ? child
                        : enterBoard(child, index),
                  ),
                ];
              }),
              if (target != null)
                for (final uid in gameState.blockingTileUids)
                  if (offsetForUid(uid) case final blocker?)
                    blockerSign(target, blocker),
              if (!reduced)
                for (final matchAnimation in matchAnimations)
                  if (collisionOffsetFor(matchAnimation) case final origin?)
                    Positioned.fill(
                      key: ValueKey('burst_${matchAnimation.id}'),
                      child: IgnorePointer(
                        child: WoodImpact(
                          finalPair:
                              gameState.status == GameStatus.won &&
                              matchAnimation == matchAnimations.last,
                          style: style,
                          center: origin + Offset(tileW / 2, tileH / 2),
                          tileSize: Size(tileW, tileH),
                          assetPath: style.face(
                            tileForUid(matchAnimation.firstTileUid)!.def,
                          ),
                          seed: matchAnimation.id,
                        ),
                      ),
                    ),
              if (!reduced)
                for (final matchAnimation in matchAnimations)
                  if (collisionOffsetFor(matchAnimation)
                      case final collisionOffset?)
                    ScorePopOverlay(
                      key: ValueKey('pop_${matchAnimation.id}'),
                      points: matchAnimation.points,
                      x: collisionOffset.dx,
                      y: collisionOffset.dy,
                      tileW: tileW,
                      tileH: tileH,
                      startDelay: const Duration(milliseconds: 315),
                    ),
              if (gameState.status == GameStatus.lost)
                Positioned(
                  left: boardLeft,
                  top: boardTop,
                  width: boardW,
                  height: boardH,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ).animate().fadeIn(delay: 380.ms, duration: 350.ms),
                  ),
                ),
            ],
          ),
        );

        if (gameState.status == GameStatus.lost) {
          board = board.animate().shake(
            duration: 420.ms,
            hz: 5,
            offset: const Offset(6, 0),
          );
        }

        return board;
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Score pop
// ---------------------------------------------------------------------------

class ScorePopOverlay extends StatefulWidget {
  final double x;
  final double y;
  final int points;
  final double tileW;
  final double tileH;
  final Duration startDelay;

  const ScorePopOverlay({
    super.key,
    required this.points,
    required this.x,
    required this.y,
    required this.tileW,
    required this.tileH,
    this.startDelay = Duration.zero,
  });

  @override
  State<ScorePopOverlay> createState() => _ScorePopOverlayState();
}

class _ScorePopOverlayState extends State<ScorePopOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _dy;
  late Animation<double> _opacity;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 570),
    );
    _dy = Tween<double>(
      begin: 0,
      end: -44,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    _opacity = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 55),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0), weight: 45),
    ]).animate(_ctrl);
    Future.delayed(widget.startDelay, () {
      if (!mounted) return;
      setState(() => _started = true);
      _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_started) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Positioned(
        left: widget.x + widget.tileW / 2 - 34,
        width: 68,
        top: widget.y + widget.tileH * 0.25 + _dy.value,
        child: IgnorePointer(
          child: Opacity(
            opacity: _opacity.value,
            child: Text(
              '+${widget.points}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xffffe566),
                fontSize: 20,
                fontWeight: FontWeight.w900,
                shadows: [
                  Shadow(
                    color: Color(0xff472306),
                    offset: Offset(-1, -1),
                    blurRadius: 1,
                  ),
                  Shadow(
                    color: Color(0xff472306),
                    offset: Offset(1, -1),
                    blurRadius: 1,
                  ),
                  Shadow(
                    color: Color(0xff472306),
                    offset: Offset(-1, 1),
                    blurRadius: 1,
                  ),
                  Shadow(
                    color: Color(0xff472306),
                    offset: Offset(1, 1),
                    blurRadius: 1,
                  ),
                  Shadow(
                    color: Color(0xCC000000),
                    offset: Offset(1, 1),
                    blurRadius: 3,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
