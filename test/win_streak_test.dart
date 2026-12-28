import 'package:flutter_test/flutter_test.dart';
import 'package:sankofa_tiles/core/scoring/level_scoring.dart';
import 'package:sankofa_tiles/core/utils/storage_service.dart';
import 'package:sankofa_tiles/models/win_streak.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'campaign wins count once per local day across year and week boundaries',
    () {
      final first = const WinStreak().afterWin(
        DateTime(2023, 12, 31, 23, 59),
        9,
      );
      expect(first.days, 1);
      expect(first.wonOn(DateTime.sunday), isTrue);
      final second = first.afterWin(DateTime(2024, 1, 1, 0, 1), 4);
      expect(second.days, 2);
      expect(second.wonOn(DateTime.monday), isTrue);
      expect(second.wonOn(DateTime.sunday), isFalse);
      final repeat = second.afterWin(DateTime(2024, 1, 1, 12), 16);
      expect(repeat.days, 2);
      expect(repeat.bestCombo, 16);
      final gap = repeat.afterWin(DateTime(2024, 1, 3), 7);
      expect(gap.days, 1);
      expect(gap.bestDays, 2);
      expect(gap.bestCombo, 16);
      expect(gap.wonOn(1), isTrue);
      expect(gap.wonOn(2), isFalse);
      expect(gap.wonOn(3), isTrue);
      expect(gap.afterWin(DateTime(2024, 1, 2), 1).toJson(), gap.toJson());
    },
  );

  test(
    'reset clears win history but preserves voice preference and daily claims',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      await storage.saveWinStreak(
        storage.winStreak.afterWin(DateTime(2026, 12, 28), 11),
      );
      await storage.setComboVoiceEnabled(false);
      await storage.setLastDailyClaimDate('2026-12-28');
      final restored = StorageService();
      await restored.init();
      expect(restored.winStreak.days, 1);
      expect(restored.winStreak.bestCombo, 11);
      expect(restored.winStreak.wonOn(DateTime.monday), isTrue);
      await restored.resetAllProgress();
      expect(restored.winStreak.days, 0);
      expect(restored.winStreak.bestCombo, 0);
      expect(restored.comboVoiceEnabled, isFalse);
      expect(restored.getLastDailyClaimDate(), '2026-12-28');
    },
  );

  test('later combo tiers have bounded bonuses', () {
    expect([5, 10, 15, 25, 35, 50, 100].map(comboBonusForStreak), [
      100,
      100,
      150,
      175,
      200,
      200,
      200,
    ]);
  });
}
