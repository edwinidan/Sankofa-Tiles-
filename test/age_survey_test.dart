import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sankofa_tiles/app_bootstrapper.dart';
import 'package:sankofa_tiles/core/ads/admob_service.dart';
import 'package:sankofa_tiles/core/startup/app_startup.dart';
import 'package:sankofa_tiles/core/utils/analytics_service.dart';
import 'package:sankofa_tiles/core/utils/storage_service.dart';
import 'package:sankofa_tiles/models/age_response.dart';

void main() {
  final events = <(String, Map<String, Object>)>[];
  setUp(() {
    events.clear();
    AnalyticsService.observer = (event, params) {
      if (event.startsWith('demographic_')) events.add((event, params));
    };
  });
  tearDown(() => AnalyticsService.observer = null);

  Future<StorageService> launch(WidgetTester tester) async {
    final storage = StorageService();
    await storage.init();
    final controller = AppStartupController(loadStorage: () async => storage);
    addTearDown(controller.dispose);
    await tester.pumpWidget(AppBootstrapper(controller: controller));
    await tester.pumpAndSettle();
    return storage;
  }

  for (final (tap, event, expected) in [
    ('25–34', 'demographic_age_selected', AgeResponse.age25to34),
    ('Prefer not to say', 'demographic_declined', AgeResponse.declined),
    ('close', 'demographic_prompt_dismissed', AgeResponse.dismissed),
    ('back', 'demographic_prompt_dismissed', AgeResponse.dismissed),
  ]) {
    testWidgets('First launch handles $tap once', (tester) async {
      SharedPreferences.setMockInitialValues({
        'animated_opening_enabled': false,
      });
      final storage = await launch(tester);
      expect(
        find.text(
          'Help us make Adinkra Tiles even better by sharing your age group.',
        ),
        findsOneWidget,
      );
      expect(events.single.$1, 'demographic_prompt_shown');
      expect(events.single.$2['install_cohort'], 'new');
      if (tap == 'back') {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(
          tap == 'close'
              ? find.byTooltip('Close age question')
              : find.text(tap),
        );
      }
      await tester.pumpAndSettle();
      expect(events, hasLength(2));
      expect(events.last.$1, event);
      expect(events.last.$2['age_band'], expected.adult ? expected.name : null);
      expect(storage.ageResponse, expected);
      await tester.pumpWidget(const SizedBox.shrink());
      final restored = await launch(tester);
      expect(restored.ageResponse, expected);
      expect(
        find.text(
          'Help us make Adinkra Tiles even better by sharing your age group.',
        ),
        findsNothing,
      );
      expect(events, hasLength(2));
    });
  }

  testWidgets(
    'Returning players can remove a range without repeating the survey',
    (tester) async {
      SharedPreferences.setMockInitialValues({'tutorial_complete': true});
      final storage = await launch(tester);
      expect(events.single.$2['install_cohort'], 'existing');
      await tester.tap(find.text('55+'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Age group'));
      await tester.tap(find.text('Age group'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove answer'));
      await tester.pumpAndSettle();
      expect(storage.ageResponse, AgeResponse.removed);
      expect(events.last.$1, 'demographic_age_updated');
      expect(events.last.$2.containsKey('age_band'), isFalse);
    },
  );

  testWidgets('Under 18 stays local and removal keeps protections', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await launch(tester);
    await tester.tap(find.text('Under 18'));
    await tester.pumpAndSettle();
    expect(events.single.$1, 'demographic_prompt_shown');
    expect(storage.restricted, isTrue);
    expect(await AdMobService.shared.initialize(), isFalse);
    await storage.saveAgeResponse(AgeResponse.removed);
    expect(storage.restricted, isTrue);
    expect(storage.ageResponse, AgeResponse.removed);
  });
}
