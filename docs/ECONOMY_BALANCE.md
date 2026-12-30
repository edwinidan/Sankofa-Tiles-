# Cowries and boosters

New installs receive 200 Cowries, five Hints, three extra Undos, three Shuffles and one Open Path. Existing players keep their wallet and inventory. Each board also gives one free Undo. Restarting is free.

## Spending

In Shop → Power-Ups, players can spend Cowries to add one Hint, Undo, Shuffle or Open Path to their inventory. Each purchase adds to existing stock without activating it. Cowrie purchases work offline. Continue is only available after a full tray loss.

Gameplay keeps the three controls and hides the wallet balance. A plus sign marks an empty booster. Players use inventory first. The offer panel shows the price for one immediate use and disables the purchase if funds are insufficient. An unsuccessful action refunds its original payment.

| Action | Cowries | Effect | Optional ad |
|---|---:|---|---|
| Hint | 60 | Highlight a playable pair or a tile matching the tray | Yes |
| Extra Undo | 80 | Restore the previous move after using the board's free Undo | No |
| Shuffle | 150 | Return held tiles to the board and find a solvable deal | Yes |
| Open Path | 250 | Shuffle and remove one pair automatically | No |
| Continue | 300 | Resume a full tray loss with the score intact and tray cleared | Yes |

If the tray has no safe move, Hint opens an Open Path offer before using anything. When a tray fills, Continue is a separate rescue offer. A completed rescue ad grants a Shuffle and applies it immediately. Stored Shuffles remain available for proactive use.

## Earnings

| Source | Cowries | Limit |
|---|---:|---|
| Normal, Hard, Super Hard | 20, 40, 60 | First clear only |
| Three stars | 10 | First time reaching three stars on each level |
| Five consecutive first clears | 75 | Replays do not advance the count. A full tray loss resets it even when continuing. |
| Chapter completion | 150 | Once per chapter |
| Daily rewards | 40, 55, 75, 120 | Days 1, 3, 5 and 7. Other days award boosters. |
| Achievements | 50–300 or boosters | Once per milestone |
| Optional completion video | Equal to earned level Cowries | Once per eligible result |
| Shop gift | 40 | Up to three completed videos per day |
| Bonus daily chest | 30 plus one Hint | Subject to the daily limit |

In every 20 levels, positions 10 and 15 are Hard and position 20 is Super Hard. The first 20 levels retain their visible opening layouts. Later challenges add up to one or two face-down tiles within each campaign band's cap. Idle hints appear after 15 seconds in levels 1–3, 30 seconds in levels 4–10 and 60 seconds thereafter.

## Tuning and verification

Prices and starting supplies live in `EconomyConfig`. Challenge tiers live in `LevelChallenge`. Check first-clear rates, unused inventory, rejected spends, refunds, ad completions and restarts by level before tuning prices. The published values are starting points for playtesting.

Wallet data and daily limits use local storage. The sandbox store uses placeholder prices. Verify live billing, consent, purchase validation and localized store prices before release.
