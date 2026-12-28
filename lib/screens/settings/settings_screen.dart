import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/developer_tools_config.dart';
import '../../features/entry_flow/age_survey.dart';
import '../../core/reminders/local_reminder_service.dart';
import '../../core/router/navigation_helpers.dart';
import '../../core/theme/game_skin.dart';
import '../../core/theme/game_menu_theme.dart';
import '../../core/utils/analytics_service.dart';
import '../../providers/admob_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/monetization_provider.dart';
import '../../providers/reminder_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/game_menu_components.dart';
import 'widgets/settings_banner_ad.dart';
import 'widgets/settings_controls.dart';

final _ageRestrictedProvider = Provider<bool>(
  (ref) => ref.watch(storageServiceProvider).restricted,
);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static final Uri _privacyPolicyUri = Uri.parse(
    'https://adinkra-tiles-privacy-policy.vercel.app/',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(reminderSettingsProvider);
    final privacyRequired =
        ref.watch(privacyOptionsRequiredProvider).valueOrNull ?? false;
    return GamePopupPage(
      title: 'Settings',
      closeLabel: 'Close settings',
      onClose: () => safeBack(context),
      summary: PlayerProfile(
        name: ref.watch(playerNameProvider),
        onEdit: () => showGamePanel<void>(
          context: context,
          title: 'Player Name',
          closeLabel: 'Cancel name edit',
          builder: (_) => const PlayerNameEditor(),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const QuickPreferences(),
          const SizedBox(height: 12),
          const GameThemePicker(),
          const SizedBox(height: 12),
          const TileStylePicker(),
          const SizedBox(height: 16),
          const Divider(color: Color(0xffdccba8), height: 8),
          _ActionRow(
            icon: Icons.tune_rounded,
            label: 'Game preferences',
            onTap: () => showGamePanel<void>(
              context: context,
              title: 'Preferences',
              closeLabel: 'Close preferences',
              builder: (_) => const GamePreferences(),
            ),
          ),
          GameToggle(
            label: 'Gentle reminders',
            description: 'Occasional reminders around 7 PM',
            value: reminders.enabled,
            onChanged: reminders.busy
                ? null
                : (v) => _setReminder(context, ref, v),
          ),
          _ActionRow(
            icon: Icons.school_rounded,
            label: 'Replay Tutorial',
            onTap: () => context.push('/tutorial?replay=1'),
          ),
          _ActionRow(
            icon: Icons.style_rounded,
            label: 'Adinkra Collection',
            onTap: () => context.push('/tile-preview'),
          ),
          _ActionRow(
            icon: Icons.people_outline_rounded,
            label: 'Age group',
            onTap: () async {
              final storage = ref.read(storageServiceProvider);
              await showAgeSurvey(context, storage, settings: true);
              if (context.mounted && storage.restricted) {
                ref
                    .read(adMobServiceProvider)
                    .applySurveyPolicy(restricted: true);
                ref.invalidate(_ageRestrictedProvider);
                ref.invalidate(monetizationProvider);
              }
            },
          ),
          _ActionRow(
            icon: Icons.shield_rounded,
            label: 'Privacy Policy',
            onTap: () => _openPrivacyPolicy(context),
          ),
          if (privacyRequired)
            _ActionRow(
              icon: Icons.privacy_tip_rounded,
              label: 'Privacy choices',
              onTap: () => _openPrivacyChoices(context, ref),
            ),
          if (developerToolsEnabled)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              iconColor: context.skin.mutedInk,
              collapsedIconColor: context.skin.mutedInk,
              title: Text('Developer Tools', style: context.skin.caption),
              children: [
                _ActionRow(
                  icon: Icons.grid_view_rounded,
                  label: 'DEV: Level Tester',
                  onTap: () => context.push('/developer/levels'),
                ),
                _ActionRow(
                  icon: Icons.delete_outline,
                  label: 'Reset Real Player Progress',
                  onTap: () => _confirmReset(context, ref),
                ),
              ],
            ),
          if (!ref.watch(_ageRestrictedProvider)) const SettingsBannerAd(),
        ],
      ),
    );
  }

  Future<void> _setReminder(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final result = await ref
        .read(reminderSettingsProvider.notifier)
        .setEnabled(enabled);
    if (!context.mounted) return;
    final message = switch (result) {
      ReminderSettingResult.denied =>
        'Notifications are off. You can allow them in your phone’s settings.',
      ReminderSettingResult.unavailable =>
        'Reminders are available on Android and iPhone.',
      ReminderSettingResult.failed =>
        'We couldn’t update reminders. Please try again.',
      _ => null,
    };
    if (message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _openPrivacyPolicy(BuildContext context) async {
    try {
      final opened = await launchUrl(
        _privacyPolicyUri,
        mode: LaunchMode.externalApplication,
      );
      if (opened || !context.mounted) return;
    } catch (_) {
      if (!context.mounted) return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Unable to open the privacy policy. Please try again.'),
      ),
    );
  }

  Future<void> _openPrivacyChoices(BuildContext context, WidgetRef ref) async {
    final shown = await ref
        .read(consentServiceProvider)
        .showPrivacyOptionsForm();
    ref.invalidate(privacyOptionsRequiredProvider);
    if (shown || !context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Unable to open privacy choices. Please try again.'),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final reset = await showGamePanel<bool>(
      context: context,
      title: 'Reset Progress?',
      closeLabel: 'Cancel reset',
      builder: (dialog) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'All level scores and stars will be deleted. This cannot be undone.',
          ),
          const SizedBox(height: 14),
          GamePrimaryButton(
            label: 'Reset',
            tone: GameTone.danger,
            onPressed: () => Navigator.pop(dialog, true),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text('Cancel', style: context.skin.body),
          ),
        ],
      ),
    );
    if (reset != true || !context.mounted) return;
    await ref.read(settingsProvider.notifier).resetProgress();
    AnalyticsService.logResetProgress();
    if (!context.mounted) return;
    ref.invalidate(progressProvider);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Progress reset.')));
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Icon(icon, size: 24, color: context.skin.ink),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: context.skin.body.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 30,
              color: context.skin.ink,
            ),
          ],
        ),
      ),
    ),
  );
}
