import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/economy/economy_models.dart';
import '../../../models/game_state.dart';
import '../../../providers/economy_provider.dart';
import '../../../providers/game_provider.dart';
import '../../../widgets/menu/menu_artwork.dart';
import 'gameplay_button.dart';
import 'booster_offer.dart';

class GameControlDock extends ConsumerWidget {
  const GameControlDock({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gameState = ref.watch(gameProvider);
    final economy = ref.watch(economyProvider);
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
                    empty:
                        gameState.freeUndosRemaining == 0 &&
                        economy.boosterCount(BoosterType.undo) == 0,
                    label: gameState.freeUndosRemaining > 0
                        ? 'Undo (free)'
                        : 'Undo ${economy.boosterCount(BoosterType.undo)}',
                    explanation:
                        'Restore your last move. One free Undo per board.',
                    onTap: isPlaying
                        ? () => offerAid(context, ref, BoosterType.undo)
                        : null,
                  ),
                ),
                Expanded(
                  child: GameplayButton(
                    showLabel: true,
                    diameter: buttonDiameter,
                    artwork: GameArtwork.booster(BoosterType.hint),
                    empty: economy.boosterCount(BoosterType.hint) == 0,
                    label: 'Hint ${economy.boosterCount(BoosterType.hint)}',
                    onTap: isPlaying
                        ? () => offerAid(context, ref, BoosterType.hint)
                        : null,
                  ),
                ),
                Expanded(
                  child: GameplayButton(
                    showLabel: true,
                    diameter: buttonDiameter,
                    artwork: GameArtwork.booster(BoosterType.shuffle),
                    empty: economy.boosterCount(BoosterType.shuffle) == 0,
                    label:
                        'Shuffle ${economy.boosterCount(BoosterType.shuffle)}',
                    onTap: isPlaying
                        ? () => offerAid(context, ref, BoosterType.shuffle)
                        : null,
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
