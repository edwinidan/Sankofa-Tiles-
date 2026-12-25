# Adinkra Tiles menu design system

[Track completed screens, review items and upcoming phases](menu-redesign-progress.md)

Home, Journey Progress, Settings, Daily Rewards, [Shop](../output/phase-3/shop.png), [Journey](../output/phase-4/journey.png), [Collection](../output/phase-4/collection.png) and in-game popups use the shared menu components.

[Gameplay](../output/phase-5/game.png) keeps its original dark green header, gold accents, textured surface and wooden tiles. Use the gold-rimmed green [GameplayButton](../lib/screens/game/widgets/gameplay_button.dart) for Settings, Undo, Hint, Shuffle and Pause. Keep the back arrow plain and the green texture visible behind the dock.

[Control samples](../output/phase-1/controls.png) · [Journey Progress example](../output/phase-1/journey-progress.png)

[Settings and Daily Rewards](../output/phase-2/popups.png) · [Preferences](../output/phase-2/preferences.png) · [Claimed reward](../output/phase-2/claimed.png)

Import `lib/widgets/game_menu_components.dart` for widgets and `lib/core/theme/game_menu_theme.dart` for colors, typography, motion and action tones.

## Actions

Use `GamePrimaryButton` with a short, sentence-case label and one of these tones. The button expands to its parent's width by default. Inside a row, give it a width or use Expanded. A null callback disables the control.

| GameTone | Color | Use |
| --- | --- | --- |
| primary | Lime | Play, resume, continue or claim the free daily reward |
| secondary | Blue | Navigate or go back |
| collection | Lavender | View a symbol or open Collection |
| reward | Orange | Optional bonus rewards |
| danger | Coral | Close a panel or confirm a destructive action |
| disabled | Slate | Unavailable action |

Keep a single prominent action per panel. Use `GameIconButton` for a named command with either a round artwork asset or a Material icon. Use `GameShortcut` for an illustrated, labeled home action. `GameArtwork` holds shared asset paths. `GameCollectionTiles` reads the real board artwork.

## Panels and layout

In gameplay, layer `GameDialogFrame` and a modal barrier above the play area for state-driven panels such as [Pause](../output/phase-5/paused.png). This keeps the board dimensions stable. Use `showGamePanel` for confirmations and [shared preferences](../lib/screens/settings/widgets/settings_controls.dart) for music, sound, haptics and tile names.

For full-screen browsing, import [GameMenuScreen](../lib/widgets/menu/menu_screen.dart). Journey and Collection use its fixed back button and title above a scrollable body over the pastel Arch scene. Give progress bars the full available width so the unfilled track stays visible.

Settings, Daily Rewards and Shop use `GamePopupPage` with a transparent route. Push the route from Home to keep the scene visible under the dimming layer. These pages share `GameDialogFrame` with the smaller dialogs that open inside Settings.

Use `GameMenuLayout` for bounded scrolling menus and `GamePanel` for cream inset content. `showGamePanel<T>` provides a dimmed backdrop, blue frame, raised title plate, red close button and optional typed result. Supply a short chapter or player overview in `summary` to display it directly on the blue frame above the cream inset. The summary and content scroll together while the title and close button stay fixed. Keep navigation and persistence in the caller.

```dart
final accepted = await showGamePanel<bool>(
  context: context,
  title: 'Resume game?',
  closeLabel: 'Close resume prompt',
  builder: (dialog) => GamePrimaryButton(
    label: 'Resume',
    onPressed: () => Navigator.of(dialog).pop(true),
  ),
);
```

Use `GameMenuTheme.heading`, `body` and `caption` for content. Button and banner styles are applied by the widgets. Use `GameToggle` with provider-backed values, `GameProgressBar` with a fraction from 0 to 1, and `GameCurrencyDisplay` with the current cowrie balance.

## Interaction and review

Keep touch targets at least 48 logical pixels. Use `GamePressable` for custom controls. Buttons already include it. `GameMenuEntrance` waits for the opening overlay to finish. Respect reduced motion through `GameMotion.duration` and pause idle animation when the route is covered.

Run the menu and home tests with `flutter test test/game_menu_components_test.dart test/home_redesign_test.dart`. To render the samples, pass `MENU_PREVIEW_DIR`, `HOME_PREVIEW_DIR`, `MENU_PREVIEW_FONT` and `HOME_PREVIEW_FONT` using Flutter's `--dart-define` flags. Both font values should point to a local TTF file. The screenshots use test data. The symbol reveal test action appears only with developer tools enabled.
