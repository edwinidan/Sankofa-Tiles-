import 'package:flutter/material.dart';

/// Menu styles are opt-in so they never change board or tile contrast.
abstract final class GameMenuTheme {
  static const sky = Color(0xff86ceff);
  static const blue = Color(0xff418bd0);
  static const navy = Color(0xff193e73);
  static const mutedInk = Color(0xff496285);
  static const cream = Color(0xfffff6df);
  static const gold = Color(0xffffd344);
  static const lightGold = Color(0xffffe8a5);
  static const lime = Color(0xff7bc600);
  static const lavender = Color(0xff9167d1);
  static const rose = Color(0xffdc6372);
  static const orange = Color(0xffff9828);
  static const coral = Color(0xffee5653);
  static const disabled = Color(0xff728ba9);
  static const contentWidth = 560.0;
  static const gap = 12.0;
  static const touchSize = 48.0;

  static const panelTitle = TextStyle(
    fontSize: 25,
    height: 1.14,
    fontWeight: FontWeight.w900,
    color: cream,
    shadows: [
      Shadow(color: Color(0xff123766), offset: Offset(0, 2), blurRadius: 2),
    ],
  );
  static const heading = TextStyle(
    fontSize: 19,
    height: 1.2,
    fontWeight: FontWeight.w900,
    color: navy,
  );
  static const body = TextStyle(
    fontSize: 16,
    height: 1.32,
    fontWeight: FontWeight.w700,
    color: navy,
  );
  static const caption = TextStyle(
    fontSize: 14,
    height: 1.32,
    fontWeight: FontWeight.w600,
    color: mutedInk,
  );
  static const badge = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w900,
    color: Colors.white,
    shadows: [
      Shadow(color: Colors.black54, offset: Offset(0, 1), blurRadius: 2),
    ],
  );

  static TextStyle button(BuildContext context, double size) => TextStyle(
    fontFamily: Theme.of(context).platform == TargetPlatform.iOS
        ? '.SF Pro Display'
        : null,
    fontSize: size,
    fontWeight: FontWeight.w900,
    letterSpacing: -.5,
    height: 1.1,
  );

  static const goldEdge = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xffffeb81), Color(0xffffc421), gold, Color(0xffffb310)],
    stops: [0, .09, .85, 1],
  );
  static const panelShadow = [
    BoxShadow(color: Color(0x55223d75), offset: Offset(0, 6), blurRadius: 10),
  ];
}

/// Highlight, face, lower bevel and text outline share the same hue.
enum GameTone {
  primary(
    Color(0xffb7f500),
    GameMenuTheme.lime,
    Color(0xff22710b),
    Color(0xff31540c),
  ),
  secondary(
    GameMenuTheme.sky,
    GameMenuTheme.blue,
    Color(0xff2453ae),
    GameMenuTheme.navy,
  ),
  forest(
    Color(0xff9be99a),
    Color(0xff42ac61),
    Color(0xff18733d),
    Color(0xff0a4027),
  ),
  azure(
    Color(0xff99efff),
    Color(0xff2daafb),
    Color(0xff1465c6),
    Color(0xff073874),
  ),
  collection(
    Color(0xffcea2ff),
    GameMenuTheme.lavender,
    Color(0xff6737ac),
    Color(0xff432977),
  ),
  reward(
    Color(0xffffd869),
    GameMenuTheme.orange,
    Color(0xffbf570f),
    Color(0xff7e3900),
  ),
  danger(
    Color(0xffffa595),
    GameMenuTheme.coral,
    Color(0xffb02c44),
    Color(0xff7e172d),
  ),
  disabled(
    Color(0xffb5c8db),
    GameMenuTheme.disabled,
    Color(0xff50627c),
    Color(0xff32445f),
  );

  const GameTone(this.highlight, this.face, this.edge, this.ink);
  final Color highlight, face, edge, ink;
}

abstract final class GameMotion {
  static const press = Duration(milliseconds: 70);
  static const release = Duration(milliseconds: 180);
  static const panel = Duration(milliseconds: 260);
  static const entrance = Duration(milliseconds: 420);
  static const shortcut = Duration(milliseconds: 890);
  static Duration duration(BuildContext context, Duration normal) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : normal;
}

// Soften the painted surfaces without washing out labels or their shadows.
// Keep each RGB row near white at full intensity and preserve the alpha mask.
abstract final class GameArtworkFilter {
  // dart format off
  static const sky = ColorFilter.matrix([
    .68, .11, .06, 0, 39,
    .04, .72, .07, 0, 44,
    .03, .06, .69, 0, 56,
    0, 0, 0, 1, 0,
  ]);
  static const soft = ColorFilter.matrix([
    .77, .06, .03, 0, 36,
    .03, .77, .03, 0, 43,
    .04, .06, .70, 0, 51,
    0, 0, 0, 1, 0,
  ]);
  // dart format on
}
