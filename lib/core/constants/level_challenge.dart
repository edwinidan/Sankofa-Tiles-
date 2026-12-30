enum LevelChallenge {
  normal('Normal', 0),
  hard('Hard', 1),
  superHard('Super Hard', 2);

  const LevelChallenge(this.label, this.extraCovered);
  final String label;
  final int extraCovered;

  static LevelChallenge forLevel(int level) => switch (level % 20) {
    0 => superHard,
    10 || 15 => hard,
    _ => normal,
  };

  static String? preview(int? level) {
    if (level == null) return null;
    final challenge = forLevel(level);
    return challenge == normal ? null : challenge.label;
  }
}
