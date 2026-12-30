import 'dart:async';
import 'dart:math';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

import '../../models/game_state.dart';
import '../ads/ad_ids.dart';

class AnalyticsService {
  AnalyticsService._();

  static FirebaseAnalytics? _analytics;

  static void initialize() {
    _analytics = FirebaseAnalytics.instance;
  }

  static bool _restricted = false;

  static void restrictMeasurement() {
    if (_restricted) return;
    _log((analytics) => analytics.setAnalyticsCollectionEnabled(false));
    _restricted = true;
  }

  static void ageSurvey(String event, String cohort, {String? band}) {
    if (_restricted) return;
    _event(event, {
      'install_cohort': cohort,
      if (band != null) 'age_band': band,
    });
  }

  static void logAppOpen() => _log((analytics) => analytics.logAppOpen());

  static void logPlayPressed(int? levelId, {String path = 'new'}) => _event(
    'play_pressed',
    {'entry_path': path, if (levelId != null) 'level_id': levelId},
  );

  static void logNextGamePressed(int levelId) =>
      _event('next_game_pressed', {'level_id': levelId});

  static void logLevelRetried(int levelId) =>
      _event('level_retried', {'level_id': levelId});

  static void logScreenView(String screenName) => _log(
    (analytics) => analytics.logScreenView(
      screenName: screenName,
      screenClass: screenName,
    ),
  );

  static final _random = Random.secure();
  static String newId() => List.generate(
    4,
    (_) => _random.nextInt(1 << 30).toRadixString(16).padLeft(8, '0'),
  ).join();

  static final startup = Stopwatch();
  static void homeReady(int balance, bool saved) {
    if (!startup.isRunning) return;
    startup.stop();
    _event('home_ready', {
      'elapsed_ms': startup.elapsedMilliseconds,
      'balance': balance,
      'has_save': saved,
    });
  }

  static void gameplay(
    String event,
    GameState game, [
    Map<String, Object> extra = const {},
  ]) {
    final id = game.attemptId;
    if (id == null) return;
    _event(event, {
      'attempt_id': id,
      'level_id': game.levelId,
      'difficulty': game.difficulty.name,
      'game_mode': game.trayMode ? 'tray' : 'classic',
      'score': game.score,
      'seconds_elapsed': game.secondsElapsed,
      'moves': game.moves,
      'pairs_left': game.remainingPairs,
      'hints': game.hintsUsed,
      'shuffles': game.shufflesUsed,
      'undos': 1 - game.freeUndosRemaining + game.extraUndosUsed,
      'refreshes': game.automaticRefreshes,
      ...extra,
    });
  }

  static void boardLoad(
    String event,
    String id,
    int level,
    String difficulty, {
    int? elapsed,
    String? source,
  }) => _event(event, {
    'attempt_id': id,
    'level_id': level,
    'difficulty': difficulty,
    if (source != null) 'entry_path': source,
    if (elapsed != null) 'elapsed_ms': elapsed,
  });

  static void logSettingsOpened(String source) =>
      _event('settings_opened', {'source': source});

  static void logTilePreviewOpened() => _event('tile_preview_opened');

  static void logOnboardingCompleted() => _event('onboarding_completed');

  static void logEntryFlowShown(String flowType) =>
      _event('entry_flow_shown', {'flow_type': flowType});
  static void logEntryDiscoveryMatch(int pairsFound) =>
      _event('entry_discovery_match', {'pairs_found': pairsFound});
  static void logEntryDiscoveryNoMatch() => _event('entry_discovery_no_match');
  static void logEntryDiscoverySkipped(String phase) =>
      _event('entry_discovery_skipped', {'phase': phase});
  static void logEntryPreferencesCompleted({required bool defaults}) =>
      _event('entry_preferences_completed', {'used_defaults': defaults});
  static void logEntryReturningSplashCompleted({
    required bool skipped,
    required bool immediate,
  }) => _event(
    skipped
        ? 'entry_returning_splash_skipped'
        : 'entry_returning_splash_completed',
    {'immediate': immediate},
  );

  static void logTutorialStarted({required bool replay}) =>
      _event('tutorial_started', {'replay': replay});

  static void logTutorialStepCompleted(int step, bool replay) =>
      _event('tutorial_step_completed', {'step': step, 'replay': replay});

  static void logTutorialSkipped(int step, bool replay) =>
      _event('tutorial_skipped', {'step': step, 'replay': replay});

  static void logTutorialCompleted(bool replay) =>
      _event('tutorial_completed', {'replay': replay});

  static void logRestoreMiss(int level) =>
      _event('board_restore_missed', {'level_id': level});

