import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

class AnalyticsService {
  AnalyticsService._();

  static FirebaseAnalytics? _analytics;

  static void initialize() {
    _analytics = FirebaseAnalytics.instance;
  }

  static void logAppOpen() => _log((analytics) => analytics.logAppOpen());

  static void logPlayPressed(int? levelId) => _event(
        'play_pressed',
        levelId == null ? null : {'level_id': levelId},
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

  static void logLevelStarted(int levelId, String difficulty) => _event(
        'level_started',
        {'level_id': levelId, 'difficulty': difficulty},
      );

  static void logLevelCompleted(
    int levelId,
    String difficulty,
    int score,
    int stars,
    int secondsElapsed,
  ) =>
      _event('level_completed', {
        'level_id': levelId,
        'difficulty': difficulty,
        'score': score,
        'stars': stars,
        'seconds_elapsed': secondsElapsed,
      });

  static void logLevelFailed(
    int levelId,
    String difficulty,
    int score,
    String reason,
  ) =>
      _event('level_failed', {
        'level_id': levelId,
        'difficulty': difficulty,
        'score': score,
        'reason': reason,
      });

  static void logHintUsed(int levelId, String difficulty) => _event(
        'hint_used',
        {'level_id': levelId, 'difficulty': difficulty},
      );

  static void logShuffleUsed(int levelId, String difficulty) => _event(
        'shuffle_used',
        {'level_id': levelId, 'difficulty': difficulty},
      );

  static void logPauseUsed(int levelId, String difficulty) => _event(
        'pause_used',
        {'level_id': levelId, 'difficulty': difficulty},
      );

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
  static void logEntryReturningSplashCompleted(
          {required bool skipped, required bool immediate}) =>
      _event(
          skipped
              ? 'entry_returning_splash_skipped'
              : 'entry_returning_splash_completed',
          {'immediate': immediate});

  static void logTutorialStarted({required bool replay}) => _event(
        'tutorial_started',
        {'replay': replay},
      );

  static void logTutorialStepCompleted(int step, bool replay) =>
      _event('tutorial_step_completed', {'step': step, 'replay': replay});

  static void logTutorialSkipped(int step, bool replay) =>
      _event('tutorial_skipped', {'step': step, 'replay': replay});

  static void logTutorialCompleted(bool replay) =>
      _event('tutorial_completed', {'replay': replay});

  static void logResetProgress() => _event('reset_progress');

  static void logWalletChanged(String reason, int amount) => _event(
        'wallet_changed',
        {'reason': reason, 'amount': amount},
      );

  static void logBoosterChanged(String booster, String reason, int amount) =>
      _event(
        'booster_changed',
        {'booster': booster, 'reason': reason, 'amount': amount},
      );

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
      _event('purchase_attempt', {'product_id': productId});

  static void logPurchaseSuccess(String productId) =>
      _event('purchase_success', {'product_id': productId});

  static void logPurchaseFailure(String productId, String reason) =>
      _event('purchase_failure', {
        'product_id': productId,
        'reason': reason,
      });

  static void logRestorePurchases(String result, int restoredCount) =>
      _event('restore_purchases', {
        'result': result,
        'restored_count': restoredCount,
      });

  static void logRewardedAdRequested(String placement) =>
      _event('rewarded_ad_requested', {'placement': placement});

  static void logRewardedAdCompleted(String placement) =>
      _event('rewarded_ad_completed', {'placement': placement});

  static void logRewardedAdFailed(String placement, String reason) =>
      _event('rewarded_ad_failed', {
        'placement': placement,
        'reason': reason,
      });

  static void logRewardedAdLimitReached(String placement, String reason) =>
      _event('rewarded_ad_limit_reached', {
        'placement': placement,
        'reason': reason,
      });

  static void logRewardedAdRequestBlocked(
    String placement,
    String reason,
  ) =>
      _event('rewarded_ad_request_blocked', {
        'placement': placement,
        'reason': reason,
      });

  static void logDailyRewardAdAlreadyClaimed() =>
      _event('daily_reward_ad_already_claimed');

  static void logShopGiftClaimCount(int used, int limit) =>
      _event('shop_gift_claim_count', {
        'used': used,
        'limit': limit,
      });

  static void logDoubleCowriesAlreadyClaimed() =>
      _event('double_cowries_already_claimed');

  static void logRetryAssistanceAlreadyUsed() =>
      _event('retry_assistance_already_used');

  static void logInterstitialShown(String placement) =>
      _event('interstitial_shown', {'placement': placement});

  static void logInterstitialSkipped(String placement, String reason) =>
      _event('interstitial_skipped', {
        'placement': placement,
        'reason': reason,
      });

  static void logRemoveAdsEntitlement(bool active, String source) =>
      _event('remove_ads_entitlement', {
        'active': active,
        'source': source,
      });

  static void _event(
    String name, [
    Map<String, Object>? parameters,
  ]) =>
      _log(
        (analytics) => analytics.logEvent(
          name: name,
          parameters: parameters,
        ),
      );

  static void _log(
    Future<void> Function(FirebaseAnalytics analytics) operation,
  ) {
    final analytics = _analytics;
    if (analytics == null) return;

    unawaited(
      operation(analytics).catchError((Object error) {
        debugPrint('[AnalyticsService] $error');
      }),
    );
  }
}
