import 'package:flutter/material.dart';

import 'game_menu_theme.dart';

extension GameSkinContext on BuildContext {
  GameSkin get skin => Theme.of(this).extension<GameSkin>() ?? GameSkin.green;
}

/// Semantic colors for the game chrome. Artwork and tile faces retain their
/// own colors, with separate treatments for the scenery and felt texture.
class GameSkin extends ThemeExtension<GameSkin> {
  const GameSkin._({
    required this.name,
    required this.label,
    required this.primary,
    required this.secondary,
    required this.panel,
    required this.border,
    required this.track,
    required this.tint,
    required this.dark,
    required this.middle,
    required this.card,
    required this.glow,
    required this.disc,
  });

  static const green = GameSkin._(
    name: 'green',
    label: 'Green',
    primary: GameTone.primary,
    secondary: GameTone.forest,
    panel: Color(0xff197341),
    border: Color(0xff10552e),
    track: Color(0xffafdcb7),
    tint: Color(0xffe4f6df),
    dark: Color(0xff101a16),
    middle: Color(0xff13241e),
    card: Color(0xff203329),
    glow: Color(0xff263a30),
    disc: [
      Color(0xffb3ef70),
      Color(0xff5ec33d),
      Color(0xff25963a),
      Color(0xff096030),
    ],
  );
  static const blue = GameSkin._(
    name: 'blue',
    label: 'Blue',
    primary: GameTone.azure,
    secondary: GameTone.secondary,
    panel: Color(0xff1c56a1),
    border: Color(0xff154583),
    track: Color(0xffbcd4fe),
    tint: Color(0xffe6f3ff),
    dark: Color(0xff0b1931),
    middle: Color(0xff102745),
    card: Color(0xff183457),
    glow: Color(0xff21446b),
    disc: [
      Color(0xffa6edff),
      Color(0xff41b5fa),
      Color(0xff2076da),
      Color(0xff104495),
    ],
  );
  static const values = [green, blue];
  static GameSkin fromName(String? name) =>
      values.firstWhere((skin) => skin.name == name, orElse: () => green);

  final String name, label;
  final GameTone primary, secondary;
  final Color panel, border, track, tint, dark, middle, card, glow;
  final List<Color> disc;
  Color get ink => secondary.ink;
  Color get mutedInk =>
      this == green ? const Color(0xff436454) : GameMenuTheme.mutedInk;
  TextStyle get body => GameMenuTheme.body.copyWith(color: ink);
  TextStyle get caption => GameMenuTheme.caption.copyWith(color: mutedInk);
  TextStyle get heading => GameMenuTheme.heading.copyWith(color: ink);
  Color get accent => secondary.face;
  LinearGradient get surface => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [secondary.highlight, accent, secondary.edge, accent],
    stops: const [0, .32, .75, 1],
  );
  GameTone resolve(GameTone tone) => switch (tone) {
    GameTone.primary || GameTone.collection => primary,
    GameTone.secondary => secondary,
    _ => tone,
  };

  // Remap the green felt's luminance into blue while keeping its grain.
  // dart format off
  ColorFilter? get felt => this == blue ? const ColorFilter.matrix([
    .65, .02, 0, 0, 0,
    0, .72, .12, 0, 0,
    0, .85, .48, 0, 0,
    0, 0, 0, 1, 0,
  ]) : null;

  ColorFilter get iconFilter => this == blue ? GameArtworkFilter.sky : const ColorFilter.matrix([
    .72, .06, .03, 0, 30,
    .02, .56, .27, 0, 32,
    .03, .53, .25, 0, 26,
    0, 0, 0, 1, 0,
  ]);
  // dart format on

  @override
  GameSkin copyWith() => this;
  @override
  GameSkin lerp(GameSkin? other, double t) => t < .5 ? this : other ?? this;
}
