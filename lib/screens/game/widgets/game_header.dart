import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/level_data.dart';
import '../../../core/scoring/level_scoring.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/game_skin.dart';
import '../../../core/theme/sankofa_game_theme.dart';
import '../../../providers/game_provider.dart';

const double kCompactGameplayHeaderHeight = 72;

class GameHeader extends ConsumerWidget {
  final int levelId;
  final Widget? tray;
  final bool isDeveloperTest;
  final VoidCallback onBack;
  final VoidCallback onSettings;

  const GameHeader({
    super.key,
    required this.levelId,
    this.tray,
    required this.isDeveloperTest,
    required this.onBack,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gameState = ref.watch(gameProvider);
    if (tray != null) {
      return SizedBox(
        key: const Key('compact-gameplay-header'),
        width: double.infinity,
        height: 115,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              top: 12,
              left: 8,
              child: _TrayButton('Back', Icons.chevron_left_rounded, onBack),
            ),
            Positioned(
              top: 12,
              right: 8,
              child: _TrayButton(
                'Settings',
                Icons.settings_rounded,
                onSettings,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 58),
              child: SizedBox(
                height: 42,
                child: _AnimatedScore(score: gameState.score, prominent: true),
              ),
            ),
            Positioned(
              top: 39,
              left: 0,
              right: 0,
              height: 72,
              child: FittedBox(fit: BoxFit.scaleDown, child: tray),
            ),
          ],
        ),
      );
    }

    final levelPairs = getLevelById(levelId)?.pairCount ?? 0;
    final hasCurrentBoard =
        gameState.levelId == levelId && gameState.tiles.isNotEmpty;
    final totalPairs = hasCurrentBoard
        ? gameState.tiles.length ~/ 2
        : levelPairs;
    final completedMatches = hasCurrentBoard
        ? (totalPairs - gameState.remainingPairs).clamp(0, totalPairs)
        : 0;
    final progress = totalPairs == 0 ? 0.0 : completedMatches / totalPairs;

    return SizedBox(
      key: const Key('compact-gameplay-header'),
      height: kCompactGameplayHeaderHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              context.skin.dark.withValues(alpha: 0.96),
              context.skin.middle.withValues(alpha: 0.88),
            ],
          ),
          border: Border(
            bottom: BorderSide(
              color: SankofaGameTheme.antiqueGold.withValues(alpha: 0.42),
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 1, 6, 3),
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    _HeaderIconButton(
                      tooltip: 'Back',
                      icon: Icons.arrow_back_ios_new_rounded,
                      onPressed: onBack,
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: _HeaderStat(
                              label: 'Level',
                              value: levelId.toString(),
                              badge: isDeveloperTest ? 'TEST' : null,
                            ),
                          ),
                          const _StatDivider(),
                          Expanded(
                            flex: 3,
                            child: _AnimatedScore(score: gameState.score),
                          ),
                          const _StatDivider(),
                          Expanded(
                            flex: 2,
                            child: _HeaderStat(
                              label: 'Time',
                              value: formatClock(gameState.secondsElapsed),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _GlassSettingsButton(onPressed: onSettings),
                  ],
                ),
              ),
              _MultiplierMeter(
                streak: hasCurrentBoard ? gameState.currentStreak : 0,
              ),
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 42),
                child: _MatchProgressBar(value: progress),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrayButton extends StatelessWidget {
  const _TrayButton(this.label, this.icon, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onTap,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 48, height: 48),
    icon: Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-.2, -.75),
          radius: .95,
          colors: [
            context.skin.disc[0],
            context.skin.disc[1],
            context.skin.disc[2],
          ],
        ),
        boxShadow: [
          BoxShadow(color: context.skin.disc[3], offset: const Offset(0, 3)),
          const BoxShadow(
            color: Colors.black38,
            blurRadius: 5,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Icon(
        icon,
        size: icon == Icons.chevron_left_rounded ? 34 : 24,
        color: const Color(0xfffff4be),
        shadows: [
          Shadow(
            color: context.skin.ink,
            blurRadius: 3,
            offset: const Offset(0, 2),
          ),
        ],
      ),
    ),
  );
}

class _GlassSettingsButton extends StatelessWidget {
  const _GlassSettingsButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 48,
    child: IconButton(
      tooltip: 'Settings',
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      icon: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white38),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0x52ffffff),
                  Color(0x14ffffff),
                  Color(0x26ffffff),
                ],
                stops: [0, .58, 1],
              ),
            ),
            child: const Icon(
              Icons.settings_rounded,
              size: 24,
              color: Colors.white,
            ),
          ),
        ),
      ),
    ),
  );
}

