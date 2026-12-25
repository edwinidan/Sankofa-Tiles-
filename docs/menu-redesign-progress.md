# Adinkra Tiles UI redesign tracker

**Last updated 25 December 2026** · [Design guide](menu-design-system.md) · [Home preview](../output/phase-1/iphone17.png) · [Gameplay](../output/phase-5/game.png) · [Pause](../output/phase-5/paused.png)

**Current status** — The opening, Home and phases 1–5 are implemented. Phases 2–5 await visual approval. **Phase 6 — Results, chapters and learning** is next.

This tracker covers the pastel Home redesign and the screens that players reach from it. Phase numbers here apply only to this redesign. A checked box means the work is implemented or the stated check passed. Visual approval and device checks have separate boxes. Phases 6–7 are proposed.

## Where to see the changes

| Open from Home | What to look for | Status |
| --- | --- | --- |
| Launch with Animated Opening enabled | Gold frame expands into the Independence Arch scene | [Implemented](../output/arch-opening/preview.mp4) |
| Home | Pastel scene, raised controls and green Level button | [Implemented](../output/phase-1/iphone17.png) |
| Bar chart at the top | Journey Progress popup | [Implemented](../output/phase-1/journey-progress.png) |
| Gear at the top right | Settings and Game preferences | [Implemented](../output/phase-2/settings.png) |
| Daily chest on the left | Seven-day calendar and bonus chest | [Implemented](../output/phase-2/daily.png) |
| Storefront at the top | Shop, wallet and offers | [Implemented](../output/phase-3/shop.png) |
| Journey map on the right | Chapters and individual levels | [Implemented](../output/phase-4/journey.png) |
| Collection tiles on the right | Full Adinkra and Ghana Heritage collection | [Implemented](../output/phase-4/collection.png) |
| Level button | Game controls, pause and in-game settings | [Implemented](../output/phase-5/game.png) |
| Finish a level | Results, rewards and next-level actions | Redesign pending |

## Opening and Home

- [x] Replace the castle concept with Ghana’s Independence Arch. Pull the building back to show more sky, gardens and foreground.
- [x] Use a dimensional gold frame for the opening. Support tap to skip, reduced motion and the Animated Opening preference.
- [x] Apply the softer blue palette to Home, the cowrie balance and the top controls.
- [x] Raise Daily, Journey and Collection. Use the game's wooden tiles for Collection.
- [x] Restyle the Level button in green with a gold rim. Keep direct play and saved-game resume working.

[Opening code](../lib/features/entry_flow/entry_flow_director.dart) · [Home code](../lib/screens/home/home_screen.dart) · [Saved game preview](../output/gold-button/resume.png)

## Phase 1 — Shared controls and Journey Progress

- [x] Create shared colors, type styles, raised buttons, switches, progress bars and press animations.
- [x] Build the reusable blue popup frame with a raised title, gold-rimmed red close button, cream inset and dimmed background.
- [x] Keep the title and close button reachable while longer content scrolls.
- [x] Show chapter progress, levels, stars, boosters and the next collection unlock in Journey Progress.

[Control samples](../output/phase-1/controls.png) · [Shared controls](../lib/widgets/game_menu_components.dart) · [Popup frame](../lib/widgets/menu/menu_panel.dart)

## Phase 2 — Settings and Daily Rewards

### Settings

- [x] Open over Home. Show an avatar and an editable player name saved on the device.
- [x] Add music, sound and vibration buttons with red slashes when off. Restore the previous vibration strength when re-enabled.
- [x] Put music volume, haptic strength, Animated Opening and Show Tile Names under Game preferences.
- [x] Keep reminders, tutorial replay, Collection, privacy options and the existing banner placement. Prevent repeated banner requests after a failed load.

[Settings code](../lib/screens/settings/settings_screen.dart) · [Muted controls](../output/phase-2/settings-muted.png) · [Preferences](../output/phase-2/preferences.png)

### Daily Rewards

- [x] Use the existing seven-day reward schedule, cowrie balance and illustrated boosters. Show the Day 6 Booster Chest and Day 7 Archive Chest contents.
- [x] Highlight today, mark collected days and keep the claimed day selected through the end of the cycle.
- [x] Add a green Claim button, duplicate-tap protection and a chest celebration that respects reduced motion.
- [x] Keep the optional rewarded-ad bonus separate from the free daily claim.

[Daily Rewards code](../lib/screens/daily/daily_reward_screen.dart) · [Reward schedule](../lib/core/economy/economy_config.dart) · [Claimed state](../output/phase-2/claimed.png)

### Verification and review

- [x] 25 December 2026 — 158 focused Flutter tests passed. Flutter analysis reported no issues.
- [x] Widget tests covered name and preference persistence, duplicate taps, Day 7 rollover and compact layouts with larger text.
- [x] Built and launched on the iPhone 17 simulator. Home showed Level 15 and 1,361 cowries. Reward claims were tested with test data.
- [ ] Review Settings and Daily Rewards on the simulator against the reference. Check button depth, text size, spacing and the dimmed Home background.
- [ ] Check the name editor with the keyboard open, audio and vibration on physical devices, and notification permission granted and denied.
- [ ] Verify the calendar refresh across local midnight and after reopening the app. Check ad success, cancellation and unavailable states with test ads.

## Phase 3 — Shop

