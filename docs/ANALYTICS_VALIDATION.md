# Analytics Validation

## Current Analytics Surface

`AnalyticsService` is a no-op when Firebase is unavailable. No event intentionally includes PII, receipt payloads, ad identifiers, or account data.

## Event Coverage

| Area | Events |
|---|---|
| Startup/navigation | `app_open`, `screen_view` |
| Home/progression | `play_pressed`, `next_game_pressed`, `level_retried` |
| Level lifecycle | `level_started`, `level_completed`, `level_failed` |
| Gameplay actions | `hint_used`, `shuffle_used`, `pause_used` |
| Tutorial/onboarding | `onboarding_completed`, `tutorial_started`, `tutorial_step_completed`, `tutorial_skipped`, `tutorial_completed` |
| Economy | `wallet_changed`, `booster_changed`, `daily_reward_claimed`, `collection_unlocked`, `achievement_unlocked` |
| Monetization | `shop_viewed`, `product_viewed`, `simulated_purchase_attempt`, `simulated_purchase_success`, `simulated_purchase_failure`, `restore_purchases`, `rewarded_ad_requested`, `rewarded_ad_completed`, `rewarded_ad_failed`, `interstitial_shown`, `interstitial_skipped`, `remove_ads_entitlement` |
| Settings | `settings_opened`, `tile_preview_opened`, `reset_progress` |

## Validation Status

- Static event inventory is documented in `docs/ANALYTICS_EVENT_MAP.md`.
- Automated tests protect important state transitions, but they do not verify Firebase dashboard delivery.
- Crashlytics non-fatal hooks exist for storage, board generation, startup, and audio failures.

## Required Manual Validation Before Release

1. Run a debug or internal-test build with Firebase configured.
2. Complete onboarding and tutorial; verify tutorial events.
3. Start, win, lose, retry, and complete a chapter; verify level events.
4. Claim daily reward and unlock collection symbols; verify economy events.
5. Open Shop, purchase sandbox products, cancel/fail a purchase, restore purchases; verify monetization events.
6. Trigger a non-fatal Crashlytics test path or controlled test exception in an internal build only.
7. Confirm no event parameters contain PII, receipts, or advertising identifiers.

## Known Gaps

- `logAppOpen()` exists but startup does not currently call it.
- Firebase delivery is not verified by automated tests.
- Ad callbacks require device validation. Store payments are simulated.

## Schema 2 rollout

Custom events include schema_version, build_type and traffic_type_app. Debug and profile traffic is internal. For release builds used by testers pass `--dart-define=INTERNAL_TEST=true`. Automatic Firebase events have their own fields. Do not mix schema 1 loss, tutorial, Play, shop or purchase counts with schema 2.

Gameplay fields include attempt_id, level_id, difficulty, game_mode, seconds_elapsed, score, moves, pairs_left, hints, shuffles, undos and refreshes. Moves reflect the game counter after undo. Undos assume the current one free undo per board. Attempt IDs persist in saved boards. A legacy save receives an ID on restoration with no historical start. Neither an interrupted game nor a missing outcome proves a loss.

1. In DebugView on both platforms, test a new launch, tutorial completion and skip, retry, loss, win, leaving home and resuming after process restart. Confirm one first_match and one terminal event per finished attempt. Test a developer board for no attempt events.
2. Verify that rewarded callbacks share a request_id, a cancelled video grants nothing and the earned event precedes the grant. Compare ad_paid_value against AdMob by currency. Never add it to automatic ad revenue. Simulated store grants can change balances with reason purchase.
3. In GA4 Admin under Custom definitions, prioritize event-scoped dimensions for traffic_type_app, entry_path, game_mode, difficulty, reason, placement and ad_format. Use numeric custom metrics for elapsed_ms, seconds_elapsed, moves, pairs_left, hints, shuffles and balance. Keep attempt_id and request_id out of dimensions. Use the raw export for level_id.
4. For reporting, confirm daily BigQuery export and the property timezone. For the free sandbox use the [monthly archive](../tool/analytics/README.md). Only with full history in [scorecard.sql](../tool/analytics/scorecard.sql), set first_day to the first full reporting month with production schema 2 data and cutoff to the latest complete day. Check query cost before execution. Inspect the five SELECT results separately. No query is scheduled by this repository.
5. Exclude incomplete months and quarters from period comparisons. Day 1 through 90 are exact gameplay return days among measured first opens with a production event in the same session. Compare first_open totals separately for early exits. Milestones are independent counts, not an ordered funnel. Missing export days invalidate affected retention windows. The level report follows starts across calendar boundaries for seven days. Revenue is estimated by currency and excludes purchases.
