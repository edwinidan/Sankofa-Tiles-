part of 'result_screen.dart';

class _UnlockRevealDialog extends ConsumerStatefulWidget {
  const _UnlockRevealDialog({
    required this.tile,
    required this.currentIndex,
    required this.totalCount,
  });

  final TileDefinition tile;
  final int currentIndex;
  final int totalCount;

  @override
  ConsumerState<_UnlockRevealDialog> createState() =>
      _UnlockRevealDialogState();
}

class _UnlockRevealDialogState extends ConsumerState<_UnlockRevealDialog>
    with TickerProviderStateMixin {
  static const _revealDuration = Duration(seconds: 3);

  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );
  late final AnimationController _revealController;
  late final Animation<double> _cardOpacity;
  late final Animation<Offset> _cardOffset;
  late final Animation<double> _headingOpacity;
  late final Animation<double> _tileTurn;
  late final Animation<double> _tileScale;
  late final Animation<double> _nameOpacity;
  late final Animation<Offset> _nameOffset;
  late final Animation<double> _meaningOpacity;
  late final Animation<double> _buttonOpacity;
  Timer? _accentTimer;
  bool _started = false;
  bool _accentPlayed = false;

  @override
  void initState() {
    super.initState();
    _revealController = AnimationController(
      vsync: this,
      duration: _revealDuration,
    );
    _cardOpacity = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0, 0.1, curve: Curves.easeOut),
    );
    _cardOffset = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _revealController,
            curve: const Interval(0, 0.28, curve: Curves.easeOutCubic),
          ),
        );
    _headingOpacity = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.08, 0.3, curve: Curves.easeOut),
    );
    // Leave a sliver of the tile edge visible at rest.
    const tilt = math.pi / 20;
    _tileTurn = Tween<double>(begin: math.pi - tilt, end: tilt).animate(
      CurvedAnimation(
        parent: _revealController,
        curve: const Interval(
          1500 / 3000,
          2300 / 3000,
          curve: Curves.easeInOutSine,
        ),
      ),
    );
    // Reach full size at 800 ms, then hold the back still until 1500 ms.
    _tileScale = Tween<double>(begin: .34, end: 1).animate(
      CurvedAnimation(
        parent: _revealController,
        curve: const Interval(0, 800 / 3000, curve: Curves.easeInOutSine),
      ),
    );
    _nameOpacity = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(2350 / 3000, .89, curve: Curves.easeOut),
    );
    _nameOffset = Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _revealController,
            curve: const Interval(2350 / 3000, .91, curve: Curves.easeOutCubic),
          ),
        );
    _meaningOpacity = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(.84, .95, curve: Curves.easeOut),
    );
    _buttonOpacity = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(.91, 1, curve: Curves.easeOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      _revealController.value = 1;
      _playRevealAccent();
      return;
    }

    // Decode the front while the back is visible to avoid a blank mid-flip.
    final face = ref.read(settingsProvider).tileStyle.face(widget.tile);
    if (face != null) {
      unawaited(precacheImage(AssetImage(face), context));
    }
    _ambient.repeat();
    _revealController.forward();
    _accentTimer = Timer(const Duration(milliseconds: 2300), _playRevealAccent);
  }

  void _playRevealAccent() {
    if (!mounted || _accentPlayed) return;
    _accentPlayed = true;
    unawaited(ref.read(audioServiceProvider).playMatch());
    final intensity = ref.read(settingsProvider).hapticIntensity;
    HapticService.selectionClick(intensity);
  }

  Future<void> _finishReveal() async {
    if (_revealController.value >= 1) return;
    _accentTimer?.cancel();
    await _revealController.animateTo(
      1,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
    _playRevealAccent();
  }

  void _continue() {
    if (_revealController.value < 1) {
      unawaited(_finishReveal());
      return;
    }
    unawaited(ref.read(audioServiceProvider).playTileTap());
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _accentTimer?.cancel();
    _ambient.dispose();
    _revealController.dispose();
    super.dispose();
  }

  static const gold = Color(0xffffd66c), cream = Color(0xfffff3d6);
  @override
  Widget build(BuildContext context) {
    final tile = widget.tile;

    final owned = ref.watch(economyProvider).unlockedCollectionIds;
    final count = kAllTiles.where((t) => owned.contains(t.id)).length;
    final earned =
        count -
        kStarterTileIds.length -
        (widget.totalCount - widget.currentIndex);
    final milestone =
        owned.contains(tile.id) && const {10, 25, 50}.contains(earned);
    final height = MediaQuery.sizeOf(context).height;
    final compact = height < 720;

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -.25),
                  radius: .85,
                  colors: [
                    Color(0x99603912),
                    Color(0xb20d2341),
                    Color(0xee051226),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 14),
                    child: TextButton(
                      key: const ValueKey('skip-unlock-celebrations'),
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Skip', style: TextStyle(color: cream)),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _finishReveal,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 400),
                          child: _content(compact, milestone, earned, count),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(bool compact, bool milestone, int earned, int count) {
    final tile = widget.tile;
    return FadeTransition(
      opacity: _cardOpacity,
      child: SlideTransition(
        position: _cardOffset,
        child: Semantics(
          liveRegion: true,
          label:
              '${tile.isHeritage ? 'New Ghana Heritage portrait' : 'New Adinkra symbol'} unlocked: ${tile.name}. ${tile.meaning}',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _heading(compact, milestone, earned),
              SizedBox(height: compact ? 6 : 18),
              _artifact(tile, compact ? 185 : 244, milestone),
              SizedBox(height: compact ? 6 : 16),
              FadeTransition(
                opacity: _nameOpacity,
                child: SlideTransition(
                  position: _nameOffset,
                  child: Text(
                    tile.name,
                    key: const ValueKey('unlock-symbol-name'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.archiveDisplayMedium.copyWith(
                      color: Colors.white,
                      fontSize: compact ? 27 : 33,
                    ),
                  ),
                ),
              ),
              _description(compact, count),
              SizedBox(height: compact ? 18 : 28),
              _actions(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(bool compact, bool milestone, int earned) {
    final tile = widget.tile;
    return FadeTransition(
      opacity: _headingOpacity,
      child: Column(
        children: [
          if (milestone)
            Text(
              '★  $earned DISCOVERIES  ★',
              style: AppTextStyles.labelSmall.copyWith(
                color: cream,
                letterSpacing: 2,
              ),
            ),
          Text(
            tile.isHeritage ? 'Heritage Tile Unlocked' : 'New Symbol Unlocked',
            textAlign: TextAlign.center,
            style: AppTextStyles.archiveTitleLarge.copyWith(
              fontSize: compact ? 23 : 27,
              color: gold,
              fontWeight: FontWeight.w900,
              shadows: const [
                Shadow(
                  color: Colors.black54,
                  offset: Offset(0, 3),
                  blurRadius: 4,
                ),
              ],
            ),
          ),
          if (widget.totalCount > 1)
            Text(
              'Discovery ${widget.currentIndex} of ${widget.totalCount}',
              style: AppTextStyles.bodySmall.copyWith(color: cream),
            ),
        ],
      ),
    );
  }

  Widget _description(bool compact, int count) {
    final tile = widget.tile;
    final detail = switch (tile.id) {
      'nea_onnim' =>
        'An Akan proverb reminds us that what we don’t know today, we can learn.',
      'nkyinkyim' =>
        'The twists in this design echo the turns we take as life changes.',
      'akoma_ntoaso' =>
        'The linked hearts show how understanding brings people together.',
      'ananse_ntentan' =>
        'The spider’s web connects the ideas of wisdom and creativity.',
      'sankofa2' =>
        'Looking back can help us carry lessons from the past into the future.',
      'akoko_nan' =>
        'The hen’s foot brings together two parts of raising a child, care and discipline.',
      _ => null,
    };
    return FadeTransition(
      opacity: _meaningOpacity,
      child: Column(
        children: [
          Text(
            tile.meaning,
            key: const ValueKey('unlock-symbol-meaning'),
            textAlign: TextAlign.center,
            style: AppTextStyles.archiveBodyMedium.copyWith(
              color: gold,
              fontSize: 17,
            ),
          ),
          if (detail != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: Text(
                detail,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySmall.copyWith(
                  color: cream,
                  fontSize: 15,
                  height: 1.35,
                ),
              ),
            ),
          SizedBox(height: compact ? 14 : 26),
          Text(
            '$count / ${kAllTiles.length} tiles collected',
            style: AppTextStyles.bodySmall.copyWith(color: cream),
          ),
          const SizedBox(height: 7),
          SizedBox(
            width: 215,
            child: LinearProgressIndicator(
              value: count / kAllTiles.length,
              minHeight: 6,
              borderRadius: BorderRadius.circular(8),
              color: gold,
              backgroundColor: Colors.white24,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actions() {
    final tile = widget.tile;
    final last = widget.currentIndex == widget.totalCount;
    return FadeTransition(
      opacity: _buttonOpacity,
      child: AnimatedBuilder(
        animation: _revealController,
        builder: (context, child) => IgnorePointer(
          key: const ValueKey('unlock-reveal-action-gate'),
          ignoring: !_revealController.isCompleted,
          child: child,
        ),
        child: Column(
          children: [
            Container(
              width: 290,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(40),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xffffec94), Color(0xffffbd22)],
                ),
                boxShadow: const [
                  BoxShadow(color: Color(0xffb56408), offset: Offset(0, 4)),
                ],
              ),
              child: TextButton(
                onPressed: _continue,
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xff4c2907),
                  minimumSize: const Size(0, 54),
                ),
                child: Text(
                  last ? 'CONTINUE' : 'NEXT SYMBOL',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TilePreviewScreen(initialTileId: tile.id),
                  ),
                );
              },
              child: const Text(
                'View Collection',
                style: TextStyle(color: cream, fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _artifact(TileDefinition tile, double size, bool milestone) {
    final style = ref.watch(settingsProvider.select((s) => s.tileStyle));
    return SizedBox(
      key: const ValueKey('artifact-tile-reveal'),
      width: size,
      height: size,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_revealController, _ambient]),
          builder: (context, child) {
            final angle = _tileTurn.value;

            final phase = _ambient.value * 2 * math.pi;
            final progress = _revealController.value;
            return CustomPaint(
              painter: _UnlockLight(phase, progress, milestone),
              child: Center(
                child: Transform.translate(
                  offset: Offset(
                    0,
                    (1 - _tileScale.value) * 42 + math.sin(phase * 6) * 5,
                  ),
                  child: Transform.scale(
                    scale: _tileScale.value,
                    child: _RevealTile(
                      style: style,
                      angle: angle,
                      width: size * .635,
                      tile: tile,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Orthographic projection of a tile rotating about its vertical axis.
/// Both planes meet at the same seam. At 90 degrees only the edge is visible.
class _RevealTile extends StatelessWidget {
  final TileStyle style;
  const _RevealTile({
    required this.style,
    required this.tile,
    required this.angle,
    required this.width,
  });

  final TileDefinition tile;
  final double angle;
  final double width;

  @override
  Widget build(BuildContext context) {
    final back = angle > math.pi / 2;
    final height = width * 1.34;
    final depth = width * .18;
    final facing = math.cos(angle).abs();
    final side = math.sin(angle);
    final faceWidth = width * facing;
    final edgeWidth = depth * side;
    final silhouette = faceWidth + edgeWidth;
    final radius = BorderRadius.circular(width * (.036 + .066 * facing));
    final shade = (1 - facing) * .36;
    final edgeLight = .18 + .27 * (1 - side) + .08 * math.cos(angle);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .48 - .16 * side),
            blurRadius: width * (.13 - .06 * side),
            offset: Offset(width * (.035 + .045 * side), height * .06),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: SizedBox(
          key: const ValueKey('unlock-tile-body'),
          width: silhouette,
          height: height,
          child: ColoredBox(
            color: const Color(0xff693114),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (edgeWidth > .01)
                  Positioned(
                    left: back ? 0 : faceWidth,
                    width: edgeWidth,
                    height: height,
                    child: DecoratedBox(
                      key: const ValueKey('unlock-wood-edge'),
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: switch (style) {
                            TileStyle.ivory => [
                              const Color(0xff926331),
                              Colors.white.withValues(alpha: edgeLight),
                              const Color(0x16ffe3b1),
                              const Color(0x40915a18),
                              const Color(0xffffecc8),
                              const Color(0xff98622d),
                            ],
                            TileStyle.jade => [
                              const Color(0xff003829),
                              const Color(
                                0xffbbffdf,
                              ).withValues(alpha: edgeLight),
                              const Color(0x2029c375),
                              const Color(0x55002514),
                              const Color(0xff80eab1),
                              const Color(0xff02472e),
                            ],
                            TileStyle.wood => [
                              const Color(0xff341504),
                              const Color(
                                0xffffc470,
                              ).withValues(alpha: edgeLight),
                              const Color(0x20692e09),
                              const Color(0x550f0300),
                              const Color(0xffe59846),
                              const Color(0xff52230b),
                            ],
                          },
                          stops: const [0, .09, .29, .84, .96, 1],
                        ),
                      ),
                      child: Stack(
                        children: [
                          // Keep the same strip of grain visible throughout the turn.
                          Positioned(
                            left: (edgeWidth - width * 1.34 * side) / 2,
                            width: width * 1.34 * side,
                            top: -height * .18,
                            height: height * 1.36,
                            child: Image.asset(style.back, fit: BoxFit.fill),
                          ),
                          const Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0x99ffdc99),
                                    Colors.transparent,
                                    Colors.transparent,
                                    Colors.black54,
                                  ],
                                  stops: [0, .035, .94, 1],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (faceWidth > .01)
                  Positioned(
                    left: back ? edgeWidth : 0,
                    width: width,
                    height: height,
                    child: Transform.scale(
                      alignment: Alignment.centerLeft,
                      scaleX: facing,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(width * .097),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _face(back, width, height),
                            ColoredBox(
                              color: Colors.black.withValues(alpha: shade),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _face(bool back, double w, double h) {
    // Crop transparent padding and the pre-painted side of each artwork family.
    final asset = style.face(tile);
    if (!back && asset == null) {
      return Center(
        child: Text(tile.symbol, style: AppTextStyles.archiveDisplayLarge),
      );
    }
    final crop = style != TileStyle.wood
        ? const Rect.fromLTWH(.092, .085, .82, .80)
        : back
        ? const Rect.fromLTWH(.093, .063, .77, .817)
        : tile.isHeritage
        ? const Rect.fromLTWH(.065, .063, .83, .83)
        : const Rect.fromLTWH(.09, .076, .797, .796);
    final imageWidth = w / crop.width;
    final imageHeight = h / crop.height;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -crop.left * imageWidth,
          top: -crop.top * imageHeight,
          width: imageWidth,
          height: imageHeight,
          child: back
              ? TileBackWidget(
                  width: imageWidth,
                  height: imageHeight,
                  style: style,
                )
              : Image.asset(asset!, fit: BoxFit.fill),
        ),
      ],
    );
  }
}

class _UnlockLight extends CustomPainter {
  const _UnlockLight(this.phase, this.progress, this.milestone);
  final double phase, progress;
  final bool milestone;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final buildup = Curves.easeInOut.transform((progress * 2).clamp(0.0, 1.0));
    final r = size.width * (.43 + .33 * buildup);
    final burst = ((progress * 3000 - 2300) / 700).clamp(0.0, 1.0);
    final paint = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xffffd967), Color(0x96ffac26), Color(0x00ffb32e)],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, paint);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(phase);
    paint.shader = RadialGradient(
      colors: [
        milestone ? const Color(0xbaffed91) : const Color(0x88ffed91),
        const Color(0x00ffd24e),
      ],
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: r));
    final ray = Path()
      ..moveTo(0, 0)
      ..lineTo(r, -r * .075)
      ..lineTo(r, r * .075)
      ..close();
    final rays = milestone ? 24 : 16;
    for (var i = 0; i < rays; i++) {
      canvas.drawPath(ray, paint);
      canvas.rotate(math.pi * 2 / rays);
    }
    canvas.restore();
    paint.shader = null;
    for (var i = 0; i < (milestone ? 48 : 25); i++) {
      final a = i * 2.4 + phase;
      final pulse = .5 + .5 * math.sin(i + phase * 8);
      final flash = math.sin(burst * math.pi);
      final radius = r * (.48 + (i % 7) * .055 + .18 * flash);
      final pos = c + Offset(math.cos(a), math.sin(a) * .82) * radius;
      final d = (1 + pulse * 3 + flash * 4) * (milestone ? 1.3 : 1);
      paint.color = const Color(
        0xffffefad,
      ).withValues(alpha: .35 + .65 * pulse);
      canvas.drawPath(
        Path()
          ..moveTo(pos.dx, pos.dy - d * 1.5)
          ..relativeLineTo(d * .25, d * 1.25)
          ..relativeLineTo(d, d * .25)
          ..relativeLineTo(-d, d * .25)
          ..relativeLineTo(-d * .25, d * 1.25)
          ..relativeLineTo(-d * .25, -d * 1.25)
          ..relativeLineTo(-d, -d * .25)
          ..relativeLineTo(d, -d * .25)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_UnlockLight old) =>
      phase != old.phase ||
      progress != old.progress ||
      milestone != old.milestone;
}
