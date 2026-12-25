import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/chapter_data.dart';
import '../../core/theme/game_skin.dart';
import '../../core/theme/game_menu_theme.dart';
import '../../models/game_launch_config.dart';
import '../../providers/progress_provider.dart';
import '../../widgets/game_menu_components.dart';
import '../../widgets/menu/menu_screen.dart';

class JourneyScreen extends ConsumerStatefulWidget {
  const JourneyScreen({super.key});
  @override
  ConsumerState<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends ConsumerState<JourneyScreen> {
  ChapterDefinition? _selected;

  Future<void> _chooseChapter(
    ChapterDefinition selected,
    ProgressService progress,
  ) async {
    final chapter = await showGamePanel<ChapterDefinition>(
      context: context,
      title: 'Chapters',
      closeLabel: 'Close chapters',
      builder: (dialog) => Column(
        children: [
          for (final item in kChapters)
            ListTile(
              contentPadding: EdgeInsets.zero,
              selected: item == selected,
              selectedTileColor: GameMenuTheme.lightGold,
              leading: Icon(
                progress.isLevelCompleted(item.levelEnd)
                    ? Icons.check_circle
                    : progress.isLevelUnlocked(item.levelStart)
                    ? Icons.play_circle
                    : Icons.lock_outline,
                color: context.skin.ink,
              ),
              title: Text(
                '${item.index}. ${item.title}',
                style: context.skin.body,
              ),
              subtitle: Text(
                'Levels ${item.levelStart}-${item.levelEnd}',
                style: context.skin.caption,
              ),
              onTap: () => Navigator.of(dialog).pop(item),
            ),
        ],
      ),
    );
    if (mounted && chapter != null) setState(() => _selected = chapter);
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider);
    final next = progress.nextUnfinishedLevelId;
    final chapter =
        _selected ?? (next == null ? kChapters.last : chapterForLevel(next));
    final index = kChapters.indexOf(chapter);
    final levels = chapter.levels;
    final completed = levels
        .where((l) => progress.isLevelCompleted(l.id))
        .length;
    final stars = levels.fold(0, (sum, l) => sum + progress.getStars(l.id));
    return GameMenuScreen(
      title: 'Ghana Journey',
      artwork: Image.asset(GameArtwork.journey),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GamePanel(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    GameIconButton(
                      label: 'Previous chapter',
                      icon: Icons.chevron_left_rounded,
                      onPressed: index == 0
                          ? null
                          : () => setState(
                              () => _selected = kChapters[index - 1],
                            ),
                    ),
                    Expanded(
                      child: GamePressable(
                        onTap: () => _chooseChapter(chapter, progress),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 52),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Chapter ${chapter.index}',
                                      style: context.skin.caption,
                                    ),
                                  ),
                                  Icon(
                                    Icons.arrow_drop_down,
                                    color: context.skin.ink,
                                  ),
                                ],
                              ),
                              Text(
                                chapter.title,
                                style: context.skin.heading,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    GameIconButton(
                      label: 'Next chapter',
                      icon: Icons.chevron_right_rounded,
                      onPressed: index == kChapters.length - 1
                          ? null
                          : () => setState(
                              () => _selected = kChapters[index + 1],
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  chapter.meaning,
                  style: context.skin.caption,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 16,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '$completed/${levels.length} complete',
                      style: context.skin.body,
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: Color(0xffe99500),
                        ),
                        Flexible(
                          child: Text(
                            '$stars/${levels.length * 3} stars',
                            style: context.skin.body,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: GameProgressBar(
                    value: completed / levels.length,
                    label: 'Chapter progress',
                  ),
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, box) {
                    final columns = ((box.maxWidth + 8) / 56).floor().clamp(
                      1,
                      5,
                    );
                    final width = (box.maxWidth + 8) / columns - 8;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 11,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final level in levels)
                          SizedBox(
                            width: width,
                            height: width.clamp(56, 74),
                            child: _LevelChip(
                              levelId: level.id,
                              unlocked: progress.isLevelUnlocked(level.id),
                              completed: progress.isLevelCompleted(level.id),
                              stars: progress.getStars(level.id),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  completed == levels.length
                      ? '${chapter.featuredSymbol} mastered'
                      : 'Featured symbol: ${chapter.featuredSymbol}',
                  style: context.skin.body,
                  textAlign: TextAlign.center,
                ),
                Text(
                  completed == levels.length
                      ? 'Chapter complete'
                      : 'Clear each level to unlock the next.',
                  style: context.skin.caption,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (next != null)
            GamePrimaryButton(
              label: 'CONTINUE LEVEL $next',
              icon: Icons.play_arrow_rounded,
              onPressed: () => _play(context, next),
            )
          else
            GamePanel(
              child: Text(
                'Current Journey Complete',
                textAlign: TextAlign.center,
                style: context.skin.heading,
              ),
            ),
        ],
      ),
    );
  }
}

void _play(BuildContext context, int id) => context.push(
  '/game/$id',
  extra: GameLaunchConfig(
    levelId: id,
    launchMode: GameLaunchMode.normalProgression,
  ),
);

class _LevelChip extends StatelessWidget {
  const _LevelChip({
    required this.levelId,
    required this.unlocked,
    required this.completed,
    required this.stars,
  });
  final int levelId, stars;
  final bool unlocked, completed;

  @override
  Widget build(BuildContext context) {
    final tone = !unlocked
        ? GameTone.disabled
        : completed
        ? context.skin.secondary
        : context.skin.primary;
    final label = !unlocked
        ? 'Level $levelId locked'
        : completed
        ? 'Replay level $levelId, $stars stars'
        : 'Level $levelId, current';
    return Semantics(
      label: label,
      child: GamePressable(
        onTap: unlocked ? () => _play(context, levelId) : null,
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: unlocked
                    ? [tone.highlight, tone.face, tone.edge]
                    : [context.skin.tint, context.skin.track],
              ),
              border: Border.all(
                color: unlocked && !completed ? GameMenuTheme.gold : tone.edge,
                width: unlocked && !completed ? 2.5 : 1,
              ),
              boxShadow: [
                BoxShadow(color: tone.edge, offset: const Offset(0, 3)),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text(
                    '$levelId',
                    style: unlocked
                        ? GameMenuTheme.panelTitle.copyWith(fontSize: 21)
                        : context.skin.heading.copyWith(
                            color: context.skin.mutedInk,
                          ),
                  ),
                  if (!unlocked)
                    Icon(
                      Icons.lock_rounded,
                      size: 16,
                      color: context.skin.mutedInk,
                    )
                  else if (!completed)
                    const Text('Now', style: GameMenuTheme.badge)
                  else
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < 3; i++)
                          Icon(
                            Icons.star_rounded,
                            size: 16,
                            color: i < stars
                                ? GameMenuTheme.gold
                                : context.skin.ink,
                          ),
                      ],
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
