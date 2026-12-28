import 'package:flutter/material.dart';

import '../core/theme/game_skin.dart';
import '../core/theme/game_menu_theme.dart';
import 'cowrie_icon.dart';
import 'menu/menu_buttons.dart';
export 'menu/menu_artwork.dart';
export 'menu/menu_buttons.dart';
export 'menu/menu_motion.dart';
export 'menu/menu_shortcut.dart';
export 'menu/menu_panel.dart';

/// A safe, bounded, scrollable content area over a separately supplied scene.
/// Background artwork belongs outside the safe area; controls stay inside it.
class GameMenuLayout extends StatelessWidget {
  const GameMenuLayout({super.key, this.background, required this.child});

  final Widget? background;
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.skin.secondary.highlight,
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (background != null)
          ExcludeSemantics(child: IgnorePointer(child: background))
        else
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  context.skin.accent,
                  context.skin.secondary.highlight,
                  context.skin.tint,
                ],
              ),
            ),
          ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: GameMenuTheme.contentWidth,
                    minHeight: (constraints.maxHeight - 32).clamp(
                      0.0,
                      double.infinity,
                    ),
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class GameNavigationButton extends StatelessWidget {
  const GameNavigationButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => GamePrimaryButton(
    label: label,
    icon: icon,
    onPressed: onPressed,
    tone: GameTone.secondary,
    height: 56,
  );
}

/// Keeps navigation labels readable at large text sizes and narrow widths.
class GameNavigationGroup extends StatelessWidget {
  const GameNavigationGroup({super.key, required this.buttons});

  final List<GameNavigationButton> buttons;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      var widestLabel = 0.0;
      for (final button in buttons) {
        final painter = TextPainter(
          text: TextSpan(
            text: button.label,
            style: GameMenuTheme.button(context, 16),
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        if (painter.width > widestLabel) widestLabel = painter.width;
        painter.dispose();
      }
      // Reserve room for the icon and padding before deciding to stack.
      final requiredWidth =
          (widestLabel + 64) * buttons.length +
          GameMenuTheme.gap * (buttons.length - 1);
      final stacked =
          constraints.maxWidth < requiredWidth ||
          MediaQuery.textScalerOf(context).scale(14) > 20;
      final children = <Widget>[
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0)
            SizedBox(
              width: stacked ? 0 : GameMenuTheme.gap,
              height: stacked ? GameMenuTheme.gap : 0,
            ),
          if (stacked) buttons[i] else Expanded(child: buttons[i]),
        ],
      ];
      return stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            );
    },
  );
}

/// Presentation only: the caller supplies the real economy balance.
/// No plus/purchase action is implied by displaying a wallet.
class GameCurrencyDisplay extends StatelessWidget {
  const GameCurrencyDisplay({
    super.key,
    required this.amount,
    this.showLabel = true,
    this.showGoldRim = true,
  });

  final int amount;
  final bool showLabel;
  final bool showGoldRim;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$amount Cowries',
    child: ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          gradient: context.skin.surface,
          borderRadius: BorderRadius.circular(28),
          border: showGoldRim
              ? Border.all(color: GameMenuTheme.lightGold, width: 1.8)
              : null,
          boxShadow: [
            BoxShadow(color: context.skin.border, offset: const Offset(0, 2)),
            const BoxShadow(
              color: Color(0x50462e74),
              offset: Offset(0, 4),
              blurRadius: 4,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CowrieIcon(size: 22),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                showLabel ? '$amount Cowries' : '$amount',
                style: TextStyle(
                  color: GameMenuTheme.cream,
                  fontSize: 15,
                  height: 1.2,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w800,
                  shadows: [
                    Shadow(
                      color: context.skin.ink,
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Controlled toggle: persistence remains the responsibility of the caller.
class GameToggle extends StatelessWidget {
  const GameToggle({
    super.key,
    required this.label,
    this.description,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String? description;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label, style: context.skin.body),
    subtitle: description == null
        ? null
        : Text(description!, style: context.skin.caption),
    value: value,
    onChanged: onChanged,
    activeTrackColor: context.skin.accent,
    activeThumbColor: GameMenuTheme.cream,
    inactiveTrackColor: context.skin.mutedInk,
    inactiveThumbColor: GameMenuTheme.cream,
  );
}
