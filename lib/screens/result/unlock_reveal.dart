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
  late final Animation<double> _nameOpacity;
  late final Animation<Offset> _nameOffset;
  late final Animation<double> _meaningOpacity;
  late final Animation<double> _buttonOpacity;
  static const _landing = 2250 / 3000;
  bool _started = false;
  bool _accentPlayed = false;
  bool _lockPlayed = false;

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
    // Keep feedback on the visual timeline, including when a tap speeds it up.
    _revealController.addListener(() {
      final t = _revealController.value;
      if (t >= _landing) {
        _playRevealAccent();
      } else if (!_lockPlayed && t >= 1050 / 3000 && t < .5) {
        _lockPlayed = true;
        unawaited(ref.read(audioServiceProvider).playLockOpen());
      }
    });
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
    if (MediaQuery.disableAnimationsOf(context)) {
      _started = true;
      _ambient.stop();
      _revealController.value = 1;
      return;
    }

    if (_started) return;
    _started = true;

    // Decode the front while the back is visible to avoid a blank mid-flip.
    final face = ref.read(settingsProvider).tileStyle.face(widget.tile);
    if (face != null) {
      unawaited(precacheImage(AssetImage(face), context));
    }
    _ambient.repeat();
    _revealController.forward();
  }

  void _playRevealAccent() {
    if (!mounted || _accentPlayed) return;
    _accentPlayed = true;
    unawaited(ref.read(audioServiceProvider).playDiscovery());
    final intensity = ref.read(settingsProvider).hapticIntensity;
    HapticService.selectionClick(intensity);
  }

  void _finishReveal() {
    if (_revealController.value >= 1) return;
    // Don't stack a late lock click over the chime when skipping the turn.
    _lockPlayed = true;
    _revealController.animateTo(
      1,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _continue() {
    if (_revealController.value < 1) {
      _finishReveal();
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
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
                    Color(0xcb24475b),
                    Color(0xe50a2039),
                    Color(0xf5040d20),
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
                      onPressed: () {
                        _revealController.stop();
                        Navigator.of(context).pop(true);
                      },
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
              SizedBox(height: compact ? 15 : 18),
              _artifact(tile, compact ? 200 : 260, milestone),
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
                      color: cream,
                      fontSize: compact ? 28 : 34,
                      shadows: const [
                        Shadow(
                          color: Colors.black54,
                          blurRadius: 5,
                          offset: Offset(0, 2),
                        ),
                      ],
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
              letterSpacing: .4,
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
              fontWeight: FontWeight.w700,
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
            GamePrimaryButton(
              width: 268,
              height: 56,
              label: last ? 'CONTINUE' : 'NEXT SYMBOL',
              onPressed: _continue,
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
          animation: _revealController,
          builder: (context, _) {
            final progress = _revealController.value;
            final pose = _TilePose(progress);
            return AnimatedBuilder(
              animation: _ambient,
              child: Center(
                child: Transform.scale(
                  scale: pose.scale,
                  child: Transform.rotate(
                    angle: pose.roll,
                    child: RepaintBoundary(
                      child: _RevealTile(
                        style: style,
                        pose: pose,
                        width: size * .63,
                        tile: tile,
                      ),
                    ),
                  ),
                ),
              ),
              builder: (context, child) {
                final phase = _ambient.value * 2 * math.pi;
                return CustomPaint(
                  painter: _UnlockLight(phase, progress, milestone),
                  child: Transform.translate(
                    offset: Offset(
                      0,
                      size * pose.lift + math.sin(phase * 6) * 4,
                    ),
                    child: child,
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

// Time in milliseconds on the three-second reveal controller.
double _beat(double progress, int start, int end) =>
    ((progress * 3000 - start) / (end - start)).clamp(0.0, 1.0);

class _TilePose {
  _TilePose(double t) {
    final rise = Curves.easeInOutSine.transform(_beat(t, 0, 800));
    final turn = (1 - math.cos(math.pi * _beat(t, 1500, 2300))) / 2;
    final arc = math.sin(math.pi * turn);
    final settle = Curves.easeInOut.transform(_beat(t, 2250, 2650));
    final windup = math.sin(math.pi * _beat(t, 1450, 1850));
    final pop = math.sin(math.pi * _beat(t, 1970, 2580));
    // Reach the low point on the chime, then rebound and settle.
    final drop = _beat(t, 2080, 2250);
    final rebound = _beat(t, 2250, 2740);
    final bounce =
        .033 *
        drop *
        drop *
        (1 - rebound) *
        math.exp(-2.1 * rebound) *
        math.cos(2 * math.pi * rebound);
    yaw =
        ui.lerpDouble(math.pi - .30, .30, turn)! -
        .24 * math.sin(math.pi * _beat(t, 1900, 2600));
    pitch = .15 + .25 * (1 - rise) + .13 * arc - .05 * settle + bounce * 1.6;
    roll = -.16 * (1 - rise) - .055 * windup + .075 * arc;
    scale = .36 + .64 * rise - .06 * windup + .09 * pop;
    lift = .16 * (1 - rise) + .024 * windup - .04 * arc - .014 * pop + bounce;
    unlock = Curves.easeOutBack.transform(_beat(t, 1050, 1440));
    shine = _beat(t, 2110, 2780);
  }

  late final double yaw, pitch, roll, scale, lift, unlock, shine;
}

class _RevealTile extends StatelessWidget {
  const _RevealTile({
    required this.style,
    required this.tile,
    required this.pose,
    required this.width,
  });

  final TileStyle style;
  final TileDefinition tile;
  final _TilePose pose;
  final double width;

  @override
  Widget build(BuildContext context) {
    final height = width * 1.34;
    final depth = width * .18;
    final camera = width * 5;
    final facing = math.cos(pose.yaw);
    final back = facing < 0;
    final silhouette = width * facing.abs() + depth * math.sin(pose.yaw);
    final model = Matrix4.identity()
      ..setEntry(3, 2, -1 / camera)
      ..rotateX(pose.pitch)
      ..rotateY(-pose.yaw);
    // A plane stops facing the camera just before the tile turns edge-on.
    final visible = facing.abs() * math.cos(pose.pitch) > depth / (2 * camera);
    final face = model.clone()
      ..rotateY(back ? math.pi : 0)
      ..translateByDouble(0, 0, depth / 2, 1);
    return SizedBox(
      key: const ValueKey('unlock-tile-body'),
      width: silhouette,
      height: height,
      child: CustomPaint(
        key: const ValueKey('unlock-wood-edge'),
        painter: _TileEdge(model, width, depth, style),
        child: visible
            ? OverflowBox(
                minWidth: width,
                maxWidth: width,
                minHeight: height,
                maxHeight: height,
                child: Transform(
                  key: const ValueKey('unlock-face-plane'),
                  alignment: Alignment.center,
                  transform: face,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(width * .097),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: _TileEdge.base(style)),
                        _face(back, width, height),
                        if (back) CustomPaint(painter: _LockSeal(pose.unlock)),
                        ColoredBox(
                          color: Colors.black.withValues(
                            alpha: .42 * (1 - facing.abs()),
                          ),
                        ),
                        if (!back && pose.shine > 0 && pose.shine < 1)
                          CustomPaint(painter: _FaceShine(pose.shine)),
                      ],
                    ),
                  ),
                ),
              )
            : null,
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

/// Extrude the rounded face perimeter along its local Z axis. Each vertex uses
/// the same camera as the artwork, so the bevel stays attached through the turn.
class _TileEdge extends CustomPainter {
  const _TileEdge(this.model, this.width, this.depth, this.style);
  final Matrix4 model;
  final double width, depth;
  final TileStyle style;

  static Color base(TileStyle style) => switch (style) {
    TileStyle.wood => const Color(0xff88421a),
    TileStyle.jade => const Color(0xff05603e),
    TileStyle.ivory => const Color(0xffcfac7f),
  };

  static const _corners = [
    Alignment.bottomRight,
    Alignment.bottomLeft,
    Alignment.topLeft,
    Alignment.topRight,
  ];
  static final _perimeter = [
    for (var corner = 0; corner < _corners.length; corner++)
      for (var step = 0; step <= 8; step++)
        (
          _corners[corner],
          Offset.fromDirection((corner + step / 8) * math.pi / 2),
        ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final radius = width * .097;
    final center = size.center(Offset.zero);
    final rim = style == TileStyle.jade
        ? const Color(0xffacffcd)
        : const Color(0xffffe2a3);
    // Project the fixed light/view half-vector into the rotating tile's
    // local axes. The two bevels slope in opposite directions along Z.
    double halfVector(int axis) =>
        -.36 * model.entry(0, axis) -
        .32 * model.entry(1, axis) +
        .876 * model.entry(2, axis);
    final hx = halfVector(0), hy = halfVector(1), hz = halfVector(2);
    final vertices = <Offset>[];
    final colors = <Color>[];
    final indices = <int>[];
    const bands = [-.5, -.41, -.31, .32, .44, .5];
    final planes = [
      for (final z in bands)
        model.clone()..translateByDouble(0, 0, depth * z, 1),
    ];
    final inset = Rect.fromCenter(
      center: Offset.zero,
      width: width - 2 * radius,
      height: size.height - 2 * radius,
    );
    for (var i = 0; i <= _perimeter.length; i++) {
      final (corner, normal) = _perimeter[i % _perimeter.length];
      final point = corner.withinRect(inset) + normal * radius;
      final shade = Color.lerp(
        base(style),
        Colors.black,
        .23 + .22 * normal.dy,
      )!;
      final side = hx * normal.dx + hy * normal.dy;
      Color bevel(double direction) {
        final dot = (.8 * side + direction * .6 * hz).clamp(0.0, 1.0);
        final glint = math.pow(dot, 22).toDouble();
        final metal = Color.lerp(
          shade,
          rim,
          .28 + .42 * dot - .18 * normal.dy,
        )!;
        return Color.lerp(metal, const Color(0xfffffbe4), glint)!;
      }

      final reflection = math.pow(side.clamp(0.0, 1.0), 16).toDouble();
      colors.addAll([
        shade,
        bevel(-1),
        Color.lerp(base(style), rim, .45 * reflection)!,
        Color.lerp(shade, rim, .26 * reflection)!,
        bevel(1),
        shade,
      ]);
      for (final plane in planes) {
        vertices.add(center + MatrixUtils.transformPoint(plane, point));
      }
      if (i == 0) continue;
      final start = (i - 1) * bands.length;
      final tangent = vertices[start + bands.length] - vertices[start];
      final across = vertices[start + bands.length - 1] - vertices[start];
      // Cull the hidden side using the projected winding of each strip.
      if (tangent.dx * across.dy <= tangent.dy * across.dx) continue;
      for (var k = 0; k < bands.length - 1; k++) {
        final a = start + k, b = a + bands.length;
        indices.addAll([a, b, a + 1, a + 1, b, b + 1]);
      }
    }
    final mesh = ui.Vertices(
      ui.VertexMode.triangles,
      vertices,
      colors: colors,
      indices: indices,
    );
    canvas.drawVertices(mesh, BlendMode.src, Paint());
    mesh.dispose();
  }

  @override
  bool shouldRepaint(_TileEdge old) =>
      old.model != model || old.style != style || old.width != width;
}

class _LockSeal extends CustomPainter {
  const _LockSeal(this.open);
  final double open;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    canvas.translate(w / 2, size.height / 2);
    canvas.scale(w / 100);
    final gold = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xffe09a30),
          Color(0xfffff7c2),
          Color(0xffffcc51),
          Color(0xffcb731a),
        ],
      ).createShader(const Rect.fromLTRB(-18, -20, 18, 16));
    final ink = Paint()..color = const Color(0xff632f0d);
    final frame = Path()
      ..moveTo(0, -38)
      ..lineTo(32, 0)
      ..lineTo(0, 38)
      ..lineTo(-32, 0)
      ..close();
    canvas.drawPath(
      frame,
      ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawPath(
      frame,
      gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    for (final y in [-46.0, 46.0]) {
      canvas.drawCircle(Offset(0, y), 2, gold..style = PaintingStyle.fill);
    }
    final y = -7 - 7 * open;
    final shackle = Path()
      ..moveTo(-8, 2)
      ..lineTo(-8, y)
      ..arcToPoint(Offset(8, y), radius: const Radius.circular(8))
      ..lineTo(8, y + 6);
    canvas.drawPath(shackle, ink..strokeWidth = 5.5);
    canvas.drawPath(
      shackle,
      gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );
    final lock = RRect.fromLTRBR(-14, -3, 14, 17, const Radius.circular(4));
    canvas.drawRRect(lock.shift(const Offset(0, 1)), ink..strokeWidth = 2.5);
    canvas.drawRRect(lock, gold..style = PaintingStyle.fill);
    canvas.drawCircle(const Offset(0, 5), 3, ink..style = PaintingStyle.fill);
    canvas.drawRect(const Rect.fromLTRB(-1.5, 6, 1.5, 12), ink);
  }

  @override
  bool shouldRepaint(_LockSeal old) => open != old.open;
}

class _FaceShine extends CustomPainter {
  const _FaceShine(this.progress);
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final x = ui.lerpDouble(-.7, 1.7, progress)! * size.width;
    final delta = Offset(size.width * .44, size.width * .18);
    final center = Offset(x, size.height / 2);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          center - delta,
          center + delta,
          const [
            Color(0x00fffad7),
            Color(0x18fffad7),
            Color(0x6efffad7),
            Color(0x00fffad7),
          ],
          const [0, .29, .51, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_FaceShine old) => progress != old.progress;
}

class _UnlockLight extends CustomPainter {
  const _UnlockLight(this.phase, this.progress, this.milestone);
  final double phase, progress;
  final bool milestone;

  static final _star = Path()
    ..moveTo(0, -1.5)
    ..quadraticBezierTo(.1, -.1, 1, 0)
    ..quadraticBezierTo(.1, .1, 0, 1.5)
    ..quadraticBezierTo(-.1, .1, -1, 0)
    ..quadraticBezierTo(-.1, -.1, 0, -1.5)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final rise = Curves.easeOutCubic.transform(_beat(progress, 200, 1450));
    final burst = _beat(progress, 2050, 2850);
    final flash = math.sin(burst * math.pi);
    final radius = size.width * (.23 + .26 * rise);
    final light = Paint();
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);

    // Let the light spread sideways while keeping the title and name clear.
    canvas.save();
    canvas.scale(1.26, .91);
    final glow = Rect.fromCircle(center: Offset.zero, radius: radius * 1.38);
    light.shader = const RadialGradient(
      colors: [
        Color(0xfffff3a6),
        Color(0xfff6ac37),
        Color(0x73e38a1d),
        Color(0x15e38a1d),
        Color(0x00e38a1d),
      ],
      stops: [0, .38, .67, .88, 1],
    ).createShader(glow);
    canvas.drawOval(glow, light);
    canvas.rotate(phase);
    light.shader = RadialGradient(
      colors: [
        const Color(0xffffef9e).withValues(alpha: .48 + .4 * flash),
        const Color(0x00ffe481),
      ],
    ).createShader(glow);
    final ray = Path()
      ..lineTo(glow.right, -radius * .072)
      ..lineTo(glow.right, radius * .072)
      ..close();
    for (var i = 0; i < 18; i++) {
      canvas.drawPath(ray, light);
      canvas.rotate(math.pi / 9);
    }
    canvas.restore();

    // A moving pool of shadow gives the lift a fixed point of reference.
    final turn = math.sin(math.pi * _beat(progress, 1500, 2300));
    canvas.save();
    canvas.translate(0, size.height * .46);
    canvas.scale(1 - turn * .55, .11);
    final shadow = Rect.fromCircle(center: Offset.zero, radius: radius * .81);
    canvas.drawOval(
      shadow,
      light
        ..shader = const RadialGradient(
          colors: [Color(0xae140d09), Color(0x00140d09)],
        ).createShader(shadow),
    );
    canvas.restore();
    light.shader = null;

    for (var i = 0; i < (milestone ? 42 : 24); i++) {
      final angle = i * 2.4 + phase;
      final pulse = .5 + .5 * math.sin(i + phase * 8);
      final distance = radius * (.83 + (i % 7) * .065 + .22 * flash);
      final pos =
          Offset(math.cos(angle) * 1.12, math.sin(angle) * .83) * distance;
      final d = (1 + pulse * 3.5 + flash * 3) * (milestone ? 1.27 : 1);
      light.color = const Color(0xffffefad).withValues(alpha: .3 + .7 * pulse);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.scale(d);
      canvas.drawPath(_star, light);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_UnlockLight old) =>
      phase != old.phase ||
      progress != old.progress ||
      milestone != old.milestone;
}
