/// Civil dates use UTC midnight as a day index so DST never changes a streak.
class WinStreak {
  const WinStreak({
    this.lastDay,
    this.days = 0,
    this.bestDays = 0,
    this.bestCombo = 0,
    this.week = 0,
  });

  final DateTime? lastDay;
  final int days, bestDays, bestCombo;

  /// Monday is bit zero. Retain earlier wins in the week even after a gap.
  final int week;

  bool wonOn(int weekday) => week & (1 << (weekday - 1)) != 0;

  WinStreak afterWin(DateTime localTime, int combo) {
    final today = DateTime.utc(localTime.year, localTime.month, localTime.day);
    final gap = lastDay == null ? null : today.difference(lastDay!).inDays;
    final record = combo > bestCombo ? combo : bestCombo;
    // A second win, or travelling back across midnight, cannot add a day.
    if (gap != null && gap <= 0) {
      return WinStreak(
        lastDay: lastDay,
        days: days,
        bestDays: bestDays,
        week: week,
        bestCombo: record,
      );
    }
    final count = gap == 1 ? days + 1 : 1;
    final mask = gap != null && gap < today.weekday ? week : 0;
    return WinStreak(
      lastDay: today,
      days: count,
      bestDays: count > bestDays ? count : bestDays,
      bestCombo: record,
      week: mask | (1 << (today.weekday - 1)),
    );
  }

  Map<String, Object?> toJson() => {
    'date': lastDay?.toIso8601String(),
    'days': days,
    'bestDays': bestDays,
    'bestCombo': bestCombo,
    'week': week,
  };

  factory WinStreak.fromJson(Map<String, dynamic> data) => WinStreak(
    lastDay: DateTime.tryParse(data['date'] ?? ''),
    days: data['days'] ?? 0,
    bestDays: data['bestDays'] ?? 0,
    bestCombo: data['bestCombo'] ?? 0,
    week: data['week'] ?? 0,
  );
}
