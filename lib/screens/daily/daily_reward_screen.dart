import '../../core/utils/analytics_service.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/economy/economy_config.dart';
import '../../core/economy/economy_models.dart';
import '../../core/monetization/monetization_config.dart';
import '../../core/monetization/monetization_models.dart';
import '../../core/router/navigation_helpers.dart';
import '../../core/theme/game_skin.dart';
import '../../core/theme/game_menu_theme.dart';
import '../../providers/economy_provider.dart';
import '../../providers/monetization_provider.dart';
import '../../widgets/cowrie_icon.dart';
import '../../widgets/game_menu_components.dart';

class DailyRewardScreen extends ConsumerStatefulWidget {
  const DailyRewardScreen({super.key});
  @override
  ConsumerState<DailyRewardScreen> createState() => _DailyRewardScreenState();
}

class _DailyRewardScreenState extends ConsumerState<DailyRewardScreen>
    with WidgetsBindingObserver {
  bool _claiming = false;
  int _celebration = 0;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleRefresh();
  }

  void _scheduleRefresh() {
    _midnight?.cancel();
    final now = DateTime.now();
    _midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      _refresh,
    );
  }

  void _refresh() {
    _scheduleRefresh();
    setState(() => _celebration = 0);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _claim() async {
    if (_claiming) return;
    setState(() => _claiming = true);
    try {
      final result = await ref
          .read(economyProvider.notifier)
          .claimDailyReward();
      if (mounted && result.hasRewards) setState(() => _celebration++);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not collect your reward. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const rewards = EconomyConfig.dailyRewards;
    final economy = ref.watch(economyProvider);
    final available = ref.read(economyProvider.notifier).canClaimDailyReward();
    // Storage moves to the next day immediately on claim. Keep today's card
    // selected until the next local day, even at the end of a cycle.
    final index =
        (economy.dailyRewardDay - (available ? 1 : 2)) % rewards.length;
    final today = rewards[index];
    final bonus = MonetizationConfig.rewardedReward(
      RewardedPlacement.bonusDailyChest,
    );
    return GamePopupPage(
      title: 'Daily Rewards',
      closeLabel: 'Close daily rewards',
      onClose: () => safeBack(context),
      summary: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _Chest(celebration: _celebration),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              children: [
                Text(
                  available ? 'Today’s reward' : 'Collected today',
                  style: context.skin.caption.copyWith(
                    color: context.skin.tint,
                  ),
                ),
                Text(
                  today.label,
                  style: context.skin.heading.copyWith(
                    color: GameMenuTheme.cream,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (today.boosters.length > 1 ||
                    (today.cowries > 0 && today.boosters.isNotEmpty))
                  Text(
                    _contents(today.cowries, today.boosters),
                    style: context.skin.caption.copyWith(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CowrieIcon(size: 23),
                    const SizedBox(width: 4),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${economy.cowries}',
                          semanticsLabel: '${economy.cowries} Cowries',
                          style: context.skin.body.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int row = 0; row < 2; row++) ...[
            Row(
              children: [
                for (int i = row * 3; i < row * 3 + 3; i++) ...[
                  if (i % 3 != 0) const SizedBox(width: 7),
                  Expanded(
                    child: _RewardCard(
                      reward: rewards[i],
                      current: i == index,
                      claimed: i < index || (i == index && !available),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
          ],
          _RewardCard(
            reward: rewards.last,
            current: index == rewards.length - 1,
            claimed: index == rewards.length - 1 && !available,
            wide: true,
          ),
          const SizedBox(height: 14),
          GamePrimaryButton(
            label: _claiming
                ? 'Collecting…'
                : available
                ? 'Claim'
                : 'Claimed today',
            icon: available ? null : Icons.check_rounded,
            onPressed: available && !_claiming ? _claim : null,
          ),
          if (!available)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Text(
                'Come back tomorrow for your next reward.',
                style: context.skin.caption,
                textAlign: TextAlign.center,
              ),
            ),
          const Divider(height: 24, color: Color(0xffdccba8)),
          Text(
            'Bonus chest',
            textAlign: TextAlign.center,
            style: context.skin.heading,
          ),
          const SizedBox(height: 3),
          Text(
            _contents(bonus.cowries, bonus.boosters),
            style: context.skin.caption,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 9),
          const _BonusChestButton(),
        ],
      ),
    );
  }
}

String _contents(int cowries, Map<BoosterType, int> boosters) => [
  if (cowries > 0) '$cowries Cowries',
  for (final item in boosters.entries) '${item.value} ${item.key.label}',
].join(' + ');

class _Chest extends StatelessWidget {
  const _Chest({required this.celebration});
  final int celebration;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(celebration),
    tween: Tween(begin: celebration == 0 ? 1 : 0, end: 1),
    duration: GameMotion.duration(context, const Duration(milliseconds: 900)),
    child: Image.asset(
      GameArtwork.daily,
      width: 81,
      height: 81,
      excludeFromSemantics: true,
    ),
    builder: (context, t, child) => Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Transform.scale(scale: 1 + .17 * math.sin(math.pi * t), child: child),
        if (t < 1)
          for (int i = 0; i < 8; i++)
            Transform.translate(
              offset: Offset.fromDirection(math.pi * i / 4, 24 + 34 * t),
              child: Transform.scale(
                scale: math.sin(math.pi * t),
                child: const Icon(
                  Icons.auto_awesome,
                  color: GameMenuTheme.gold,
                  size: 21,
                ),
              ),
            ),
      ],
    ),
  );
}

class _RewardCard extends StatelessWidget {
  const _RewardCard({
    required this.reward,
    required this.current,
    required this.claimed,
    this.wide = false,
  });
  final DailyReward reward;
  final bool current, claimed, wide;

  @override
  Widget build(BuildContext context) {
    final contents = _contents(reward.cowries, reward.boosters);
    final heading = Text(
      'Day ${reward.day}',
      style: context.skin.body.copyWith(fontSize: 14),
      textAlign: TextAlign.center,
    );
    final icons = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (reward.cowries > 0) const CowrieIcon(size: 34),
        for (final type in reward.boosters.keys)
          Image.asset(
            GameArtwork.booster(type),
            width: 32,
            height: 33,
            fit: BoxFit.contain,
          ),
      ],
    );
    return Semantics(
      label:
          'Day ${reward.day}, $contents${current ? ", today" : ""}${claimed ? ", claimed" : ""}',
      excludeSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              vertical: wide ? 8 : 5,
              horizontal: 3,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: current
                    ? const [Color(0xfffffdcb), Color(0xffffd566)]
                    : wide
                    ? const [Color(0xfff5eeff), Color(0xffdfceff)]
                    : [const Color(0xfffffefa), context.skin.tint],
              ),
              border: Border.all(
                color: current
                    ? const Color(0xffffa409)
                    : wide
                    ? const Color(0xffa083df)
                    : context.skin.track,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: current
                      ? const Color(0xffcd780b)
                      : wide
                      ? const Color(0xff835cc3)
                      : context.skin.accent,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: wide
                ? Row(
                    children: [
                      const SizedBox(width: 8),
                      FittedBox(child: icons),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          children: [
                            heading,
                            Text(
                              contents,
                              style: context.skin.caption,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  )
                : Column(
                    children: [
                      FittedBox(fit: BoxFit.scaleDown, child: heading),
                      SizedBox(
                        height: 35,
                        child: FittedBox(fit: BoxFit.scaleDown, child: icons),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          reward.cowries > 0
                              ? '+${reward.cowries}'
                              : reward.boosters.length > 1
                              ? '${reward.boosters.values.first} each'
                              : reward.label,
                          style: context.skin.body.copyWith(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
          ),
          if (claimed)
            const Positioned(
              top: -4,
              right: -3,
              child: CircleAvatar(
                radius: 10,
                backgroundColor: Color(0xff409c27),
                child: Icon(Icons.check_rounded, color: Colors.white, size: 17),
              ),
            ),
        ],
      ),
    );
  }
}

class _BonusChestButton extends ConsumerStatefulWidget {
  const _BonusChestButton();

  @override
  ConsumerState<_BonusChestButton> createState() => _BonusChestButtonState();
}

class _BonusChestButtonState extends ConsumerState<_BonusChestButton> {
  bool _offerReported = false;
  bool _loading = false;
  bool _adUnavailable = false;

  @override
  Widget build(BuildContext context) {
    final availability = ref
        .watch(monetizationProvider)
        .rewardedAvailability[RewardedPlacement.bonusDailyChest];
    final canRequest = availability?.canRequest ?? true;
    if (!_offerReported && canRequest) {
      _offerReported = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          AnalyticsService.offerShown(RewardedPlacement.bonusDailyChest.name);
        }
      });
    }
    final label = _loading
        ? 'Loading…'
        : _adUnavailable
        ? 'Ad Unavailable'
        : availability?.label ?? 'Watch Ad';

    return GamePrimaryButton(
      tone: GameTone.reward,
      height: 50,
      label: label,
      icon: canRequest && !_adUnavailable
          ? Icons.ondemand_video_outlined
          : Icons.check,
      width: double.infinity,
      onPressed: canRequest && !_loading && !_adUnavailable ? _watchAd : null,
    );
  }

  Future<void> _watchAd() async {
    setState(() {
      _loading = true;
      _adUnavailable = false;
    });
    final messenger = ScaffoldMessenger.of(context);
    final result = await ref
        .read(monetizationProvider.notifier)
        .completeRewardedAd(placement: RewardedPlacement.bonusDailyChest);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _adUnavailable =
          !result.completed &&
          result.status != PurchaseStatus.unavailable &&
          result.status != PurchaseStatus.loading;
    });
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
  }
}