- [x] Open Shop over Home with a live wallet, four category tabs, illustrated offers and a fixed close button. Share booster artwork with Daily Rewards.
- [x] Show quantities beside the artwork and the existing price label on each purchase button. Separate the optional 25-cowrie gift from purchases and show the remaining daily claims.
- [x] Prevent overlapping requests, allow retries after an unfinished ad and show owned cosmetics after a Starter Pack purchase.
- [x] Make Restore Purchases available for permanent unlocks saved on this device. Exclude cowries and boosters.
- [x] 25 December 2026 — 78 focused Flutter tests passed and analysis found no issues. Checks covered loading, cancellation, retries, reward limits, offline and unavailable offers, duplicate taps, local restores and compact layouts with larger text.
- [ ] Complete the full suite in Phase 7. The Phase 3 run was stopped after 1,911 passes. Flutter marked the interrupted Level 355 check incomplete.
- [ ] Review the popup on iOS and Android with test ads. Check large balances, scrolling and screen-reader labels.
- [ ] Verify live prices, purchase cancellation and account restores when store billing is connected. The current purchase service simulates transactions. Standalone Remove Ads remains hidden.

[Shop code](../lib/screens/shop/shop_screen.dart) · [Featured](../output/phase-3/shop.png) · [Boosters](../output/phase-3/boosters.png) · [Cowries](../output/phase-3/cowries.png) · [Product and reward configuration](../lib/core/monetization/monetization_config.dart)

## Phase 4 — Journey and Collection

- [x] Open [Journey](../lib/screens/journey/journey_screen.dart) on the current chapter. Tap its title to pick any of the 19 chapters or use the arrows to browse. Show chapter progress, earned stars, the current level and locks.
- [x] Browse [Collection](../lib/screens/preview/tile_preview_screen.dart) by swiping, tapping thumbnails or switching between Adinkra and Heritage. Show real tile faces, locked tile backs and unlock requirements. Keep stories and meanings hidden until earned.
- [x] Verify level selection, replay, locked levels, back navigation and Collection entry from Home, Settings and Journey Progress.
- [x] 25 December 2026 — 91 focused Flutter tests passed. Analysis found no issues. Reviewed widget previews with test data, including a 320 × 568 screen at 140% text size with reduced motion.
- [ ] Review on iOS and Android. Check chapter selection, three-digit level numbers, portrait readability and screen-reader navigation.

[Journey](../output/phase-4/journey.png) · [Adinkra](../output/phase-4/collection.png) · [Locked portrait](../output/phase-4/locked.png) · [Compact Heritage view](../output/phase-4/heritage.png) · [Shared screen](../lib/widgets/menu/menu_screen.dart)

## Phase 5 — Gameplay and in-game popups

- [x] Keep the original dark green [header](../lib/screens/game/widgets/game_header.dart), gold progress bar, back arrow, textured board and wooden tiles. Use [raised green buttons](../lib/screens/game/widgets/gameplay_button.dart) with gold rims for Settings and the four [dock controls](../lib/screens/game/widgets/game_control_dock.dart) — Undo, Hint, Shuffle and Pause.
- [x] Use the shared popup frame for [pause, settings, quit, restart, recovery and load errors](../lib/screens/game/game_screen.dart) and optional booster offers. Explain saved progress when leaving a normal game.
- [x] Verify that pause stops the timer and resume preserves the tiles and board bounds. Check saved exit, restart, undo, hints, Shuffle and Open Path. The scoring and matching code is unchanged.
- [x] 25 December 2026 — 128 focused Flutter tests passed and analysis found no issues. [Widget previews](../test/home_redesign_test.dart) use Level 9, silent test audio and simulated recovery and load-error states. Compact previews use 320 × 568 with 140% text and reduced motion.
- [ ] Review device layouts and system back navigation on iOS and Android. Check sound, haptics and returning from a rewarded ad during recovery.

[Gameplay](../output/phase-5/game.png) · [Compact layout](../output/phase-5/compact.png) · [Pause](../output/phase-5/paused.png) · [Settings](../output/phase-5/settings.png) · [Leave](../output/phase-5/quit.png) · [Restart](../output/phase-5/restart.png) · [Recovery](../output/phase-5/recovery.png) · [Load error](../output/phase-5/unavailable.png)

## Proposed remaining work

### Phase 6 — Results, chapters and learning

- [ ] Restyle [win and loss screens](../lib/screens/result/result_screen.dart), star rewards, tile reveals, retry and next-level actions.
- [ ] Align [chapter completion](../lib/screens/chapter/chapter_complete_screen.dart) and check the transition into the next chapter.
- [ ] Review [onboarding](../lib/screens/onboarding/) and [tutorial replay](../lib/screens/tutorial/) for consistent controls and readable instructions.

### Phase 7 — Whole-game review

- [ ] Walk through opening → Home → play → results → next level → Home. Check all Home shortcuts and back navigation.
- [ ] Check compact and tall phones, safe areas, large text, reduced motion, screen-reader labels and touch targets on iOS and Android.
- [ ] Recheck saved games, progress, purchases, rewards and reminders after an upgrade. Run the [physical device checklist](../PHYSICAL_DEVICE_TEST_CHECKLIST.md).
- [ ] Run the full Flutter test suite and analysis. Record remaining issues, final screenshots and review outcomes here.

## Keeping this tracker current

After each change, tick the completed items, update the date and status at the top, and link a preview or test result. Keep unresolved issues under the relevant phase. Use the [design guide](menu-design-system.md) for visual decisions and the [release checklist](RELEASE_CHECKLIST.md) for shipping checks.
