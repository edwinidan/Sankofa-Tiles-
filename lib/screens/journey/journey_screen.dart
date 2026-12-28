import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/chapter_data.dart';
import '../../core/theme/game_skin.dart';
import '../../core/theme/game_menu_theme.dart';
import '../../models/game_launch_config.dart';
import '../../providers/progress_provider.dart';
import '../../widgets/game_menu_components.dart';
import '../../core/router/navigation_helpers.dart';
import '../../features/entry_flow/arch_scene.dart';

class JourneyScreen extends ConsumerStatefulWidget {
  const JourneyScreen({super.key});
  @override
  ConsumerState<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends ConsumerState<JourneyScreen> {
  ChapterDefinition? _selected;
  double _dragDistance = 0;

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
                '${item.index}. ${item.destination}',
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

  Future<void> _showLevels(
    ChapterDefinition chapter,
    ProgressService progress,
  ) async {
    final levels = chapter.levels;
    final levelGrid = LayoutBuilder(
      builder: (context, box) {
        final columns = ((box.maxWidth + 8) / 56).floor().clamp(1, 5);
        final width = (box.maxWidth + 8) / columns - 8;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final level in levels)
              SizedBox(
                width: width,
                height: width.clamp(52, 58),
                child: _LevelChip(
                  levelId: level.id,
                  onPlay: () => Navigator.pop(context, level.id),
                  unlocked: progress.isLevelUnlocked(level.id),
                  completed: progress.isLevelCompleted(level.id),
                  stars: progress.getStars(level.id),
                ),
              ),
          ],
        );
      },
    );

    final chosen = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: GameMenuTheme.contentWidth),
      builder: (sheet) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: GamePanel(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        chapter.destination,
                        style: context.skin.heading,
                      ),
                    ),
                    GameIconButton(
                      label: 'Close levels',
                      icon: Icons.close_rounded,
                      onPressed: () => Navigator.pop(sheet),
                    ),
                  ],
                ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const SizedBox(height: 10),
                        levelGrid,
                        const SizedBox(height: 16),
                        Text(
                          chapter.featuredSymbol,
                          style: context.skin.heading,
                        ),
                        Text(
                          chapter.meaning,
                          style: context.skin.caption,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted && chosen != null && progress.isLevelUnlocked(chosen)) {
      _play(context, chosen);
    }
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
    final locked = !progress.isLevelUnlocked(chapter.levelStart);
    void move(int delta) {
      final target = index + delta;
      if (target >= 0 && target < kChapters.length) {
        setState(() => _selected = kChapters[target]);
      }
    }

    final current = next != null && chapter.containsLevel(next);
    void openLevels() => _showLevels(chapter, progress);
    final destinationTitle = GamePressable(
      onTap: () => _chooseChapter(chapter, progress),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Chapter ${chapter.index}', style: GameMenuTheme.body),
                  const Icon(Icons.arrow_drop_down, color: GameMenuTheme.navy),
                ],
              ),
              Text(
                chapter.destination,
                style: GameMenuTheme.heading.copyWith(
                  fontSize: 26,
                  shadows: const [
                    Shadow(
                      color: Colors.white,
                      offset: Offset(0, 1),
                      blurRadius: 2,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    size: 16,
                    color: GameMenuTheme.navy,
                  ),
                  Text(
                    chapter.location!,
                    style: GameMenuTheme.caption.copyWith(
                      color: GameMenuTheme.navy,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    final chapterNavigation = Row(
      children: [
        GameIconButton(
          label: 'Previous chapter',
          icon: Icons.chevron_left_rounded,
          onPressed: index == 0 ? null : () => move(-1),
        ),
        Expanded(
          child: Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xeefff8e6),
                borderRadius: BorderRadius.circular(26),
                boxShadow: GameMenuTheme.panelShadow,
              ),
              child: locked
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.lock_rounded,
                          color: GameMenuTheme.navy,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Complete Chapter $index to unlock',
                            textAlign: TextAlign.center,
                            style: GameMenuTheme.body,
                          ),
                        ),
                      ],
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$completed/${levels.length} levels',
                            style: GameMenuTheme.body,
                          ),
                          const SizedBox(width: 14),
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xffed9600),
                            size: 23,
                            semanticLabel: 'Stars',
                          ),
                          Text(
                            '$stars/${levels.length * 3}',
                            style: GameMenuTheme.body,
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
        GameIconButton(
          label: 'Next chapter',
          icon: Icons.chevron_right_rounded,
          onPressed: index == kChapters.length - 1 ? null : () => move(1),
        ),
      ],
    );
    return Scaffold(
      backgroundColor: GameMenuTheme.sky,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => _dragDistance = 0,
        onHorizontalDragUpdate: (details) => _dragDistance += details.delta.dx,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity.abs() > 150) {
            move(velocity < 0 ? 1 : -1);
          } else if (_dragDistance.abs() >= 48) {
            move(_dragDistance < 0 ? 1 : -1);
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 350),
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, if (current != null) current],
              ),
              child: Stack(
                key: ValueKey(chapter.index),
                fit: StackFit.expand,
                children: [
                  LandmarkScene(chapter: chapter),
                  if (locked) const ColoredBox(color: Color(0x38fff9e9)),
                ],
              ),
            ),

            // Keep the landmark unobstructed between the title and controls.
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, .16, .31, .64, 1],
                    colors: [
                      Color(0x33214b83),
                      Color(0x66ffffff),
                      Colors.transparent,
                      Colors.transparent,
                      Color(0x99132e44),
                    ],
                  ),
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
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            GameIconButton(
                              label: 'Back from Ghana Journey',
                              icon: Icons.arrow_back_rounded,
                              onPressed: () => safeBack(context),
                            ),
                            const Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Ghana Journey',
                                  style: GameMenuTheme.panelTitle,
                                ),
                              ),
                            ),
                            GameIconButton(
                              label: 'Choose chapter',
                              icon: Icons.grid_view_rounded,
                              onPressed: () =>
                                  _chooseChapter(chapter, progress),
                            ),
                          ],
                        ),
                        destinationTitle,
                        const Spacer(),
                        chapterNavigation,
                        if (!locked) ...[
                          const SizedBox(height: 12),
                          GamePrimaryButton(
                            width: 238,
                            height: 66,
                            label: current ? 'Level $next' : 'Replay levels',
                            onPressed: current
                                ? () => _play(context, next)
                                : openLevels,
                          ),
                          if (current)
                            TextButton(
                              onPressed: openLevels,
                              child: Text(
                                'View Levels',
                                style: GameMenuTheme.badge.copyWith(
                                  fontSize: 16,
                                ),
                              ),
                            ),
                        ] else
                          const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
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
    required this.onPlay,
    required this.unlocked,
    required this.completed,
    required this.stars,
  });
  final int levelId, stars;
  final VoidCallback onPlay;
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
        onTap: unlocked ? onPlay : null,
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
