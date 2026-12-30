import '../../../models/game_state.dart';
import '../../../core/scoring/level_scoring.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import '../../../core/theme/tile_style.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/tile_model.dart';
import '../../../core/constants/tile_data.dart';
import '../../../core/utils/haptic_service.dart';
import '../../../providers/game_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/sankofa_game_theme.dart';
import '../../../widgets/tile_back.dart';
import 'tile_selection_light.dart';

class TrayFlight extends Notification {
  TrayFlight(
    this.tile,
    this.origin,
    this.slot,
    this.before,
    this.finalPair,
    this.points, {
    this.streak = 1,
  });
  final int streak;
  final int points;
  final List<TileModel> before;
  final bool finalPair;
  final TileModel tile;
  final Offset origin;
  final int slot;
  int get landingSlot => before.length;
  bool get matches => slot < landingSlot;
}

bool kRunningTests = false;

const _kDefaultTileW = 64.0;
const _kDefaultTileH = 85.0;
const _kEdgeH = 5.0;
const _kEdgeW = 14.0;
const _kCornerRadius = 4.0;
const _kFullTileAssetScale = 1.0;
const _kTouchLiftDuration = Duration(milliseconds: 165);

class TileWidget extends ConsumerStatefulWidget {
  final TileModel tile;
  final TileStyle? style;
  final double width;
  final double height;
  final bool showSuitCode;
  final bool forceHideName;
  final bool isAvailable;
  final bool shadowBehindLayer;
  final bool isCoordinatedMatch;
  final bool isBlockedTarget;
  final bool isIdleHint;
  final Widget? hintOverlay;
  final bool isHinted;
  final ValueChanged<bool>? onPressChanged;

  const TileWidget({
    super.key,
    required this.tile,
    this.style,
    this.width = _kDefaultTileW,
    this.height = _kDefaultTileH,
    this.showSuitCode = true,
    this.forceHideName = false,
    this.isAvailable = false,
    this.shadowBehindLayer = false,
    this.isCoordinatedMatch = false,
    this.isBlockedTarget = false,
    this.isIdleHint = false,
    this.hintOverlay,
    this.isHinted = false,
    this.onPressChanged,
  });

  @override
  ConsumerState<TileWidget> createState() => _TileWidgetState();
}

