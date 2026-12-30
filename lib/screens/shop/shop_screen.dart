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

class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  ShopSection _section = ShopSection.featured;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final store = ref.read(monetizationProvider.notifier);
        store.refresh();
        store.viewShopSection(_section);
      }
    });
  }

  Future<void> _run(
    Future<String> Function(MonetizationNotifier) action,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final message = await action(ref.read(monetizationProvider.notifier));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final economy = ref.watch(economyProvider);
    final state = ref.watch(monetizationProvider);
    final products = state.products.where((p) => p.section == _section);
    final busy =
        _busy ||
        state.purchaseStatus == PurchaseStatus.pending ||
        state.purchaseStatus == PurchaseStatus.restoring ||
        state.purchaseStatus == PurchaseStatus.loading;
    return GamePopupPage(
      title: 'Shop',
      closeLabel: 'Close shop',
      onClose: () => safeBack(context),
      summary: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 6,
        children: [
          GameCurrencyDisplay(amount: economy.cowries, showLabel: false),
          for (final type in BoosterType.values)
            _Quantity(
              count: economy.boosterCount(type),
              type: type,
              wallet: true,
            ),
          if (state.removeAdsActive)
            const Text('Remove Ads active', style: GameMenuTheme.badge),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Tabs(
            selected: _section,
            onSelected: (section) {
              setState(() => _section = section);
              ref.read(monetizationProvider.notifier).viewShopSection(section);
            },
          ),
          const SizedBox(height: 12),
          if (_section == ShopSection.boosters) ...[
            for (final entry in EconomyConfig.prices.entries)
              _PowerUpCard(
                type: entry.key,
                price: entry.value,
                owned: economy.boosterCount(entry.key),
                affordable: economy.cowries >= entry.value,
                onBuy: _busy
                    ? null
                    : () => _run((_) async {
                        final bought = await ref
                            .read(economyProvider.notifier)
                            .buyBooster(entry.key);
                        return bought
                            ? 'Added 1 ${entry.key.label} to your inventory.'
                            : 'Not enough Cowries.';
                      }),
              ),
            if (products.isNotEmpty && !state.offline && state.productsLoaded)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  'Power-Up Packs',
                  style: context.skin.heading,
                  textAlign: TextAlign.center,
                ),
              ),
          ],
          if (state.offline)
            Text(
              _section == ShopSection.boosters
                  ? 'Store packs are offline. You can still spend Cowries.'
                  : 'Shop is offline. Gameplay remains available.',
              textAlign: TextAlign.center,
            )
          else if (!state.productsLoaded)
            Text(
              state.purchaseStatus == PurchaseStatus.loading
                  ? 'Loading offers…'
                  : 'Products are unavailable right now.',
              textAlign: TextAlign.center,
            )
          else ...[
            if (_section == ShopSection.featured)
              _Gift(
                state: state,
                onWatch: busy
                    ? null
                    : () => _run((store) async {
                        final result = await store.completeRewardedAd(
                          placement: RewardedPlacement.smallShopReward,
                        );
                        return result.message;
                      }),
              ),
            if (products.isEmpty &&
                _section != ShopSection.featured &&
                _section != ShopSection.boosters)
              const Text(
                'No offers available right now.',
                textAlign: TextAlign.center,
              ),
            for (final product in products)
              _ProductCard(
                product: product,
                state: state,
                onBuy: busy
                    ? null
                    : () => _run((store) async {
                        return (await store.purchaseProduct(
                          product.id,
                        )).message;
                      }),
              ),
          ],
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: context.skin.ink,
              disabledForegroundColor: context.skin.mutedInk,
              minimumSize: const Size(48, 48),
            ),
            icon: const Icon(Icons.restore),
            label: Text(
              state.purchaseStatus == PurchaseStatus.restoring
                  ? 'Restoring…'
                  : 'Restore Purchases',
              style: context.skin.body,
              textAlign: TextAlign.center,
            ),
            onPressed: busy || state.offline
                ? null
                : () => _run((store) async {
                    store.viewShopSection(ShopSection.restorePurchases);
                    return (await store.restorePurchases()).message;
                  }),
          ),
          Text(
            'Restores permanent unlocks saved on this device. Cowries and boosters are excluded.',
            style: context.skin.caption,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.selected, required this.onSelected});
  final ShopSection selected;
  final ValueChanged<ShopSection> onSelected;

  // Standalone Remove Ads stays hidden until store billing is configured.
  static const sections = [
    ShopSection.featured,
    ShopSection.boosters,
    ShopSection.cowries,
    ShopSection.cosmetics,
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns =
          box.maxWidth >= MediaQuery.textScalerOf(context).scale(300) ? 4 : 2;
      return Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final section in sections)
            Semantics(
              selected: section == selected,
              child: GamePressable(
                onTap: () => onSelected(section),
                child: Container(
                  width: (box.maxWidth + 4) / columns - 4,
                  height: 48,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: selected == section ? context.skin.surface : null,
                    color: selected == section ? null : GameMenuTheme.cream,
                    border: Border.all(
                      color: section == selected
                          ? context.skin.ink
                          : const Color(0xffddc59a),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: section == selected
                            ? context.skin.ink
                            : const Color(0xffd5bb8c),
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      section.label,
                      style: section == selected
                          ? GameMenuTheme.badge.copyWith(fontSize: 15)
                          : context.skin.body.copyWith(fontSize: 15),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _Quantity extends StatelessWidget {
  const _Quantity({required this.count, this.type, this.wallet = false});
  final int count;
  final BoosterType? type;
  final bool wallet;
  @override
  Widget build(BuildContext context) {
    final label = '$count ${type?.label ?? "Cowries"}';
    return Tooltip(
      message: label,
      child: Semantics(
        excludeSemantics: true,
        label: label,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (type == null)
              const CowrieIcon(size: 28)
            else
              GameArtwork.boosterIcon(type!),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                '$count',
                style: wallet
                    ? GameMenuTheme.panelTitle.copyWith(fontSize: 17)
                    : context.skin.heading,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Offer extends StatelessWidget {
  const _Offer({
    required this.title,
    required this.details,
    required this.action,
    this.gift = false,
  });
  final String title;
  final List<Widget> details;
  final Widget action;
  final bool gift;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: gift ? const Color(0xffffedbe) : const Color(0xfffffbef),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: gift ? const Color(0xffefa948) : const Color(0xffdfc89c),
        width: 1.5,
      ),
    ),
    child: Column(
      children: [
        Text(title, style: context.skin.heading, textAlign: TextAlign.center),
        const SizedBox(height: 6),
        ...details,
        const SizedBox(height: 10),
        action,
      ],
    ),
  );
}

class _PowerUpCard extends StatelessWidget {
  const _PowerUpCard({
    required this.type,
    required this.price,
    required this.owned,
    required this.affordable,
    required this.onBuy,
  });

  final BoosterType type;
  final int price, owned;
  final bool affordable;
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) {
    final description = switch (type) {
      BoosterType.hint => 'Light up a matching pair.',
      BoosterType.undo => 'Take back a move after your free Undo.',
      BoosterType.shuffle => 'Empty the tray and rearrange the board.',
      BoosterType.openPath => 'Reshuffle and clear a pair when stuck.',
    };
    return _Offer(
      title: type.label,
      details: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GameArtwork.boosterIcon(type),
            const SizedBox(width: 6),
            Text('Owned: $owned', style: context.skin.body),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          description,
          style: context.skin.caption,
          textAlign: TextAlign.center,
        ),
        if (!affordable)
          Text('Not enough Cowries', style: context.skin.caption),
      ],
      action: GamePrimaryButton(
        key: ValueKey('buy-${type.name}'),
        height: 50,
        label: 'Buy 1 · $price Cowries',
        onPressed: affordable ? onBuy : null,
      ),
    );
  }
}

class _Gift extends StatelessWidget {
  const _Gift({required this.state, required this.onWatch});
  final MonetizationState state;
  final VoidCallback? onWatch;

  @override
  Widget build(BuildContext context) {
    const placement = RewardedPlacement.smallShopReward;
    final availability = state.rewardedAvailability[placement];
    final limit =
        availability?.limit ?? MonetizationConfig.smallShopRewardDailyLimit;
    final remaining = availability?.remaining ?? limit;
    final canRequest = availability?.canRequest ?? true;
    final label = availability?.label ?? 'Watch Ad';
    return _Offer(
      gift: true,
      title: 'Free Shop Gift',
      details: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Image.asset(
              GameArtwork.daily,
              width: 46,
              height: 46,
              excludeFromSemantics: true,
            ),
            _Quantity(
              count: MonetizationConfig.rewardedReward(placement).cowries,
            ),
            Text('Optional ad', style: context.skin.caption),
          ],
        ),
        Text(
          canRequest ? '$remaining of $limit remaining today' : label,
          style: context.skin.caption,
          textAlign: TextAlign.center,
        ),
      ],
      action: GamePrimaryButton(
        height: 50,
        label: state.purchaseStatus == PurchaseStatus.loading
            ? 'Loading…'
            : label,
        tone: GameTone.reward,
        icon: Icons.ondemand_video,
        onPressed: canRequest ? onWatch : null,
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.state,
    required this.onBuy,
  });
  final ShopProduct product;
  final MonetizationState state;
  final VoidCallback? onBuy;
  @override
  Widget build(BuildContext context) {
    final reward = product.reward;
    final owned =
        product.oneTime &&
        (state.ownedProductIds.contains(product.id) ||
            (product.type == ProductType.cosmetic &&
                reward.cosmeticIds.isNotEmpty &&
                reward.cosmeticIds.every(state.entitlementIds.contains)));
    final pending =
        state.activeProductId == product.id &&
        (state.purchaseStatus == PurchaseStatus.pending ||
            state.purchaseStatus == PurchaseStatus.verificationPending);
    return _Offer(
      title: product.title,
      details: [
        if (reward.cowries > 0 || reward.boosters.isNotEmpty)
          Wrap(
            spacing: 12,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (reward.cowries > 0) _Quantity(count: reward.cowries),
              for (final entry in reward.boosters.entries)
                _Quantity(count: entry.value, type: entry.key),
            ],
          ),
        if (product.oneTime)
          Text(
            product.description,
            style: context.skin.caption,
            textAlign: TextAlign.center,
          ),
      ],
      action: GamePrimaryButton(
        height: 50,
        icon: owned ? Icons.check : Icons.shopping_bag_outlined,
        label: owned
            ? 'Owned'
            : pending
            ? 'Pending…'
            : !product.available
            ? 'Unavailable'
            : 'Buy (${product.priceLabel})',
        onPressed: owned || pending || !product.available ? null : onBuy,
      ),
    );
  }
}
