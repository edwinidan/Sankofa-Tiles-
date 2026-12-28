# Adinkra Tiles analytics handoff

Last updated 27 December 2026 · Flutter repository **Sankofa Tiles** · Local version **1.0.7+12**

The owner wants monthly and quarterly reports to guide retention, level design and revenue planning. **Keep the free Spark plan and BigQuery sandbox.** The owner chose monthly aggregate archives over enabling billing. The next priority is to verify the new events on both platforms and confirm the first daily export before building a dashboard.

## What is already configured

| Area | State verified during setup |
|---|---|
| [Firebase project](https://console.firebase.google.com/project/adinkra-tiles/overview) | `adinkra-tiles`, project number `1015163967198`. Android and iOS share the same project. |
| Android | Existing package `com.sankofatiles.sankofa_tiles` uses `android/app/google-services.json`. |
| iOS | Registered **Adinkra Tiles iOS** with case-sensitive bundle ID `com.sankofatiles.sankofaTiles` and app ID `1:1015163967198:ios:e35bef0850a2490ec0d44f`. Added `ios/Runner/GoogleService-Info.plist` to Runner's Copy Bundle Resources in `ios/Runner.xcodeproj/project.pbxproj`. |
| [GA4 custom definitions](https://analytics.google.com/analytics/web/?authuser=0&hl=en-GB#/a395511753p540496007/admin/customdefinitions/hub) | Property `540496007`. All seven dimensions and seven metrics below were saved and verified in Admin. |
| [BigQuery integration](https://console.firebase.google.com/project/adinkra-tiles/settings/integrations/bigquery) | US sandbox, daily Analytics export for both apps. Streaming and advertising identifiers off. Expected dataset `adinkra-tiles.analytics_540496007`. Firebase still showed **Dataset not created** at the last check. |

These portal settings exist independently of Git. The app changes were in the working tree and had not been published. The plist, reporting scripts and some tests were untracked at handoff. Check `git status --short` before release or switching machines. If the plist is missing, retrieve the existing app's configuration and verify target membership. Avoid creating another Firebase app.

## Why the tracking changed

The local baseline in `Adinkra Tiles Statistics/Adinkra_Data.zip` ends on 23 December 2026. Across the last two 30-day windows, Play presses went from 23 to 22, level starts from 88 to 26 and wins from 76 to 9. Only 16 users were active in the latest window. These totals cannot identify the cause. Earlier builds omitted resume taps and used `level_failed` for board loading errors. Compare like versions and record the first production date of schema 2.

## Event contract

- [AnalyticsService](../lib/core/utils/analytics_service.dart) adds `schema_version=2`, `build_type` and `traffic_type_app` to custom events sent through its event helper. Debug and profile are internal. Use `--dart-define=INTERNAL_TEST=true` for internal release builds. Automatic GA4 events such as `first_open` do not inherit these fields.
- [GameNotifier](../lib/providers/game_provider.dart) and [GameScreen](../lib/screens/game/game_screen.dart) track board requests, readiness, first pair, pause, resume, undo, refreshes and outcomes. [Saved games](../lib/models/saved_game.dart) preserve the random `attempt_id` and first-match flag. A legacy resume may have no original start.
- A win emits `level_completed` at the game transition. A full tray emits `level_failed`. A load error emits `board_load_failed`. A restart or replacement can emit `level_abandoned`. A saved exit or background interruption is `level_suspended`. Keep missing outcomes unresolved.
- [EconomyService](../lib/core/economy/economy_service.dart) records signed wallet changes, balances, rejected spends and boosters. Avoid duplicate logging in the provider. Store events named `simulated_purchase_*` are simulations. Exclude them from real revenue.
- [AdMobService](../lib/core/ads/admob_service.dart) and the [monetization provider](../lib/providers/monetization_provider.dart) use `request_id` to match ad requests, impressions, earned rewards and grants. Paid values are estimates in millionths of the stated currency. Reconcile with AdMob and avoid counting automatic ad revenue twice.
- Keep attempt and request IDs in raw data only. Do not log receipts, contact information or advertising identifiers. See the [event map](ANALYTICS_EVENT_MAP.md) for individual events.

## Verified GA4 definitions

All definitions are event-scoped. The two columns are separate inventories.

| Dimension and parameter | Metric and parameter | Metric unit |
|---|---|---|
| App traffic type — `traffic_type_app` | Board elapsed time — `seconds_elapsed` | Seconds |
| Entry path — `entry_path` | Ready time — `elapsed_ms` | Milliseconds |
| Game mode — `game_mode` | Moves per board — `moves` | Standard |
| Level difficulty — `difficulty` | Pairs remaining — `pairs_left` | Standard |
| Event reason — `reason` | Hints used — `hints` | Standard |
| Ad placement — `placement` | Shuffles used — `shuffles` | Standard |
| Ad format — `ad_format` | Cowrie balance — `balance` | Standard |

Filter cumulative metrics to one event per attempt before comparing boards. For example, use `level_completed` for winning move counts. Separate `home_ready` and `board_ready` when measuring load time. Use BigQuery for numeric `level_id` breakdowns.

## Monthly archive and quarterly reporting

The automation **Archive Adinkra Tiles statistics** was verified active for the 12th of each month around 09:00 Africa/Accra, starting 12 January 2027. It is separate from Firebase's daily export. Check its latest run before creating another schedule. No successful archive was verified at handoff.

1. Follow the [archive instructions](../tool/analytics/README.md) and run [sandbox_month.sql](../tool/analytics/sandbox_month.sql) for the previous calendar month. Save only aggregates and coverage notes under `artifacts/analytics/YYYY-MM.csv` and an adjacent notes file. This directory is Git-ignored and local. December 2026 is partial.
2. Confirm the date range, days covered and `ALL` row. Zero production events means the schema 2 measures may be unavailable. Do not interpret that as zero gameplay. If a run fails, recover the month before the sandbox's 60-day expiry.
3. Sum additive counts and same-currency amounts across complete months. Never add platform rows to `ALL` or sum monthly unique users. Use GA4 for full-quarter unique counts. Monthly aggregates cannot reconstruct exact day 60 or 90 retention.
4. [scorecard.sql](../tool/analytics/scorecard.sql) assumes complete source history. It has not been validated against live exports. Use the [reporting plan](product/MONTHLY_AND_QUARTERLY_ANALYTICS.md) for cohort definitions, forecast assumptions and the dashboard backlog.

## Verification and next work

At handoff, 145 targeted tests passed, static analysis was clean for the checked files, and Android debug and iOS simulator builds succeeded. The iOS setup test saw HTTP 204 from Analytics and a Crashlytics settings connection. This preceded the schema 2 changes. It did not validate the new event payloads or a crash report.

- [ ] Follow the [device validation checklist](ANALYTICS_VALIDATION.md) in DebugView on Android and iOS. Verify one first match across undo and resume, one terminal outcome, no developer board events and one grant per earned reward.
- [ ] Confirm the first daily `events_YYYYMMDD` table and inspect platform coverage. Check the production traffic filter after release and record the release date and build.
- [ ] Verify the first monthly archive and its coverage note. Build the visual dashboard once data is available. Keep projections provisional until there are comparable complete months.
