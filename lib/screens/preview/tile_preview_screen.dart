import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/tile_data.dart';
import '../../core/constants/tile_unlock_data.dart';
import '../../core/theme/game_skin.dart';
import '../../core/theme/game_menu_theme.dart';
import '../../widgets/game_menu_components.dart';
import '../../widgets/menu/menu_screen.dart';
import '../../widgets/next_collection_unlock.dart';
import '../../models/tile_model.dart';
import '../../providers/economy_provider.dart';
import '../../providers/settings_provider.dart';
import '../game/widgets/tile_widget.dart';
import '../../widgets/tile_back.dart';

class TilePreviewScreen extends ConsumerStatefulWidget {
  const TilePreviewScreen({super.key, this.initialTileId = 'gye_nyame'});

  final String initialTileId;

  @override
  ConsumerState<TilePreviewScreen> createState() => _TilePreviewScreenState();
}

class _TilePreviewScreenState extends ConsumerState<TilePreviewScreen> {
  static const _thumbnailWidth = 58.0;
  static const _thumbnailSpacing = 8.0;
  static const _thumbnailHorizontalPadding = 12.0;

  late final PageController _previewController;
  final _previewKey = GlobalKey();
  late final ScrollController _thumbnailController;
  late int _selectedIndex;
  final _lastSelection = <bool, int>{};

