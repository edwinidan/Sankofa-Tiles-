import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/tile_data.dart';
import '../../core/theme/game_skin.dart';
import '../../core/theme/game_menu_theme.dart';
import '../../widgets/game_menu_components.dart';
import '../../core/router/navigation_helpers.dart';
import '../../features/entry_flow/arch_scene.dart';
import '../../widgets/next_collection_unlock.dart';
import '../../models/tile_model.dart';
import '../../providers/economy_provider.dart';
import '../../providers/settings_provider.dart';
import '../game/widgets/tile_widget.dart';
import '../../widgets/symbol_story.dart';

class TilePreviewScreen extends ConsumerStatefulWidget {
  const TilePreviewScreen({super.key, this.initialTileId = 'gye_nyame'});

  final String initialTileId;

  @override
  ConsumerState<TilePreviewScreen> createState() => _TilePreviewScreenState();
}

class _TilePreviewScreenState extends ConsumerState<TilePreviewScreen> {
  late bool _heritage;
  final _selectedIds = <bool, String>{};

  @override
  void initState() {
    super.initState();
    _heritage = kHeritageIntroductions.containsKey(widget.initialTileId);
    _selectedIds[_heritage] = widget.initialTileId;
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = ref.watch(economyProvider).unlockedCollectionIds;
    final category = kAllTiles.where((tile) => tile.isHeritage == _heritage);
    final tiles = category.where((tile) => unlocked.contains(tile.id)).toList();
    final next = nextCollectionUnlock(unlocked, heritage: _heritage);
    final count = tiles.length;
    final hint = next == null
        ? null
        : Text(
            'Clear Level ${next.completedLevel} to unlock your ${count == 0 ? "first" : "next"} ${_heritage ? "Heritage tile" : "symbol"}.',
            key: const ValueKey('next-collection-unlock'),
            style: context.skin.caption,
            textAlign: TextAlign.center,
          );
    return _CollectionScene(
      header: Column(
        children: [
          Row(
            children: [
              GameIconButton(
                label: 'Back from Tile Collection',
                icon: Icons.arrow_back_rounded,
                onPressed: () => safeBack(context),
              ),
              const Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Tile Collection',
                      style: GameMenuTheme.panelTitle,
                    ),
                  ),
                ),
              ),
              const SizedBox.square(
                dimension: 48,
                child: GameCollectionTiles(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            spacing: 6,
            children: [
              for (final heritage in [false, true])
                Expanded(
                  child: Semantics(
                    selected: heritage == _heritage,
                    child: GamePrimaryButton(
                      label: heritage ? 'Heritage' : 'Adinkra',
                      height: 48,
                      tone: heritage == _heritage
                          ? GameTone.collection
                          : GameTone.secondary,
                      onPressed: () => setState(() => _heritage = heritage),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ),
      gallery: LayoutBuilder(
        builder: (context, box) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xeefff8e6),
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: GameMenuTheme.panelShadow,
                    ),
                    child: Text(
                      count == 1
                          ? '1 tile collected'
                          : '$count tiles collected',
                      style: GameMenuTheme.body,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (tiles.isNotEmpty)
                    _Gallery(
                      key: ValueKey(tiles.map((tile) => tile.id).join(',')),
                      tiles: tiles,
                      selectedId: _selectedIds[_heritage],
                      onSelected: (tile) =>
                          _selectedIds[tile.isHeritage] = tile.id,
                      height: (box.maxHeight - 36).clamp(0.0, double.infinity),
                      hint: hint,
                    )
                  else if (hint != null)
                    GamePanel(
                      child: SizedBox(width: double.infinity, child: hint),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CollectionScene extends StatelessWidget {
  const _CollectionScene({required this.header, required this.gallery});
  final Widget header;
  final Widget gallery;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GameMenuTheme.sky,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ArchScene(),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x55214b83),
                  Colors.transparent,
                  Color(0x88132e44),
                ],
                stops: [0, .32, 1],
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: GameMenuTheme.contentWidth,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                  child: Column(
                    children: [
                      header,
                      Expanded(child: gallery),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Gallery extends ConsumerStatefulWidget {
  const _Gallery({
    super.key,
    required this.tiles,
    required this.selectedId,
    required this.onSelected,
    required this.height,
    required this.hint,
  });
  final double height;
  final Widget? hint;
  final List<TileDefinition> tiles;
  final String? selectedId;
  final ValueChanged<TileDefinition> onSelected;

  @override
  ConsumerState<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends ConsumerState<_Gallery> {
  static const _thumbnailWidth = 58.0;
  static const _thumbnailSpacing = 8.0;
  static const _thumbnailHorizontalPadding = 12.0;

  late final PageController _previewController;
  final _thumbnailController = ScrollController(keepScrollOffset: false);
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    final index = widget.tiles.indexWhere(
      (tile) => tile.id == widget.selectedId,
    );
    _selectedIndex = index < 0 ? 0 : index;
    _previewController = PageController(
      initialPage: _selectedIndex,
      keepPage: false,
    );
    _scrollSelectedThumbnailIntoView(initial: true);
  }

  @override
  void dispose() {
    _previewController.dispose();
    _thumbnailController.dispose();
    super.dispose();
  }

  void _selectTile(int index, {bool animatePreview = true}) {
    if (index == _selectedIndex) {
      _scrollSelectedThumbnailIntoView();
      return;
    }

    final distance = (index - _selectedIndex).abs();
    widget.onSelected(widget.tiles[index]);
    setState(() => _selectedIndex = index);
    _scrollSelectedThumbnailIntoView();

    if (animatePreview && _previewController.hasClients) {
      if (distance > 1 || MediaQuery.disableAnimationsOf(context)) {
        _previewController.jumpToPage(index);
        return;
      }
      _previewController.animateToPage(
        index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _scrollSelectedThumbnailIntoView({bool initial = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_thumbnailController.hasClients) return;
      final position = _thumbnailController.position;
      final center =
          _thumbnailHorizontalPadding +
          _selectedIndex * (_thumbnailWidth + _thumbnailSpacing) +
          _thumbnailWidth / 2;
      final offset = (center - position.viewportDimension / 2).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (initial || MediaQuery.disableAnimationsOf(context)) {
        _thumbnailController.jumpTo(offset);
      } else {
        _thumbnailController.animateTo(
          offset,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final style = ref.watch(settingsProvider.select((s) => s.tileStyle));
    final def = widget.tiles[_selectedIndex];
    final service = ref.read(economyServiceProvider);
    final size = (widget.height - 274).clamp(220.0, 460.0);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: widget.height),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          SizedBox(
            height: size,
            child: Stack(
              alignment: Alignment.center,
              fit: StackFit.expand,
              children: [
                const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          Color(0xffffeda3),
                          Color(0x99fff1c0),
                          Color(0x00fff1c0),
                        ],
                        radius: .49,
                      ),
                    ),
                  ),
                ),
                PageView.builder(
                  key: const ValueKey('tile-preview-page-view'),
                  controller: _previewController,
                  itemCount: widget.tiles.length,
                  onPageChanged: (index) =>
                      _selectTile(index, animatePreview: false),
                  itemBuilder: (context, index) {
                    final previewDef = widget.tiles[index];
                    final previewTile = TileModel(
                      def: previewDef,
                      row: 0,
                      col: 0,
                    );
                    final previewAssetPath = style.face(previewDef);
                    return Center(
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        child: previewAssetPath != null
                            ? Image.asset(
                                previewAssetPath,
                                width: size,
                                height: size,
                                fit: BoxFit.contain,
                              )
                            : IgnorePointer(
                                child: TileWidget(
                                  tile: previewTile,
                                  width: size * .68,
                                  height: size * .91,
                                  showSuitCode: false,
                                  forceHideName: true,
                                ),
                              ),
                      ),
                    );
                  },
                ),
                if (_selectedIndex > 0)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: GameIconButton(
                      label: 'Previous tile',
                      icon: Icons.chevron_left_rounded,
                      onPressed: () => _selectTile(_selectedIndex - 1),
                    ),
                  ),
                if (_selectedIndex < widget.tiles.length - 1)
                  Align(
                    alignment: Alignment.centerRight,
                    child: GameIconButton(
                      label: 'Next tile',
                      icon: Icons.chevron_right_rounded,
                      onPressed: () => _selectTile(_selectedIndex + 1),
                    ),
                  ),
              ],
            ),
          ),
          GamePanel(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                Text(
                  service.collectionUnlockSource(def.id),
                  style: context.skin.caption,
                  textAlign: TextAlign.center,
                ),
                Text(
                  def.name,
                  style: context.skin.heading.copyWith(fontSize: 24),
                  textAlign: TextAlign.center,
                ),
                if (def.isHeritage)
                  Text('Ghana Heritage', style: context.skin.caption),
                Text(
                  def.meaning,
                  style: context.skin.body,
                  textAlign: TextAlign.center,
                ),
                if (!def.isHeritage)
                  SymbolStoryButton(tile: def, color: context.skin.body.color)
                else
                  const SizedBox(height: 10),
                _thumbnails(context),
                if (widget.hint != null) ...[
                  const SizedBox(height: 8),
                  widget.hint!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _thumbnails(BuildContext context) => Container(
    height: 88,
    decoration: BoxDecoration(
      color: context.skin.ink,
      borderRadius: BorderRadius.circular(14),
    ),
    child: ListView.separated(
      controller: _thumbnailController,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      itemCount: widget.tiles.length,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final t = widget.tiles[index];
        final isSelected = index == _selectedIndex;
        return Semantics(
          selected: isSelected,
          button: true,
          label: t.name,
          child: GestureDetector(
            key: ValueKey('tile-preview-thumbnail-${t.id}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _selectTile(index),
            child: SizedBox(
              width: _thumbnailWidth,
              height: double.infinity,
              child: Center(
                child: AnimatedContainer(
                  duration: GameMotion.duration(
                    context,
                    const Duration(milliseconds: 150),
                  ),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: isSelected
                        ? Border.all(color: GameMenuTheme.gold, width: 2.5)
                        : Border.all(color: Colors.transparent, width: 2.5),
                  ),
                  child: IgnorePointer(
                    child: TileWidget(
                      tile: TileModel(def: t, row: 0, col: 0),
                      width: isSelected ? 50 : 44,
                      height: isSelected ? 66 : 58,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
