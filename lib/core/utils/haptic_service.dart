import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

enum HapticIntensity { off, low, medium, high }

enum _Weight { tick, light, medium, heavy }

typedef _Beat = (int, _Weight);

/// Timings are offsets from the interaction, in milliseconds. The platform
/// controls each individual impact's duration and physical strength.
abstract final class HapticService {
  static final _pending = <Timer>[];

  static void cancel() {
    for (final timer in _pending) {
      timer.cancel();
    }
    _pending.clear();
  }

  static void _play(HapticIntensity intensity, List<_Beat> beats) {
    // A new tap or smash replaces the tail of the previous impact.
    cancel();
    if (intensity == HapticIntensity.off) return;
    for (final (delay, weight) in beats) {
      if (delay == 0) {
        _fire(intensity, weight);
      } else if (intensity != HapticIntensity.low) {
        _pending.add(
          Timer(Duration(milliseconds: delay), () => _fire(intensity, weight)),
        );
      }
    }
  }

  static void _fire(HapticIntensity intensity, _Weight weight) {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    final strength = switch (intensity) {
      HapticIntensity.off => null,
      HapticIntensity.low =>
        weight == _Weight.heavy ? _Weight.light : _Weight.tick,
      HapticIntensity.medium => _Weight.values[(weight.index - 1).clamp(0, 3)],
      HapticIntensity.high => weight,
    };
    switch (strength) {
      case null:
        return;
      case _Weight.tick:
        HapticFeedback.selectionClick();
      case _Weight.light:
        HapticFeedback.lightImpact();
      case _Weight.medium:
        HapticFeedback.mediumImpact();
      case _Weight.heavy:
        HapticFeedback.heavyImpact();
    }
  }

  static void selectionClick(HapticIntensity intensity) =>
      _play(intensity, const [(0, _Weight.medium)]);

  static void tilePress(HapticIntensity intensity) =>
      _play(intensity, const [(0, _Weight.heavy), (48, _Weight.light)]);

  static void denied(HapticIntensity intensity) =>
      _play(intensity, const [(0, _Weight.medium), (88, _Weight.heavy)]);

  static void smash(HapticIntensity intensity, {bool milestone = false}) =>
      _play(intensity, [
        (0, _Weight.heavy),
        (62, _Weight.heavy),
        (135, _Weight.medium),
        if (milestone) (225, _Weight.heavy),
      ]);

  static void hint(HapticIntensity intensity) =>
      _play(intensity, const [(0, _Weight.light), (85, _Weight.medium)]);

  static void shuffle(HapticIntensity intensity) => _play(intensity, const [
    (0, _Weight.light),
    (65, _Weight.medium),
    (145, _Weight.heavy),
  ]);

  static void win(HapticIntensity intensity) => _play(intensity, const [
    (0, _Weight.heavy),
    (65, _Weight.heavy),
    (145, _Weight.medium),
    (285, _Weight.medium),
    (395, _Weight.heavy),
    (550, _Weight.heavy),
  ]);

  static void loss(HapticIntensity intensity) => _play(intensity, const [
    (0, _Weight.heavy),
    (215, _Weight.heavy),
    (460, _Weight.medium),
  ]);
}