  @override
  void initState() {
    super.initState();
    final initialIndex = kAllTiles.indexWhere((t) => t.id == widget.initialTileId);
    _selectedIndex = initialIndex >= 0 ? initialIndex : 0;
    _previewController = PageController(initialPage: _selectedIndex);
    _thumbnailController = ScrollController();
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
    _lastSelection[kAllTiles[_selectedIndex].isHeritage] = _selectedIndex;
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
    final def = kAllTiles[_selectedIndex];
    final economy = ref.watch(economyProvider);
    final service = ref.read(economyServiceProvider);
    final unlocked = economy.unlockedCollectionIds.contains(def.id);
    final nextUnlock = ref.watch(nextCollectionUnlockProvider);
    final isNextPreview = nextUnlock?.tileId == def.id;

    final unlockLevel = unlockLevelForTileId(def.id);
    final heritageStart = kAllTiles.indexWhere((tile) => tile.isHeritage);
    final category = def.isHeritage
        ? kHeritageTiles
        : kAllTiles.take(heritageStart);
    final owned = category
        .where((tile) => economy.unlockedCollectionIds.contains(tile.id))
        .length;
    final requirement = unlockLevel == null
        ? 'Unlock through the Grand Archive'
        : 'Clear Level $unlockLevel to unlock';
    return GameMenuScreen(
      title: 'Tile Collection',
      artwork: const GameCollectionTiles(),
      child: Column(
        children: [
          GamePanel(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  spacing: 6,
                  children: [
                    for (final heritage in [false, true])
                      Expanded(
                        child: Semantics(
                          selected: heritage == def.isHeritage,
                          child: GamePrimaryButton(
                            label: heritage ? 'Heritage' : 'Adinkra',
                            height: 48,
                            tone: def.isHeritage == heritage
                                ? GameTone.collection
                                : GameTone.secondary,
                            onPressed: () {
                              if (heritage != def.isHeritage) {
                                _selectTile(
                                  _lastSelection[heritage] ??
                                      (heritage ? heritageStart : 0),
                                );
                              }
                            },
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '$owned of ${category.length} collected',
                  style: context.skin.body,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: GameProgressBar(
                    value: owned / category.length,
                    label: 'Collection progress',
                  ),
                ),
                SizedBox(
                  key: _previewKey,
                  height: 174,
                  child: PageView.builder(
                    key: const ValueKey('tile-preview-page-view'),
                    controller: _previewController,
                    itemCount: kAllTiles.length,
                    onPageChanged: (index) =>
                        _selectTile(index, animatePreview: false),
                    itemBuilder: (context, index) {
                      final previewDef = kAllTiles[index];
                      final previewUnlocked = economy.unlockedCollectionIds
                          .contains(previewDef.id);
                      final previewTile = TileModel(
                        def: previewDef,
                        row: 0,
                        col: 0,
                      );
                      final previewAssetPath = style.face(previewDef);
                      final canPreview =
                          previewUnlocked ||
                          nextUnlock?.tileId == previewDef.id;

                      return Center(
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          child: canPreview && previewAssetPath != null
                              ? Image.asset(
                                  previewAssetPath,
                                  width: 180,
                                  height: 180,
                                  fit: BoxFit.contain,
                                )
                              : canPreview
                              ? IgnorePointer(
                                  child: TileWidget(
                                    tile: previewTile,
                                    width: 128,
                                    height: 170,
                                    showSuitCode: false,
                                    forceHideName: true,
                                  ),
                                )
                              : _LockedCollectionTile(
                                  isHeritage: previewDef.isHeritage,
                                  width: 128,
                                  height: 170,
                                  lockSize: 38,
                                ),
                        ),
                      );
                    },
                  ),
                ),
                if (unlocked || isNextPreview || def.isHeritage) ...[
                  Text(
                    unlocked || isNextPreview ? def.name : 'Undiscovered Portrait',
                    style: context.skin.heading,
                    textAlign: TextAlign.center,
                  ),
                  if (def.isHeritage && (unlocked || isNextPreview))
                    Text('Ghana Heritage', style: context.skin.caption),
                  const SizedBox(height: 4),
                ],
                Text(
                  unlocked
                      ? def.meaning
                      : isNextPreview
                      ? '$requirement. ${def.isHeritage ? "Unlock to read their story" : "Unlock to read its meaning"}'
                      : requirement,
                  style: context.skin.body,
                  textAlign: TextAlign.center,
                ),
                if (unlocked)
                  Text(
                    service.collectionUnlockSource(def.id),
                    style: context.skin.caption,
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: 12),
                Container(
                  height: 88,
                  decoration: BoxDecoration(
                    color: context.skin.ink,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ListView.separated(
                    controller: _thumbnailController,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    itemCount: kAllTiles.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final t = kAllTiles[index];
                      final isSelected = index == _selectedIndex;
                      final tileUnlocked = economy.unlockedCollectionIds
                          .contains(t.id);
                      return Semantics(
                        selected: isSelected,
                        button: true,
                        label: tileUnlocked ? t.name : null,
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
                                      ? Border.all(
                                          color: GameMenuTheme.gold,
                                          width: 2.5,
                                        )
                                      : Border.all(
                                          color: Colors.transparent,
                                          width: 2.5,
                                        ),
                                ),
                                child: IgnorePointer(
                                  child: tileUnlocked
                                      ? TileWidget(
                                          tile: TileModel(
                                            def: t,
                                            row: 0,
                                            col: 0,
                                          ),
                                          width: isSelected ? 50 : 44,
                                          height: isSelected ? 66 : 58,
                                        )
                                      : SizedBox(
                                          width: isSelected ? 50 : 44,
                                          height: isSelected ? 66 : 58,
                                          child: _LockedCollectionTile(
                                            isHeritage: t.isHeritage,
                                            width: isSelected ? 50 : 44,
                                            height: isSelected ? 66 : 58,
                                            lockSize: isSelected ? 18 : 16,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          if (nextUnlock != null) ...[
            const SizedBox(height: 12),
            NextCollectionUnlock(
              onPreview: (id) {
                _selectTile(kAllTiles.indexWhere((tile) => tile.id == id));
                Scrollable.ensureVisible(
                  _previewKey.currentContext!,
                  alignment: .35,
                  duration: GameMotion.duration(context, GameMotion.panel),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _LockedCollectionTile extends ConsumerWidget {
  const _LockedCollectionTile({
    required this.width,
    required this.height,
    required this.lockSize,
    this.isHeritage = false,
  });

  final double width;
  final double height;
  final double lockSize;
  final bool isHeritage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(settingsProvider.select((s) => s.tileStyle));
    return Semantics(
      label: isHeritage
          ? 'Locked Ghana Heritage portrait'
          : 'Locked Adinkra symbol',
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: 0.58,
            child: TileBackWidget(width: width, height: height, style: style),
          ),
          Container(
            width: lockSize * 1.55,
            height: lockSize * 1.55,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: context.skin.ink.withValues(alpha: 0.78),
              border: Border.all(
                color: GameMenuTheme.gold.withValues(alpha: 0.5),
              ),
            ),
            child: Icon(
              Icons.lock_outline,
              color: GameMenuTheme.cream,
              size: lockSize,
            ),
          ),
        ],
      ),
    );
  }
}
