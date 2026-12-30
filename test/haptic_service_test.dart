import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sankofa_tiles/core/utils/haptic_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final events = <String>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    events.clear();
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        events.add((call.arguments as String).split('.').last);
      }
      return null;
    });
  });
  tearDown(() {
    HapticService.cancel();
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('tile press lands immediately with a short second pulse', (
    tester,
  ) async {
    HapticService.tilePress(HapticIntensity.high);
    expect(events, ['heavyImpact']);
    await tester.pump(const Duration(milliseconds: 48));
    expect(events, ['heavyImpact', 'lightImpact']);
  });

  testWidgets(
    'a smash replaces the tap tail and milestones get an extra beat',
    (tester) async {
      HapticService.tilePress(HapticIntensity.high);
      await tester.pump(const Duration(milliseconds: 20));
      HapticService.smash(HapticIntensity.high, milestone: true);
      await tester.pump(const Duration(milliseconds: 135));
      expect(events, [
        'heavyImpact',
        'heavyImpact',
        'heavyImpact',
        'mediumImpact',
      ]);
      await tester.pump(const Duration(milliseconds: 90));
      expect(events.last, 'heavyImpact');
      expect(events.length, 5);
    },
  );

  testWidgets('low stays gentle and off cancels queued feedback', (
    tester,
  ) async {
    HapticService.smash(HapticIntensity.low);
    await tester.pump(const Duration(milliseconds: 300));
    expect(events, ['lightImpact']);
    HapticService.smash(HapticIntensity.medium);
    HapticService.tilePress(HapticIntensity.off);
    await tester.pump(const Duration(seconds: 1));
    expect(events, ['lightImpact', 'mediumImpact']);
  });
}
