import 'package:flutter/material.dart';

import '../../core/theme/game_skin.dart';
import '../../core/utils/analytics_service.dart';
import '../../core/utils/storage_service.dart';
import '../../models/age_response.dart';
import '../../widgets/game_menu_components.dart';

Future<void> showAgeSurvey(
  BuildContext context,
  StorageService storage, {
  bool settings = false,
}) async {
  final cohort = storage.existingInstall ? 'existing' : 'new';
  final previous = storage.ageResponse;
  final choice = showGamePanel<AgeResponse>(
    context: context,
    title: settings ? 'Age group' : 'Welcome!',
    closeLabel: 'Close age question',
    builder: (dialog) => _AgeChoices(
      previous: previous,
      restricted: storage.restricted,
      settings: settings,
    ),
  );
  if (!settings && !storage.restricted) {
    AnalyticsService.ageSurvey('demographic_prompt_shown', cohort);
  }
  final result = await choice;
  if (settings && result == null) return;
  final response = result ?? AgeResponse.dismissed;
  if (response == AgeResponse.under18) AnalyticsService.restrictMeasurement();
  if (!storage.restricted && response != AgeResponse.under18) {
    final event = settings
        ? 'demographic_age_updated'
        : switch (response) {
            AgeResponse.dismissed => 'demographic_prompt_dismissed',
            AgeResponse.declined => 'demographic_declined',
            _ => 'demographic_age_selected',
          };
    AnalyticsService.ageSurvey(
      event,
      cohort,
      band: response.adult ? response.name : null,
    );
  }
  await storage.saveAgeResponse(response);
}

class _AgeChoices extends StatelessWidget {
  const _AgeChoices({
    required this.previous,
    required this.restricted,
    required this.settings,
  });
  final AgeResponse? previous;
  final bool restricted;
  final bool settings;

  @override
  Widget build(BuildContext context) {
    void select(AgeResponse value) {
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context, value);
      }
    }

    return Column(
      children: [
        Text(
          settings
              ? 'What’s your age group?'
              : 'Help us make Adinkra Tiles even better by sharing your age group.',
          style: context.skin.heading,
          textAlign: TextAlign.center,
        ),
        if (settings && restricted) ...[
          const SizedBox(height: 6),
          Text(
            'Your answer stays on this device.',
            style: context.skin.caption,
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: 8,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (final band in AgeResponse.values.where((a) => a.isBand))
                GamePrimaryButton(
                  width: (box.maxWidth - 8) / 2,
                  height: 52,
                  label: band.label,
                  icon: previous == band ? Icons.check_rounded : null,
                  onPressed: () => select(band),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () =>
              select(settings ? AgeResponse.removed : AgeResponse.declined),
          child: Text(
            settings ? 'Remove answer' : 'Prefer not to say',
            style: context.skin.body,
          ),
        ),
      ],
    );
  }
}