class _TileWidgetState extends ConsumerState<TileWidget>
    with TickerProviderStateMixin {
  late AnimationController _hintController;
  late Animation<double> _hintPulse;

  late AnimationController _shakeController;
  late Animation<double> _shakeX;

  bool _isPressed = false;
  @override
  void initState() {
    super.initState();
    _hintController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (widget.isHinted && !kRunningTests) {
      _hintController.repeat(reverse: true);
    }
    _hintPulse = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _hintController, curve: Curves.easeInOutCubic),
    );

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _shakeX = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -7.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -7.0, end: 7.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 7.0, end: -5.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -5.0, end: 5.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 5.0, end: 0.0), weight: 1),
    ]).animate(CurvedAnimation(parent: _shakeController, curve: Curves.linear));
  }

  @override
  void didUpdateWidget(TileWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tile.isMismatched && !oldWidget.tile.isMismatched) {
      _shakeController.forward(from: 0);
    }
    if (widget.isIdleHint &&
        !oldWidget.isIdleHint &&
        !MediaQuery.disableAnimationsOf(context)) {
      _shakeController.forward(from: 0);
    }
    // Snap-click when tile lifts (selection confirmed)
    if (widget.tile.isSelected && !oldWidget.tile.isSelected) {
      HapticService.selectionClick(ref.read(settingsProvider).hapticIntensity);
    }
    if (widget.isHinted && !oldWidget.isHinted) {
      if (!kRunningTests) {
        _hintController.repeat(reverse: true);
      }
    } else if (!widget.isHinted && oldWidget.isHinted) {
      _hintController.stop();
      _hintController.reset();
    }
  }

  @override
  void dispose() {
    _hintController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  String get _suitCode {
    final letter = switch (widget.tile.def.suit) {
      TileSuit.wisdom => 'W',
      TileSuit.earth => 'E',
      TileSuit.royalty => 'R',
      TileSuit.honor => 'H',
    };
    return '$letter${widget.tile.def.suitNumber}';
  }

  double _resolvedWidth(BuildContext context) {
    if (widget.width != _kDefaultTileW) return widget.width;
    final screenW = MediaQuery.of(context).size.width;
    final scale = (screenW / 400).clamp(1.0, 1.6);
    return _kDefaultTileW * scale;
  }

  double _resolvedHeight(BuildContext context) {
    if (widget.height != _kDefaultTileH) return widget.height;
    final screenW = MediaQuery.of(context).size.width;
    final scale = (screenW / 400).clamp(1.0, 1.6);
    return _kDefaultTileH * scale;
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final showNames = settings.showTileNames;
    final tile = widget.tile;
    final style = widget.style ?? settings.tileStyle;
    final assetPath = style.face(tile.def);
    const assetScale = _kFullTileAssetScale;
    final tileW = _resolvedWidth(context);
    final tileH = _resolvedHeight(context);

    Widget body;

    if (tile.isHidden) {
      return const SizedBox.shrink();
    }

    // The board owns the flight and shared impact of a matched pair.
    if (tile.isMatched) {
      final matchedTile = _buildPhysicalTile(
        tile: tile,
        assetPath: assetPath,
        assetScale: assetScale,
        showNames: showNames,
        tileW: tileW,
        tileH: tileH,
        showSuitCode: widget.showSuitCode,
        forceHideName: widget.forceHideName,
      );
      if (widget.isCoordinatedMatch) return matchedTile;
      body = matchedTile
          .animate()
          .scale(
            begin: const Offset(1, 1),
            end: const Offset(1.25, 1.25),
            duration: 80.ms,
            curve: Curves.easeOut,
          )
          .then()
          .shake(hz: 10, duration: 160.ms)
          .then()
          .scale(end: Offset.zero, duration: 210.ms, curve: Curves.easeIn)
          .fade(end: 0, duration: 210.ms);
    }
    // A face-down tile follows the same blocking rules as a face-up tile.
    else if (tile.isCovered) {
      body = _buildInteractiveTile(
        tile: tile,
        tileH: tileH,
        texture: style.back,
        child: _withDepth(
          tile,
          tileW,
          Semantics(
            label: 'Face-down tile',
            child: TileBackWidget(width: tileW, height: tileH, style: style),
          ),
          blocked: !widget.isAvailable,
        ),
      );
    }
    // Normal / selected (including mismatched — shake applied via outer AnimatedBuilder)
    else {
      final physicalTile = _buildPhysicalTile(
        tile: tile,
        assetPath: assetPath,
        assetScale: assetScale,
        showNames: showNames,
        tileW: tileW,
        tileH: tileH,
        showSuitCode: widget.showSuitCode,
        forceHideName: widget.forceHideName,
      );

      body = _buildInteractiveTile(
        tile: tile,
        tileH: tileH,
        texture: assetPath,
        child: physicalTile,
      );
    }

    // Shake transform — no-op (offset 0) unless _shakeController is running
    return AnimatedBuilder(
      animation: _shakeController,
      builder: (_, child) => Transform.translate(
        offset: Offset(_shakeX.value * (widget.isIdleHint ? .4 : 1), 0),
        child: child,
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final rotate = Tween<double>(
            begin: pi / 2,
            end: 0,
          ).animate(animation);
          return AnimatedBuilder(
            animation: rotate,
            child: child,
            builder: (context, animatedChild) {
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateY(rotate.value),
                child: animatedChild,
              );
            },
          );
        },
        child: KeyedSubtree(
          key: ValueKey('${tile.uid}_${tile.visibility}_${tile.isMatched}'),
          child: widget.isBlockedTarget
              ? ColorFiltered(
                  colorFilter: const ColorFilter.mode(
                    Colors.black38,
                    BlendMode.srcATop,
                  ),
                  child: body,
                )
              : body,
        ),
      ),
    );
  }

  bool get _lit =>
      widget.isAvailable &&
      !widget.tile.isMismatched &&
      (widget.tile.isSelected ||
          widget.isIdleHint ||
          (widget.isHinted && widget.hintOverlay == null) ||
          _isPressed);

  Widget _buildInteractiveTile({
    required String? texture,
    required TileModel tile,
    required double tileH,
    required Widget child,
  }) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_lit) {
      child = TileSelectionLight(
        assetPath: texture,
        reduced: reduced,
        child: child,
      );
    }
    if (widget.hintOverlay case final overlay?) {
      // Keep the pointer and face in the same lift and pulse transforms.
      child = Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          child,
          Positioned.fill(child: IgnorePointer(child: overlay)),
        ],
      );
    }
    return GestureDetector(
      onTap: () {
        final game = ref.read(gameProvider);
        if (game.trayMode &&
            game.status == GameStatus.playing &&
            !reduced &&
            game.availableTileUids.contains(tile.uid) &&
            !game.peekableTileUids.contains(tile.uid)) {
          final box = context.findRenderObject() as RenderBox;
          final index = game.tray.indexWhere((t) => t.def.id == tile.def.id);
          TrayFlight(
            tile,
            box.localToGlobal(box.size.center(Offset.zero)),
            index < 0 ? game.tray.length : index,
            game.tray,
            game.remainingPairs == 1 && index >= 0,
            pairScore + comboBonusForStreak(game.currentStreak + 1),
            streak: game.currentStreak + 1,
          ).dispatch(context);
        }
        ref.read(gameProvider.notifier).selectTile(tile.uid);
      },
      onTapDown: (_) {
        HapticService.tilePress(ref.read(settingsProvider).hapticIntensity);
        setState(() => _isPressed = true);
        widget.onPressChanged?.call(true);
      },
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onPressChanged?.call(false);
      },
      onTapCancel: () {
        setState(() => _isPressed = false);
        widget.onPressChanged?.call(false);
      },
      child: AnimatedSlide(
        duration: reduced ? Duration.zero : _kTouchLiftDuration,
        curve: _isPressed ? Curves.easeOutCubic : Curves.easeOutBack,
        offset: Offset(0, reduced ? 0 : _interactiveLiftOffset(tileH, tile)),
        child: AnimatedScale(
          duration: reduced ? Duration.zero : _kTouchLiftDuration,
          curve: Curves.easeOutCubic,
          scale: reduced ? 1 : _interactiveScale(tile),
          child: widget.isHinted && !reduced
              ? AnimatedBuilder(
                  animation: _hintPulse,
                  builder: (_, hintedChild) {
                    final pulse = kRunningTests ? 0.5 : _hintPulse.value;
                    final bounce = sin(pulse * pi);
                    return Transform.translate(
                      offset: Offset(0, -2.5 * bounce),
                      child: Transform.scale(
                        scale: 1 + (0.035 * bounce),
                        child: hintedChild,
                      ),
                    );
                  },
                  child: child,
                )
              : child,
        ),
      ),
    );
  }

  double _interactiveLiftOffset(double tileH, TileModel tile) {
    if (!widget.isAvailable || tile.isMismatched) return 0;
    if (_isPressed) return -min(12.0, tileH * .16) / tileH;
    if (widget.isHinted) return -min(8.0, tileH * 0.095) / tileH;
    if (tile.isSelected || widget.isIdleHint) {
      return -min(10.0, tileH * .13) / tileH;
    }
    return 0;
  }

  double _interactiveScale(TileModel tile) {
    if (!widget.isAvailable || tile.isMismatched) return 1;
    if (_isPressed) return 1.22;
    if (widget.isHinted) return 1.23;
    if (tile.isSelected || widget.isIdleHint) return 1.16;
    return 1.0;
  }

  Widget _buildPhysicalTile({
    required TileModel tile,
    required String? assetPath,
    required double assetScale,
    required bool showNames,
    required double tileW,
    required double tileH,
    bool showSuitCode = true,
    bool forceHideName = false,
    Color bgColor = AppColors.tileFace,
  }) {
    late final Widget tileBody;

    // Keep the artwork and its selection mask in the same coordinate space.
    if (assetPath != null) {
      tileBody = SizedBox(
        width: tileW,
        height: tileH,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(SankofaGameTheme.tileRadius),
          child: Transform.scale(
            scale: assetScale,
            child: Image.asset(assetPath, fit: BoxFit.fill),
          ),
        ),
      );
    } else {
      // The allocated height includes the 3D bottom edge.
      // The face occupies (tileH - _kEdgeH); the dark-gold slab shows at the bottom.
      tileBody = SizedBox(
        width: tileW,
        height: tileH,
        child: Stack(
          children: [
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.tileEdge,
                  borderRadius: BorderRadius.circular(_kCornerRadius),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: _kEdgeW,
              height: tileH - _kEdgeH,
              child: Container(
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(_kCornerRadius),
                ),
                child: _buildTileContent(
                  tile: tile,
                  assetPath: assetPath,
                  showNames: showNames,
                  faceH: tileH - _kEdgeH,
                  showSuitCode: showSuitCode,
                  forceHideName: forceHideName,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return _withDepth(
      tile,
      tileW,
      tileBody,
      blocked: !widget.isAvailable && !tile.isMatched,
    );
  }

  Widget _withDepth(
    TileModel tile,
    double width,
    Widget child, {
    bool blocked = false,
  }) {
    // Light comes from the upper left, matching the board's layer offsets.
    final z = tile.layer.clamp(0, 6).toDouble();
    final scale = (width / 48).clamp(.65, 1.5);
    final guided = widget.isHinted && widget.hintOverlay != null;
    final raised = _lit || tile.isMatched || guided;
    final lift = z + (raised ? 3 : 0);
    final corners = BorderRadius.circular(SankofaGameTheme.tileRadius);
    // Composite both effects onto the artwork's alpha. The transparent
    // padding around the bevel must never tint the board or the tile below.
    final tint = blocked
        ? SankofaGameTheme.backgroundTop.withValues(alpha: .11)
        : Colors.transparent;
    final lighting = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.alphaBlend(Colors.white.withValues(alpha: .24 + .035 * z), tint),
        tint,
        tint,
        Color.alphaBlend(const Color(0x39000000), tint),
      ],
      stops: const [0, .23, .78, 1],
    );
    final face = ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: lighting.createShader,
      child: child,
    );
    if (widget.shadowBehindLayer) return face;

    return Container(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: (guided ? .46 : .24) + .026 * z,
            ),
            offset: Offset(1.2 + lift * .56, 3 + lift * 1.12) * scale,
            blurRadius: (5 + lift * 1.55) * scale,
            spreadRadius: -1.1 * scale,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: raised ? .20 : .40),
            offset: Offset(.55, 1.6 + lift * .23) * scale,
            blurRadius: 2.4 * scale,
            spreadRadius: -.45 * scale,
          ),
        ],
      ),
      child: face,
    );
  }

  Widget _buildTileContent({
    required TileModel tile,
    required String? assetPath,
    required bool showNames,
    required double faceH,
    bool showSuitCode = true,
    bool forceHideName = false,
  }) {
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        // Suit code — top-left
        if (showSuitCode)
          Positioned(
            top: 4,
            left: 5,
            child: Text(
              _suitCode,
              style: const TextStyle(
                fontFamily: 'Georgia',
                fontFamilyFallback: ['Times New Roman', 'serif'],
                fontSize: 9,
                color: AppColors.tileEdge,
                fontWeight: FontWeight.w700,
                height: 1.0,
              ),
            ),
          ),
        // Adinkra symbol — centered or full-fill for image assets
        if (assetPath != null)
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_kCornerRadius),
              child: Image.asset(assetPath, fit: BoxFit.fill),
            ),
          )
        else
          Center(
            child: Text(
              tile.def.symbol,
              style: const TextStyle(
                fontFamily: 'Georgia',
                fontFamilyFallback: ['Times New Roman', 'serif'],
                fontSize: 28,
                color: AppColors.tileEdge,
                height: 1.0,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        // Tile name — bottom-center, only when showTileNames is on
        if (showNames && !forceHideName)
          Positioned(
            bottom: 4,
            left: 3,
            right: 3,
            child: Text(
              tile.def.name,
              style: const TextStyle(
                fontSize: 7.5,
                color: AppColors.tileEdge,
                height: 1.0,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
  }
}