class _HeaderStat extends StatelessWidget {
  final String label;
  final String value;
  final String? badge;

  const _HeaderStat({required this.label, required this.value, this.badge});

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    return Semantics(
      label: '$label $value${badge == null ? '' : ', test mode'}',
      child: ExcludeSemantics(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: TextStyle(
                      fontFamily: type.labelSmall?.fontFamily,
                      color: SankofaGameTheme.mutedLightText,
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 3),
                  Container(
                    key: const Key('developer-test-mode-label'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.errorRed.withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: SankofaGameTheme.parchment.withValues(
                          alpha: 0.32,
                        ),
                        width: 0.5,
                      ),
                    ),
                    child: Text(
                      badge!,
                      style: TextStyle(
                        fontFamily: type.labelSmall?.fontFamily,
                        color: Colors.white,
                        fontSize: 6,
                        fontWeight: FontWeight.w800,
                        height: 1,
                        letterSpacing: 0.45,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 1),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: type.titleMedium?.fontFamily,
                  color: SankofaGameTheme.parchment,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      color: SankofaGameTheme.antiqueGold.withValues(alpha: 0.25),
    );
  }
}

class _MatchProgressBar extends StatelessWidget {
  final double value;

  const _MatchProgressBar({required this.value});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Level progress',
      value: '${(value * 100).round()} percent',
      child: SizedBox(
        key: const Key('gameplay-progress-bar'),
        height: 3,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: value,
            backgroundColor: context.skin.middle.withValues(alpha: 0.92),
            valueColor: const AlwaysStoppedAnimation<Color>(
              SankofaGameTheme.antiqueGold,
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  const _HeaderIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 48,
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon, color: SankofaGameTheme.antiqueGold, size: 22),
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        splashRadius: 21,
      ),
    );
  }
}

class _AnimatedScore extends StatelessWidget {
  const _AnimatedScore({required this.score, this.prominent = false});
  final bool prominent;
  final int score;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'Score $score',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!prominent)
              const Text(
                'SCORE',
                style: TextStyle(
                  fontSize: 9,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w800,
                  color: Color(0xffffefb2),
                ),
              ),
            TweenAnimationBuilder<double>(
              duration: reduced
                  ? Duration.zero
                  : const Duration(milliseconds: 430),
              tween: Tween(end: score.toDouble()),
              builder: (context, value, child) {
                final active = value < score && !reduced;
                return Transform.scale(
                  scale: active ? 1.09 : 1,
                  child: Text(
                    '${value.round()}',
                    style: TextStyle(
                      height: 1.08,
                      fontSize: prominent ? 34 : 26,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: active ? Colors.white : const Color(0xffffdf59),
                      shadows: [
                        if (prominent) ...const [
                          Shadow(
                            color: Color(0xff743100),
                            offset: Offset(0, 2),
                          ),
                          Shadow(color: Color(0xaaffb400), blurRadius: 16),
                        ],
                        const Shadow(
                          color: Colors.black87,
                          offset: Offset(0, 2),
                          blurRadius: 2,
                        ),
                        Shadow(
                          color: active
                              ? const Color(0xffffb000)
                              : const Color(0x70ff9a00),
                          blurRadius: active ? 12 : 6,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

String _multiplierText(double rate) =>
    '${rate.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '')}×';

class _MultiplierMeter extends StatelessWidget {
  const _MultiplierMeter({required this.streak});
  final int streak;

  @override
  Widget build(BuildContext context) {
    final rate = (pairScore + comboBonusForStreak(streak)) / pairScore;
    final label = _multiplierText(rate);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: 15,
      child: Semantics(
        label: 'Match multiplier $label, $streak consecutive pairs',
        excludeSemantics: true,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.bolt_rounded,
                  color: Color(0xffffde55),
                  size: 15,
                ),
                for (int i = 0; i < 5; i++)
                  AnimatedContainer(
                    duration: reduced
                        ? Duration.zero
                        : const Duration(milliseconds: 240),
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    width: 19,
                    height: 6,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: i >= streak
                            ? const [Color(0x42000000), Color(0x44ffffff)]
                            : streak >= 5
                            ? const [Color(0xffe6ffad), Color(0xff3fe2a4)]
                            : const [Color(0xfffffaa1), Color(0xffffac0d)],
                      ),
                      boxShadow: i < streak
                          ? const [
                              BoxShadow(
                                color: Color(0x60ffcb49),
                                blurRadius: 4,
                              ),
                            ]
                          : const [],
                    ),
                  ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1,
                    fontWeight: FontWeight.w900,
                    color: streak >= 5
                        ? const Color(0xff85ffcf)
                        : const Color(0xffffe477),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
