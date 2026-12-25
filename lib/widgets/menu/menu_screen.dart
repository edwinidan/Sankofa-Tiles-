import 'package:flutter/material.dart';

import '../../core/router/navigation_helpers.dart';
import '../../core/theme/game_skin.dart';
import '../../core/theme/game_menu_theme.dart';
import '../../features/entry_flow/arch_scene.dart';
import 'menu_buttons.dart';

/// Full-screen browsing with back navigation outside the scrolling content.
class GameMenuScreen extends StatelessWidget {
  const GameMenuScreen({
    super.key,
    required this.title,
    required this.artwork,
    required this.child,
  });
  final String title;
  final Widget artwork, child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.skin.secondary.highlight,
    body: Stack(
      fit: StackFit.expand,
      children: [
        const ArchScene(),
        ColoredBox(color: context.skin.accent.withValues(alpha:.2)),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: GameMenuTheme.contentWidth,
              ),
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      gradient: context.skin.surface,
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(color: context.skin.ink, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: context.skin.ink,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        GameIconButton(
                          label: 'Back from $title',
                          icon: Icons.arrow_back_rounded,
                          onPressed: () => safeBack(context),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                title,
                                style: GameMenuTheme.panelTitle,
                              ),
                            ),
                          ),
                        ),
                        SizedBox.square(
                          dimension: 48,
                          child: ExcludeSemantics(child: artwork),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
