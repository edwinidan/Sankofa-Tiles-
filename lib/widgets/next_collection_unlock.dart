import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/level_data.dart';
import '../core/constants/tile_data.dart';
import '../core/constants/tile_unlock_data.dart';
import '../providers/economy_provider.dart';

/// Only advertise rewards that can be earned in the shipped campaign.
TileUnlockMilestone? nextCollectionUnlock(
  Set<String> unlocked, {
  bool? heritage,
}) {
  for (final milestone in kTileUnlockMilestones) {
    if (milestone.completedLevel <= kImplementedFinalLevelId &&
        !unlocked.contains(milestone.tileId) &&
        (heritage == null ||
            kHeritageIntroductions.containsKey(milestone.tileId) == heritage)) {
      return milestone;
    }
  }
  return null;
}

final nextCollectionUnlockProvider = Provider<TileUnlockMilestone?>((ref) {
  return nextCollectionUnlock(ref.watch(economyProvider).unlockedCollectionIds);
});
