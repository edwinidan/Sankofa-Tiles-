# Analytics Event Map

## Initialization

`AnalyticsService.initialize()` stores `FirebaseAnalytics.instance` after Firebase initializes. Every log call is a no-op when analytics is unavailable, so Firebase startup failure does not block app usage.

The router installs `_AnalyticsNavigatorObserver`, which attempts to log screen views for named routes.

## Events

| Event | Parameters | Called from |
|---|---|---|
| `home_ready` | `elapsed_ms`, `balance`, `has_save` | First enabled home frame per process, measured from Dart startup. |
| `board_requested`, `board_load_failed` | `attempt_id`, `level_id`, `difficulty`, entry path or elapsed time | Board generation, separate from gameplay outcomes. |
| `board_restore_missed` | `level_id` | Explicit resume fell back to new board. |
| `board_ready` | `elapsed_ms` | First playing frame from game screen initialization or restart. |
| `first_match` | `assisted` | First pair per attempt, including Open Path assistance. |
| `level_suspended`, `level_resumed` | `reason` or `legacy_save` | Home or background, and saved board restoration. Foreground unpause emits `pause_ended`. |
| `level_abandoned` | `reason` | Successful restart or replacement only. |
| `undo_used`, `board_refreshed` | Attempt fields | Successful undo or automatic board refresh. |
| `reward_offer_shown` | `placement` | Offer presented in a dialog or rendered section. No viewport measurement. |
| `ad_displayed`, `ad_paid_value` | `ad_format`, `placement`, `request_id` | SDK impression and paid callback. Paid values include currency, precision and value_micros. A banner may refresh under one request ID. |
| `reward_earned`, `reward_granted` | `request_id`, `placement` | SDK earned callback and successful local grant. |
| `rewarded_ad_error`, `rewarded_ad_closed` | `request_id`, `placement`, `reason`, optional `error_code` | SDK errors and dismissals. |
| `insufficient_cowries` | `balance`, `price`, `reason` | Spend rejected by economy service. |
| `logAppOpen()` | Firebase app-open event | Available but not currently called in startup. |
| `play_pressed` | `level_id` when known | Home Play button. |
| `next_game_pressed` | `level_id` | Result Next Game button. |
| `level_retried` | `level_id` | Result Retry button. |
| Screen view | `screenName`, `screenClass` | GoRouter navigator observer. |
| `level_started` | `level_id`, `difficulty` | `GameNotifier.startLevel`, skipped for developer tests. |
| `level_completed` | `level_id`, `difficulty`, `score`, `stars`, `seconds_elapsed` | Game notifier win transition. |
| `level_failed` | `level_id`, `difficulty`, `score`, `reason` | Tray full. Before schema 2 this represented board load failure. |
| `hint_used` | `level_id`, `difficulty` | Hint button, skipped for developer tests. |
| `shuffle_used` | `level_id`, `difficulty` | User shuffle, skipped for developer tests. |
| `pause_used` | `level_id`, `difficulty` | `GameNotifier.pauseGame`, skipped for developer tests. |
| `wallet_changed` | `reason`, `amount`, `balance` | Cowrie grants and spends through `EconomyService`. |
| `booster_changed` | `booster`, `reason`, `amount` | Booster grants and spends through `EconomyService`. |
| `daily_reward_claimed` | `day` | Successful daily reward claim. |
| `collection_unlocked` | `symbol_id` | New Adinkra Collection symbol unlocked from a level reward. |
| `achievement_unlocked` | `achievement_id` | Newly earned achievement reward. |
| `shop_viewed` | `section` | Shop screen section changes. |
| `product_viewed` | `product_id` | Product included in selected shop section. |
| `simulated_purchase_attempt` | `product_id` | Shop purchase button. |
| `simulated_purchase_success` | `product_id` | Successful sandbox purchase grant. |
| `simulated_purchase_failure` | `product_id`, `reason` | Cancelled, failed, offline, unavailable, or already-owned purchase result. |
| `restore_purchases` | `result`, `restored_count` | Restore Purchases flow. |
| `rewarded_ad_requested` | `placement` | Voluntary rewarded placement request. |
| `rewarded_ad_completed` | `placement` | Rewarded placement completion with reward grant. |
| `rewarded_ad_failed` | `placement`, `reason` | Rewarded placement failure, cancellation, offline, or duplicate callback. |
| `interstitial_shown` | `placement` | Controlled interstitial eligibility accepted. |
| `interstitial_skipped` | `placement`, `reason` | Interstitial suppressed by frequency, cooldown, tutorial, loss, or Remove Ads rules. |
| `remove_ads_entitlement` | `active`, `source` | Remove Ads entitlement activation or restore. |
| `settings_opened` | `source` | Home/settings entry and game settings sheet. |
| `tile_preview_opened` | none | Home Tile Preview button. |
| `onboarding_completed` | none | Onboarding finish/skip. |
| `tutorial_started` | `replay` | Tutorial entry. |
| `tutorial_step_completed` | `step`, `replay` | Once per completed lesson. |
| `tutorial_skipped` | `step`, `replay` | Tutorial skip. |
| `tutorial_completed` | `replay` | Tutorial completion. |
| `reset_progress` | none | Developer reset confirmation. |

## Crashlytics Coverage

`CrashReportingService.initialize()` stores `FirebaseCrashlytics.instance` after Firebase initializes.

Current non-fatal reports:

- SharedPreferences initialization failure.
- Storage level-result persistence failure.
- Progress reset persistence failure.
- Unexpected level startup exception.
- Board generation load failure.

`main.dart` also wires `FlutterError.onError` and `PlatformDispatcher.instance.onError` to Crashlytics after Firebase startup succeeds.

## Gaps

- `logAppOpen()` exists but is not called.
- Router screen names may depend on route settings provided by GoRouter; this should be verified after transition changes.
- Daily reward view, missed-day, and cycle-completion analytics are not separated yet; Phase 3 logs successful claims only.
- Purchases are simulations. No verified billing revenue is reported.

## Optional welcome survey

The opening animation finishes before the question appears. Skipping the animation or turning it off still leads to the question. The prompt closes before the tutorial or ad consent form. The local choice survives a progress reset. Closing the app before answering may result in a new impression next time.

| Event | When recorded |
| --- | --- |
| `demographic_prompt_shown` | The startup dialog opens |
| `demographic_age_selected` | An adult range is selected |
| `demographic_prompt_dismissed` | Close, Back or a tap outside the dialog |
| `demographic_declined` | Prefer not to say |
| `demographic_age_updated` | A Settings change, with no band on removal |

All five use `install_cohort` (new or existing) from local campaign markers before migration. This is an installation estimate. Reinstalls and restored data can change the classification. Only adult selections include `age_band` (age18to24, age25to34, age35to44, age45to54 or age55plus). No birth date, exact age, age user property or ad audience is created. Settings changes do not rewrite previous events.

An under-18 choice stays local and stops subsequent Firebase Analytics collection and ad requests. Removing or changing the choice keeps the local restriction. Startup events including the impression can precede the choice. Do not infer age, consent or abandonment from a missing outcome. The survey is separate from ad consent. Review analytics consent and update the public privacy and store disclosures before release.
