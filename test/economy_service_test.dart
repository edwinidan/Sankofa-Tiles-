import 'package:sankofa_tiles/core/utils/analytics_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sankofa_tiles/providers/economy_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sankofa_tiles/core/economy/economy_config.dart';
import 'package:sankofa_tiles/core/economy/economy_models.dart';
import 'package:sankofa_tiles/core/economy/economy_service.dart';
import 'package:sankofa_tiles/core/constants/tile_unlock_data.dart';
import 'package:sankofa_tiles/core/utils/storage_service.dart';
import 'package:sankofa_tiles/models/game_state.dart';

Future<StorageService> _storage(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  final storage = StorageService();
  await storage.init();
  return storage;
}

Map<String, Object> _allAchievementsClaimed() => {
      for (final achievement in EconomyConfig.achievements)
        'achievement_claimed_${achievement.id}': true,
    };

const _wonLevelOne = GameState(
  tiles: [],
  status: GameStatus.won,
  difficulty: DifficultyMode.normal,
  score: 999999,
  moves: 12,
  hintsUsed: 0,
  secondsElapsed: 30,
  levelId: 1,
  bestStreak: 5,
  shufflesUsed: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('starter wallet is issued once and preserves existing balances', () async {
    final fresh = await _storage({});
    await fresh.prepareStarterWallet();
    expect(fresh.getCowries(), 200);
    for (final entry in EconomyConfig.starterStock.entries) {
      expect(fresh.getBooster(entry.key), entry.value);
    }
    await fresh.setCowries(0);
    await fresh.setBooster(BoosterType.undo, 0);
    await fresh.prepareStarterWallet();
    expect(fresh.getCowries(), 0);
    expect(fresh.getBooster(BoosterType.undo), 0);
    final existing = await _storage({'highest_completed_level': 7, 'economy_cowries': 42});
    await existing.prepareStarterWallet();
    expect(existing.getCowries(), 42);
    expect(existing.getBooster(BoosterType.hint), 0);
  });

  test('failed assistance refunds the original payment and prevents overlap', () async {
    final storage = await _storage({'economy_cowries': 60});
    final wallet = EconomyNotifier(EconomyService(storage));
    addTearDown(wallet.dispose);
    final purchase = wallet.useAid(type: BoosterType.hint, price: 60, apply: () => false);
    expect(await wallet.useAid(type: BoosterType.hint, price: 60, apply: () => true), isFalse);
    expect(await purchase, isFalse);
    expect(storage.getCowries(), 60);
    await wallet.addBooster(BoosterType.undo, 1, reason: 'test');
    expect(await wallet.useAid(type: BoosterType.undo, apply: () => false), isFalse);
    expect(storage.getBooster(BoosterType.undo), 1);
    expect(await wallet.useAid(type: BoosterType.shuffle, price: 150, apply: () => true), isFalse);
    expect(storage.getCowries(), 60);
  });

  test('only five distinct first clears earn the streak bonus', () async {
    final storage = await _storage(_allAchievementsClaimed());
    final service = EconomyService(storage);
    for (final id in [1,2,3,4,4,5]) {
      await service.grantLevelRewards(gameState: _wonLevelOne.copyWith(levelId: id),
        previousStars: 0, wasCompleted: false);
    }
    expect(storage.getCowries(), 5 * (20 + 10) + 75);
    expect(storage.consecutiveClears, 0);
    expect(EconomyConfig.clearReward(10), 40);
    expect(EconomyConfig.clearReward(15), 40);
    expect(EconomyConfig.clearReward(20), 60);
  });

  test(
    'wallet analytics exclude duplicates and distinguish rejected spends',
    () async {
      final economy = EconomyService(await _storage({}));
      final events = <(String, Map<String, Object>)>[];
      AnalyticsService.observer = (name, params) => events.add((name, params));
      addTearDown(() => AnalyticsService.observer = null);
      for (var i = 0; i < 2; i++) {
        await economy.addCowries(
          25,
          reason: 'daily_reward',
          transactionId: 'private',
        );
      }
      await economy.spendCowries(10, reason: 'hint');
      await economy.spendCowries(20, reason: 'shuffle');
      expect(events.map((e) => e.$1), [
        'wallet_changed',
        'wallet_changed',
        'insufficient_cowries',
      ]);
      expect(events[1].$2['amount'], -10);
      expect(events.last.$2['balance'], 15);
      expect(events.toString(), isNot(contains('private')));
    },
  );

  test('adds and spends Cowries without allowing negative balances', () async {
    final storage = await _storage({});
    final economy = EconomyService(storage);

    expect(await economy.addCowries(100, reason: 'test'), isTrue);
    expect(storage.getCowries(), 100);
    expect(await economy.spendCowries(35, reason: 'test'), isTrue);
    expect(storage.getCowries(), 65);
    expect(await economy.spendCowries(999, reason: 'test'), isFalse);
    expect(storage.getCowries(), 65);
  });

  test(
      'Level 380 earns its chapter reward once despite a legacy chapter-19 receipt',
      () async {
    final storage = await _storage({
      'campaign_progress_schema_version': 4,
      'highest_completed_level': 379,
      'completed_379': true,
      'economy_cowries': 1234,
      'economy_tx_chapter:19:complete': true,
      ..._allAchievementsClaimed(),
    });
    final economy = EconomyService(storage);
    final won =
        _wonLevelOne.copyWith(levelId: 380, difficulty: DifficultyMode.relaxed);
    final first = await economy.grantLevelRewards(
        gameState: won, previousStars: 0, wasCompleted: false);
    final expected = EconomyConfig.clearReward(380) +
        EconomyConfig.perfectClearCowries +
        EconomyConfig.chapterCompletionCowries;
    expect(first.chapterCompleted, isTrue);
    expect(first.cowries, expected);
    expect(storage.getCowries(), 1234 + expected);
    expect(storage.hasEconomyTransaction('chapter:19:complete'), isTrue);
    expect(
        storage.hasEconomyTransaction('chapter:19:level:380:complete'), isTrue);
    final retry = await economy.grantLevelRewards(
        gameState: won, previousStars: 0, wasCompleted: false);
    expect(retry.cowries, 0);
    expect(storage.getCowries(), 1234 + expected);
  });

  test('transaction IDs make wallet grants idempotent', () async {
    final storage = await _storage({});
    final economy = EconomyService(storage);

    expect(
      await economy.addCowries(
        50,
        reason: 'test',
        transactionId: 'same_tx',
      ),
      isTrue,
    );
    expect(
      await economy.addCowries(
        50,
        reason: 'test',
        transactionId: 'same_tx',
      ),
      isFalse,
    );
    expect(storage.getCowries(), 50);
  });

  test('booster inventory spends and rejects zero inventory', () async {
    final storage = await _storage({});
    final economy = EconomyService(storage);

    expect(await economy.spendBooster(BoosterType.hint), isFalse);
    expect(
      await economy.addBooster(BoosterType.hint, 2, reason: 'test'),
      isTrue,
    );
    expect(storage.getBooster(BoosterType.hint), 2);
    expect(await economy.spendBooster(BoosterType.hint), isTrue);
    expect(storage.getBooster(BoosterType.hint), 1);
  });

  test('daily rewards cannot be claimed twice on the same day', () async {
    final storage = await _storage({});
    final economy = EconomyService(storage);
    final day = DateTime(2026, 6, 24);

    final first = await economy.claimDailyReward(day);
    final second = await economy.claimDailyReward(day);

    expect(first.cowries, EconomyConfig.dailyRewards.first.cowries);
    expect(second.hasRewards, isFalse);
    expect(storage.getCowries(), EconomyConfig.dailyRewards.first.cowries);
  });

  test('level rewards grant first clear once and restrict replay farming',
      () async {
    final storage = await _storage({});
    final economy = EconomyService(storage);

    final first = await economy.grantLevelRewards(
      gameState: _wonLevelOne,
      previousStars: 0,
      wasCompleted: false,
    );
    final replay = await economy.grantLevelRewards(
      gameState: _wonLevelOne,
      previousStars: 3,
      wasCompleted: true,
    );

    expect(first.cowries, greaterThan(0));
    expect(replay.cowries, 0);
    expect(first.unlockedSymbols, orderedEquals(tileIdsUnlockedAtLevel(1)));
    expect(replay.unlockedSymbols, isEmpty);
    expect(storage.getCowries(), first.cowries);
  });

  test('star improvement rewards only new stars', () async {
    final storage = await _storage(_allAchievementsClaimed());
    final economy = EconomyService(storage);

    final summary = await economy.grantLevelRewards(
      gameState: _wonLevelOne,
      previousStars: 1,
      wasCompleted: true,
    );

    expect(summary.cowries, EconomyConfig.perfectClearCowries);
  });

  test('achievements are claim-once', () async {
    final storage = await _storage({});
    final economy = EconomyService(storage);

    final first = await economy.grantLevelRewards(
      gameState: _wonLevelOne,
      previousStars: 0,
      wasCompleted: false,
    );
    final second = await economy.grantLevelRewards(
      gameState: _wonLevelOne,
      previousStars: 3,
      wasCompleted: true,
    );

    expect(first.achievements, isNotEmpty);
    expect(second.achievements, isEmpty);
  });

  test('collection unlocks backfill from existing progress', () async {
    final storage = await _storage({'highest_completed_level': 5});
    final economy = EconomyService(storage);

    final state = economy.loadState();

    expect(
      state.unlockedCollectionIds,
      equals({
        ...tileIdsUnlockedThroughLevel(5),
        ...legacyV1TileIdsUnlockedThroughLevel(5),
      }),
    );
  });

  test('collection unlock sources come from the unlock rule table', () async {
    final storage = await _storage({});
    final economy = EconomyService(storage);
    final finalTile =
        tileIdsUnlockedAtLevel(kCollectionScheduleFinalLevel).last;

    expect(economy.collectionUnlockSource('aban'), 'Starter Collection');
    expect(
      economy.collectionUnlockSource(finalTile),
      'Unlocked at Level 400',
    );
  });

  test('corrupted negative balances and boosters recover safely', () async {
    final storage = await _storage({
      'economy_cowries': -500,
      'economy_booster_hint': -2,
    });

    expect(storage.getCowries(), 0);
    expect(storage.getBooster(BoosterType.hint), 0);
  });
}
