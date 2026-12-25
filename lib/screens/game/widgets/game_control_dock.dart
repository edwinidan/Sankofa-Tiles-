import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/game_menu_theme.dart';
import '../../../core/economy/economy_models.dart';
import '../../../core/monetization/monetization_models.dart';
import '../../../models/game_state.dart';
import '../../../providers/economy_provider.dart';
import '../../../providers/game_provider.dart';
import '../../../providers/monetization_provider.dart';
import '../../../widgets/game_menu_components.dart';
import 'gameplay_button.dart';

class GameControlDock extends ConsumerWidget {
  const GameControlDock({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gameState = ref.watch(gameProvider);
    final notifier = ref.read(gameProvider.notifier);
    final economy = ref.watch(economyProvider);
    final economyNotifier = ref.read(economyProvider.notifier);
    final isPlaying = gameState.status == GameStatus.playing;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final buttonDiameter = (constraints.maxWidth * 0.18).clamp(
              52.0,
              68.0,
            );

            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Expanded(
                  child: GameplayButton(
                    showLabel: true,
                    diameter: buttonDiameter,
                    icon: Icons.undo_rounded,
                    label: gameState.freeUndosRemaining > 0
                        ? 'Undo (free)'
                        : 'Undo used',
                    explanation:
                        'Restore your last match. One free Undo per board.',
                    onTap: isPlaying
                        ? () {
                            if (!gameState.canUndo) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    gameState.freeUndosRemaining == 0
                                        ? 'Your free Undo has been used for this board.'
                                        : 'Undo restores your last match. Make a match first; refreshing or resuming a board clears Undo.',
                                  ),
                                ),
                              );
                              return;
                            }
                            final used = notifier.undoLastMatch();
                            if (used) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Last match restored'),
                                  duration: Duration(milliseconds: 1100),
                                ),
                              );
                            }
                          }
                        : null,
                  ),
                ),
                Expanded(
                  child: GameplayButton(
                    showLabel: true,
                    diameter: buttonDiameter,
                    artwork: GameArtwork.booster(BoosterType.hint),
                    label: 'Hint ${economy.boosterCount(BoosterType.hint)}',
                    onTap: isPlaying
                        ? () async {
                            final messenger = ScaffoldMessenger.of(context);
                            if (economy.boosterCount(BoosterType.hint) <= 0) {
                              final confirmed =
                                  await _showRewardedBoosterConfirmation(
                                    context,
                                    title: 'No Hints Left',
                                    body:
                                        'Watch a short ad to receive 1 free Hint?',
                                  );
                              if (!context.mounted || !confirmed) return;
                              final result = await ref
                                  .read(monetizationProvider.notifier)
                                  .completeRewardedAd(
                                    placement: RewardedPlacement.freeHint,
                                  );
                              if (!context.mounted) return;
                              if (!result.completed) {
                                messenger.showSnackBar(
                                  SnackBar(content: Text(result.message)),
                                );
                                return;
                              }
                            }
                            if (await economyNotifier.spendBooster(
                              BoosterType.hint,
                            )) {
                              final used = notifier.useHint();
                              if (!used) {
                                await economyNotifier.addBooster(
                                  BoosterType.hint,
                                  1,
                                  reason: 'hint_refund',
                                );
                              }
                            }
                          }
                        : null,
                  ),
                ),
                Expanded(
                  child: GameplayButton(
                    showLabel: true,
                    diameter: buttonDiameter,
                    artwork: GameArtwork.booster(BoosterType.shuffle),
                    label:
                        'Shuffle ${economy.boosterCount(BoosterType.shuffle)}',
                    onTap: isPlaying
                        ? () async {
                            final messenger = ScaffoldMessenger.of(context);
                            if (economy.boosterCount(BoosterType.shuffle) <=
                                0) {
                              final confirmed =
                                  await _showRewardedBoosterConfirmation(
                                    context,
                                    title: 'No Shuffles Left',
                                    body:
                                        'Watch a short ad to receive 1 free Shuffle?',
                                  );
                              if (!context.mounted || !confirmed) return;
                              final result = await ref
                                  .read(monetizationProvider.notifier)
                                  .completeRewardedAd(
                                    placement:
                                        RewardedPlacement.freeRescueShuffle,
                                  );
                              if (!context.mounted) return;
                              if (!result.completed) {
                                messenger.showSnackBar(
                                  SnackBar(content: Text(result.message)),
                                );
                                return;
                              }
                            }
                            if (await economyNotifier.spendBooster(
                              BoosterType.shuffle,
                            )) {
                              final used = notifier.shuffleRemaining();
                              if (!used) {
                                await economyNotifier.addBooster(
                                  BoosterType.shuffle,
                                  1,
                                  reason: 'shuffle_refund',
                                );
                              }
                            }
                          }
                        : null,
                  ),
                ),
                Expanded(
                  child: GameplayButton(
                    showLabel: true,
                    diameter: buttonDiameter,
                    icon: gameState.status == GameStatus.paused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    label: gameState.status == GameStatus.paused
                        ? 'Resume'
                        : 'Pause',
                    onTap: gameState.status == GameStatus.paused
                        ? notifier.resumeGame
                        : (isPlaying ? notifier.pauseGame : null),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Future<bool> _showRewardedBoosterConfirmation(
  BuildContext context, {
  required String title,
  required String body,
}) async {
  final confirmed = await showGamePanel<bool>(
    context: context,
    title: title,
    closeLabel: 'Close booster offer',
    builder: (dialog) => Column(
      children: [
        Text(body, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        GamePrimaryButton(
          label: 'Watch Ad',
          tone: GameTone.reward,
          icon: Icons.ondemand_video_outlined,
          onPressed: () => Navigator.of(dialog).pop(true),
        ),
        const SizedBox(height: 10),
        GamePrimaryButton(
          label: 'Cancel',
          tone: GameTone.secondary,
          onPressed: () => Navigator.of(dialog).pop(false),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
