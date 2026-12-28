/// Each cue has one spelling shared by the overlay and its recorded audio.
enum ComboCheer {
  great('Great'),
  excellent('Excellent'),
  fantastic('Fantastic'),
  amazing('Amazing'),
  incredible('Incredible'),
  spectacular('Spectacular'),
  legendary('Legendary'),
  phenomenal('Phenomenal'),
  brilliant('Brilliant'),
  unstoppable('Unstoppable'),
  wellPlayed('Well played');

  const ComboCheer(this.title);
  final String title;
  String get asset => 'cheer_${title.toLowerCase().replaceAll(' ', '_')}.wav';

  static ComboCheer? forRun(int streak, {bool finalPair = false}) {
    if (streak >= 5 && streak % 5 == 0) {
      if (streak <= 50) return values[streak ~/ 5 - 1];
      return values[6 + (streak ~/ 5) % 4];
    }
    return finalPair ? wellPlayed : null;
  }
}
