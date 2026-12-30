import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/entry_flow/arch_scene.dart';
import '../../core/config/developer_tools_config.dart';
import '../../core/constants/chapter_data.dart';
import '../../core/constants/level_challenge.dart';
import '../../core/constants/level_data.dart';
import '../../core/constants/tile_data.dart';
import '../../core/economy/economy_models.dart';
import '../../core/theme/game_skin.dart';
import '../../core/theme/game_menu_theme.dart';
import '../../core/utils/analytics_service.dart';
import '../../models/game_launch_config.dart';
import '../../providers/economy_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/game_menu_components.dart';
import '../../widgets/next_collection_unlock.dart';
import '../result/result_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final economy = ref.watch(economyProvider);
    final savedGame = ref.read(storageServiceProvider).getActiveGameSummary();
    final nextLevel = progress.nextUnfinishedLevelId;
    if (TickerMode.valuesOf(context).enabled &&
        AnalyticsService.startup.isRunning) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
          AnalyticsService.homeReady(economy.cowries, savedGame != null);
        }
      });
    }
    final actionLevel = savedGame?.levelId ?? nextLevel;

    return Scaffold(
      backgroundColor: context.skin.secondary.highlight,
      body: Stack(
        fit: StackFit.expand,
        children: [
          LandmarkScene(
            chapter: chapterForLevel(nextLevel ?? kImplementedFinalLevelId),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: GameMenuEntrance(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final compact = box.maxHeight < 600;
                    final side = compact ? 58.0 : 70.0;
                    final shortcutTop = box.maxHeight * .38;
                    return Stack(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Align(
                                heightFactor: 1,
                                alignment: Alignment.centerLeft,
                                child: GameCurrencyDisplay(
                                  amount: economy.cowries,
                                  showLabel: false,
                                  showGoldRim: false,
                                ),
                              ),
                            ),
                            const SizedBox(width: 3),
                            GameIconButton(
                              label: 'Journey progress',
                              artwork: GameArtwork.progress,
                              onPressed: () => _showProgress(context),
                            ),
                            const SizedBox(width: 6),
                            GameIconButton(
                              label: 'Shop',
                              artwork: GameArtwork.shop,
                              onPressed: () => context.push('/shop'),
                            ),
                            const SizedBox(width: 6),
                            GameIconButton(
                              label: 'Settings',
                              artwork: GameArtwork.settings,
                              onPressed: () {
                                AnalyticsService.logSettingsOpened('home');
                                context.push('/settings');
                              },
                            ),
                          ],
                        ),

                        Positioned(
                          left: 0,
                          top: shortcutTop,
                          child: GameShortcut(
                            label: 'Daily',
                            order: 0,
                            artwork: Image.asset(
                              GameArtwork.daily,
                              excludeFromSemantics: true,
                              alignment: Alignment.bottomCenter,
                            ),
                            color: context.skin.accent,
                            size: side,
                            onPressed: () => context.push('/daily-reward'),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          top: shortcutTop,
                          child: GameShortcut(
                            label: 'Journey',
                            order: 1,
                            artwork: Image.asset(
                              GameArtwork.journey,
                              excludeFromSemantics: true,
                              alignment: Alignment.bottomCenter,
                            ),
                            color: context.skin.accent,
                            size: side,
                            onPressed: () => context.push('/journey'),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          top: shortcutTop + side + 8,
                          child: GameShortcut(
                            label: 'Collection',
                            order: 2,
                            artwork: const GameCollectionTiles(),
                            color: context.skin.accent,
                            size: side,
                            onPressed: () {
                              AnalyticsService.logTilePreviewOpened();
                              context.push('/tile-preview');
                            },
                          ),
                        ),
                        Align(
                          alignment: const Alignment(0, .68),
                          child: Semantics(
                            button: true,
                            hint: savedGame != null
                                ? 'Resume saved game'
                                : 'Play',
                            child: GamePrimaryButton(
                              key: const ValueKey('home-continue'),
                              detail: LevelChallenge.preview(actionLevel),
                              onPressed: () {
                                if (!ref
                                    .read(storageServiceProvider)
                                    .hasCompletedEntryDiscovery()) {
                                  AnalyticsService.logPlayPressed(
                                    null,
                                    path: 'tutorial',
                                  );
                                  context.go('/tutorial');
                                  return;
                                }
                                if (savedGame != null) {
                                  AnalyticsService.logPlayPressed(
                                    savedGame.levelId,
                                    path: "resume",
                                  );
                                  context.push(
                                    '/game/${savedGame.levelId}',
                                    extra: GameLaunchConfig(
                                      levelId: savedGame.levelId,
                                      launchMode:
                                          GameLaunchMode.normalProgression,
                                      resumeSavedGame: true,
                                    ),
                                  );
                                  return;
                                }
                                final levelId = ref
                                    .read(progressProvider)
                                    .nextUnfinishedLevelId;
                                AnalyticsService.logPlayPressed(levelId);
                                if (levelId == null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'All Current Levels Completed',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                context.push(
                                  '/game/$levelId',
                                  extra: GameLaunchConfig(
                                    levelId: levelId,
                                    launchMode:
                                        GameLaunchMode.normalProgression,
                                  ),
                                );
                              },

                              width: box.maxWidth.clamp(0.0, 380) * .66,
                              height: compact ? 73 : 91,
                              label: actionLevel == null
                                  ? 'JOURNEY COMPLETE'
                                  : 'Level $actionLevel',
                            ),
                          ),
                        ),
                        if (progress.shouldShowHowToPlayPrompt &&
                            ref
                                .read(storageServiceProvider)
                                .hasCompletedEntryDiscovery())
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: SizedBox(
                              height: 48,
                              child: Center(
                                child: GamePrimaryButton(
                                  tone: GameTone.secondary,
                                  width: 172,
                                  height: 48,
                                  label: 'HOW TO PLAY',
                                  onPressed: () =>
                                      context.push('/tutorial?replay=1'),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showProgress(BuildContext context) {
    showGamePanel<void>(
      context: context,
      title: 'Journey Progress',
      closeLabel: 'Close progress',
      summary: const _ChapterSummary(),
      builder: (dialogContext) => _ProgressDetails(
        onCollection: () {
          Navigator.of(dialogContext).pop();
          context.push('/tile-preview');
        },
        onDebugReveal: () {
          Navigator.of(dialogContext).pop();
          showDebugUnlockRevealPreview(context);
        },
      ),
    );
  }
}

class _ChapterSummary extends ConsumerWidget {
  const _ChapterSummary();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final chapter = chapterForLevel(
      progress.nextUnfinishedLevelId ?? kImplementedFinalLevelId,
    );
    return Row(
      children: [
        Image.asset(
          GameArtwork.progress,
          width: 62,
          height: 66,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: context.skin.border,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.skin.accent, width: 1.5),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!progress.hasCompletedAllLevels)
                  Text(
                    'Current Chapter',
                    style: context.skin.caption.copyWith(
                      color: context.skin.tint,
                    ),
                  ),
                Text(
                  progress.hasCompletedAllLevels
                      ? 'Current Journey Complete'
                      : chapter.destination,
                  style: context.skin.heading.copyWith(
                    color: GameMenuTheme.cream,
                    fontSize: 17,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProgressDetails extends ConsumerWidget {
  const _ProgressDetails({
    required this.onCollection,
    required this.onDebugReveal,
  });
  final VoidCallback onCollection;
  final VoidCallback onDebugReveal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final economy = ref.watch(economyProvider);
    final milestone = ref.watch(nextCollectionUnlockProvider);
    final next = milestone == null
        ? null
        : kAllTiles.firstWhere((tile) => tile.id == milestone.tileId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GameProgressBar(
          value:
              progress.highestCompletedLevel / kImplementedCampaignLevelCount,
          label: 'Campaign completion',
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 14,
          runSpacing: 6,
          children: [
            Text(
              'Levels ${progress.highestCompletedLevel}/$kImplementedCampaignLevelCount',
            ),
            Text(
              'Stars ${progress.totalStars}/$kImplementedMaximumCampaignStars',
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in const [
              ('Hints', BoosterType.hint),
              ('Undos', BoosterType.undo),
              ('Shuffles', BoosterType.shuffle),
              ('Open Path', BoosterType.openPath),
            ])
              DecoratedBox(
                decoration: BoxDecoration(
                  color: context.skin.tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: Text(
                    '${item.$1} ${economy.boosterCount(item.$2)}',
                    style: context.skin.caption,
                  ),
                ),
              ),
          ],
        ),
        if (next != null && milestone != null) ...[
          const SizedBox(height: 18),
          Container(
            key: const ValueKey('next-collection-unlock'),
            padding: const EdgeInsets.only(top: 14),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Color(0xffdecca3), width: 1.5),
              ),
            ),
            child: Row(
              children: [
                if (next.assetPath != null) ...[
                  Image.asset(
                    next.assetPath!,
                    width: 56,
                    height: 72,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${next.isHeritage ? 'Next heritage tile' : 'Next symbol'}: ${next.name}",
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Clear Level ${milestone.completedLevel} to add it to your Collection.',
                        style: context.skin.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GamePrimaryButton(
            label: 'View Collection',
            tone: GameTone.collection,
            onPressed: onCollection,
          ),
        ],
        if (developerToolsEnabled) ...[
          const SizedBox(height: 10),
          TextButton(
            onPressed: onDebugReveal,
            style: TextButton.styleFrom(foregroundColor: context.skin.mutedInk),
            child: const Text('TEST SYMBOL REVEAL'),
          ),
        ],
      ],
    );
  }
}
