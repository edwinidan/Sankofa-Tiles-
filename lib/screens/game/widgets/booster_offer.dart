import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/economy/economy_config.dart';
import '../../../core/theme/game_menu_theme.dart';
import '../../../core/utils/analytics_service.dart';
import '../../../core/economy/economy_models.dart';
import '../../../core/monetization/monetization_models.dart';

import '../../../providers/economy_provider.dart';
import '../../../providers/game_provider.dart';
import '../../../providers/monetization_provider.dart';
import '../../../widgets/game_menu_components.dart';

enum _Choice { inventory, buy, video, retry }

Future<bool> offerAid(
  BuildContext context,
  WidgetRef ref,
  BoosterType type, {
  bool continuing = false,
  bool recovery = false,
  VoidCallback? retry,
}) async {
  final game = ref.read(gameProvider);
  final notifier = ref.read(gameProvider.notifier);
  final economy = ref.read(economyProvider);
  final wallet = ref.read(economyProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  void message(String text) =>
      messenger.showSnackBar(SnackBar(content: Text(text)));
  if (type == BoosterType.undo) {
    if (!game.canUndo) {
      message(
        game.trayMode
            ? 'Make a move first. Shuffling or resuming clears Undo.'
            : 'Make a match first. Shuffling or resuming clears Undo.',
      );
      return false;
    }
    if (game.freeUndosRemaining > 0) return notifier.undoLastMatch();
  }
  if (type == BoosterType.hint && game.tiles.any((tile) => tile.isHinted)) {
    message('A hint is already highlighted.');
    return false;
  }
  if (type == BoosterType.hint && game.trayMode && game.trayHintUids.isEmpty) {
    if (game.isStuck) {
      return offerAid(context, ref, BoosterType.openPath, recovery: true);
    }
    message('No pair available yet. Try another tile or Shuffle.');
    return false;
  }
  final count = economy.boosterCount(type);
  final price = continuing
      ? EconomyConfig.continuePrice
      : EconomyConfig.prices[type]!;
  final placement = switch (type) {
    BoosterType.hint => RewardedPlacement.freeHint,
    BoosterType.shuffle => RewardedPlacement.freeRescueShuffle,
    _ => null,
  };
  final title = continuing
      ? 'Tray Full'
      : switch (type) {
          BoosterType.hint => 'No Hints Left',
          BoosterType.shuffle => 'No Shuffles Left',
          BoosterType.undo => 'Extra Undo',
          BoosterType.openPath => 'Open Path',
        };
  final body = continuing
      ? 'Clear the tray and reshuffle the remaining tiles. Keep your score.'
      : switch (type) {
          BoosterType.undo => 'Restore your last move.',
          BoosterType.openPath =>
            'No safe match. Reshuffle and remove one pair automatically.',
          _ => 'Use 1 ${type.label} now or watch a short ad for a free one.',
        };
  var choice = _Choice.inventory;
  if (continuing ||
      count == 0 ||
      (type == BoosterType.openPath && !game.recoveryNeeded)) {
    if (placement != null) AnalyticsService.offerShown(placement.name);
    final selected = await showGamePanel<_Choice>(
      context: context,
      title: title,
      closeLabel: 'Close booster offer',
      builder: (dialog) => Column(
        children: [
          Text(body, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          if (!continuing && count > 0)
            GamePrimaryButton(
              label: 'Use ${type.label} ($count)',
              onPressed: () => Navigator.pop(dialog, _Choice.inventory),
            )
          else ...[
            GamePrimaryButton(
              label: '${continuing ? "Continue" : type.label} · $price Cowries',
              onPressed: economy.cowries < price
                  ? null
                  : () => Navigator.pop(dialog, _Choice.buy),
            ),
            if (economy.cowries < price)
              const Text('Not enough Cowries', textAlign: TextAlign.center),
          ],
          if (placement != null) ...[
            const SizedBox(height: 10),
            GamePrimaryButton(
              label: 'Watch Ad',
              tone: GameTone.reward,
              icon: Icons.ondemand_video_outlined,
              onPressed: () => Navigator.pop(dialog, _Choice.video),
            ),
          ],
          const SizedBox(height: 10),
          GamePrimaryButton(
            label: continuing ? 'Restart Free' : 'Cancel',
            tone: GameTone.secondary,
            onPressed: () =>
                Navigator.pop(dialog, continuing ? _Choice.retry : null),
          ),
        ],
      ),
    );
    if (!context.mounted || selected == null) return false;
    if (selected == _Choice.retry) {
      retry?.call();
      return true;
    }
    choice = selected;
    if (choice == _Choice.video) {
      final result = await ref
          .read(monetizationProvider.notifier)
          .completeRewardedAd(placement: placement!);
      if (!context.mounted) return false;
      if (!result.completed) {
        message(result.message);
        return false;
      }
    }
  }
  final used = await wallet.useAid(
    type: type,
    price: choice == _Choice.buy ? price : null,
    apply: () {
      if (!context.mounted) return false;
      final current = ref.read(gameProvider);
      if (current.attemptId != game.attemptId || current.moves != game.moves) {
        return false;
      }
      if (continuing) return notifier.continueFullTray();
      return switch (type) {
        BoosterType.undo => notifier.undoLastMatch(useBooster: true),
        BoosterType.hint => notifier.useHint(),
        BoosterType.shuffle =>
          recovery
              ? notifier.recoverWithShuffle()
              : notifier.shuffleRemaining(),
        BoosterType.openPath => notifier.recoverWithOpenPath(),
      };
    },
  );
  if (!used && context.mounted) {
    message('Could not use ${type.label}. Nothing was spent.');
  }
  return used;
}
