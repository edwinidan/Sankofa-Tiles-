# Adinkra Tiles monthly and quarterly scorecard

Based on the local Adinkra_Data.zip export and working tree reviewed December 27, 2026. This is the reporting specification. The schema 2 implementation covers core gameplay, the economy and advertising. Live event delivery, reporting configuration and store billing remain separate checks.

## Baseline

| Measure | Oct 25 – Nov 23 | Nov 24 – Dec 23 |
|---|---:|---:|
| Active users | 20 | 16 |
| New users | 8 | 6 |
| Engaged sessions | 38 | 36 |
| Engagement per active user | 19m 15s | 5m 33s |
| Play presses | 23 | 22 |
| Distinct level starters | 14 | 9 |
| Starts | 88 | 26 |
| Distinct winners | 12 | 3 |
| Wins | 76 | 9 |
| Next game presses | 61 | 4 |

Source tables are Dashboard, Progression and Events. These are rolling windows. A player can start before a window and win inside it. Next game and retry also lead to starts. These totals cannot establish ordered conversion or identify why play fell. The earlier window includes 1,607 app_exception events from two users, so avoid using total events as a popularity measure.

## First release priorities

1. **Follow the first session.** Record first playable home, play request, board ready, first successful pair, first win and next board ready in order. Use existing events where equivalent. Include entry path, game mode, level, build and first run versus replay. Count the first pair once per attempt and exclude tutorial pairs. Measure time to board and time to pair separately. Track tutorial skip step and path to play. A skipped tutorial can still lead to a win.
2. **Explain each attempt.** Assign a random attempt ID on launch, persist it with saved progress, reuse on resume and create a fresh one on retry. Separate load errors from playable starts. Record win, tray full, restart or discarded game once, alongside active seconds, moves, pairs left, hints, shuffles, undos and auto-refresh count. Record save and resume separately. Report attempts with no outcome after seven days as unresolved and revise if resumed. Never assume backgrounding means quitting.
3. **Protect data quality.** Separate internal, sandbox and production activity. Keep unique IDs in raw data for joining, out of dashboard breakdowns. Avoid personal details and receipt payloads. Validate first run, skip, replay, loss, retry, close and restore on both platforms. Verify event order and parameters in received data, including duplicate callbacks. Compare completed attempts with distinct terminal IDs. Flag missing builds and sudden zeros.
4. **Reconcile revenue.** Track offer shown, accepted, ad displayed, earned reward and successful grant by placement and request ID. Include failures and error codes. Compare impressions and estimated earnings with AdMob by date, platform and format. Separate product exposure from buy taps. Count only verified production transactions once, reconcile refunds and normalize currency. Keep simulated successes separate. Reconcile opening Cowries plus credits minus debits to closing balance, including rewards granted outside wallet buttons.

## Repeatable report

Use full calendar periods in one documented timezone, for example Africa/Accra. Save daily data and a dated report snapshot. Show current, prior, absolute change, numerator, denominator and observation window. Recompute distinct players over the quarter. Do not sum monthly unique counts or average monthly percentages. Use consistent anonymous app-instance counts and label reinstall limitations.

| Question | Monthly calculation | Quarterly decision |
|---|---|---|
| Are we attracting players who stay? | First opens by source, first-session winners and day-7 returning players per source | Allocate promotion by retained players per amount spent where costs are known |
| Where do beginners stop? | Distinct first opens reaching each ordered first-session milestone divided by eligible first opens, plus conversion from the prior step | Choose between startup, teaching and early board changes |
| Who comes back? | Group by first-open week. For days 1, 7 and 30 count players with gameplay on that exact calendar day divided by players old enough to observe it | Compare equally mature cohorts by release and source |
| Is the game sustaining play? | Unique players who play on at least two distinct days in a week, median active days and share of starts from the top player | Distinguish broad repeat play from dependence on a few players |
| Where does progression stall? | Per level and mode, show distinct first attempts, wins within seven days, tray losses, unresolved attempts, retries and median time to win | Prioritize levels with many affected players and persistent drop-off |
| Is performance interfering? | Board load failures per request, median and 95th percentile ready time, crash-free users by build | Check release regressions against comparable traffic |
| Is the economy working? | Cowries earned and spent by reason, ending balances, insufficient funds and booster usage | Adjust rewards and prices where repeated shortages coincide with exits |
| What earns money? | Ad impressions per gameplay user, earnings per thousand impressions, grants per earned reward, verified net purchase revenue and paying users | Compare revenue per acquired player over the first 30 days alongside retention |

## Forecasting worksheet

Start with next month's unique gameplay users. For each of low, base and high scenarios estimate three disjoint groups.

- New players = expected first opens × share starting gameplay in the same month.
- Continuing players = this month's gameplay users × share playing again next month.
- Reactivated players = prior installs inactive in gameplay this month who play next month. Estimate from historical monthly counts.

Sum the groups. Estimate ad earnings by format as projected gameplay users × impressions per gameplay user × realized eCPM / 1,000 for gameplay-linked inventory. Model other inventory separately. Add purchases only once verified. For quarterly revenue sum the monthly amounts.

Use multiple complete months of comparable production data to set ranges. Compare each forecast with the actual result and a simple prior-month baseline. Record errors and release or campaign dates. With very small groups, report counts, combine adjacent weeks and label scenarios as planning assumptions. The current export lacks the player overlap needed for a reliable point forecast.