  static void logResetProgress() => _event('reset_progress');

  static void insufficientFunds(String reason, int price, int balance) =>
      _event('insufficient_cowries', {
        'reason': reason,
        'price': price,
        'balance': balance,
      });

  static void logWalletChanged(String reason, int amount, int balance) =>
      _event('wallet_changed', {
        'reason': reason,
        'amount': amount,
        'balance': balance,
      });

  static void logBoosterChanged(String booster, String reason, int amount) =>
      _event('booster_changed', {
        'booster': booster,
        'reason': reason,
        'amount': amount,
      });

  static void logDailyRewardClaimed(int day) =>
      _event('daily_reward_claimed', {'day': day});

  static void logCollectionUnlocked(String symbolId) =>
      _event('collection_unlocked', {'symbol_id': symbolId});

  static void logAchievementUnlocked(String achievementId) =>
      _event('achievement_unlocked', {'achievement_id': achievementId});

  static void logShopViewed(String section) =>
      _event('shop_viewed', {'section': section});

  static void logProductViewed(String productId) =>
      _event('product_viewed', {'product_id': productId});

  static void logPurchaseAttempt(String productId) =>
      _event('simulated_purchase_attempt', {'product_id': productId});

  static void logPurchaseSuccess(String productId) =>
      _event('simulated_purchase_success', {'product_id': productId});

  static void logPurchaseFailure(String productId, String reason) => _event(
    'simulated_purchase_failure',
    {'product_id': productId, 'reason': reason},
  );

  static void logRestorePurchases(String result, int restoredCount) => _event(
    'restore_purchases',
    {'result': result, 'restored_count': restoredCount},
  );

  static void offerShown(String placement) =>
      _event('reward_offer_shown', {'placement': placement});

  static void adEvent(
    String event,
    String placement,
    String requestId, {
    String format = 'rewarded',
    String? reason,
    int? code,
    int? micros,
    String? currency,
    String? precision,
  }) => _event(event, {
    'placement': placement,
    'request_id': requestId,
    'ad_format': format,
    'ad_inventory': AdIds.productionAdsEnabled ? 'production' : 'test',
    if (reason != null) 'reason': reason,
    if (code != null) 'error_code': code,
    if (micros != null) 'value_micros': micros,
    if (currency != null) 'currency': currency,
    if (precision != null) 'precision': precision,
  });

  static void logRewardedAdLimitReached(String placement, String reason) =>
      _event('rewarded_ad_limit_reached', {
        'placement': placement,
        'reason': reason,
      });

  static void logRewardedAdRequestBlocked(String placement, String reason) =>
      _event('rewarded_ad_request_blocked', {
        'placement': placement,
        'reason': reason,
      });

  static void logDailyRewardAdAlreadyClaimed() =>
      _event('daily_reward_ad_already_claimed');

  static void logShopGiftClaimCount(int used, int limit) =>
      _event('shop_gift_claim_count', {'used': used, 'limit': limit});

  static void logDoubleCowriesAlreadyClaimed() =>
      _event('double_cowries_already_claimed');

  static void logRetryAssistanceAlreadyUsed() =>
      _event('retry_assistance_already_used');

  static void logInterstitialShown(String placement) =>
      _event('interstitial_shown', {'placement': placement});

  static void logInterstitialSkipped(String placement, String reason) => _event(
    'interstitial_skipped',
    {'placement': placement, 'reason': reason},
  );

  static void logRemoveAdsEntitlement(bool active, String source) =>
      _event('remove_ads_entitlement', {'active': active, 'source': source});

  @visibleForTesting
  static void Function(String, Map<String, Object>)? observer;

  static void _event(String name, [Map<String, Object>? parameters]) {
    final values = <String, Object>{
      'build_type': kReleaseMode
          ? 'release'
          : kProfileMode
          ? 'profile'
          : 'debug',
      'schema_version': 2,
      'traffic_type_app':
          const bool.fromEnvironment('INTERNAL_TEST') || !kReleaseMode
          ? 'internal'
          : 'production',
      for (final entry in (parameters ?? const <String, Object>{}).entries)
        entry.key: entry.value is bool
            ? (entry.value == true ? 1 : 0)
            : entry.value,
    };
    observer?.call(name, values);
    _log((analytics) => analytics.logEvent(name: name, parameters: values));
  }

  static void _log(
    Future<void> Function(FirebaseAnalytics analytics) operation,
  ) {
    final analytics = _analytics;
    if (analytics == null || _restricted) return;

    unawaited(
      operation(analytics).catchError((Object error) {
        debugPrint('[AnalyticsService] $error');
      }),
    );
  }
}
