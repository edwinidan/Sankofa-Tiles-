import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/tile_data.dart';
import '../../../core/theme/tile_style.dart';
import '../../../core/theme/game_skin.dart';
import '../../../core/theme/game_menu_theme.dart';
import '../../../core/utils/haptic_service.dart';
import '../../../providers/settings_provider.dart';
import '../../../widgets/game_menu_components.dart';

class PreferenceDisc extends StatelessWidget {
  const PreferenceDisc({
    super.key,
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Flexible(
    child: Tooltip(
      message: label,
      child: Semantics(
        toggled: enabled,
        child: GamePressable(
          onTap: onTap,
          child: Container(
            width: 70,
            height: 70,
            padding: const EdgeInsets.all(4),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: GameMenuTheme.goldEdge,
              boxShadow: [
                BoxShadow(color: Color(0xffa35f0c), offset: Offset(0, 2)),
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 5,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: context.skin.border, width: 1.5),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: context.skin.disc,
                  stops: const [0, .16, .84, 1],
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    icon,
                    size: 40,
                    color: const Color(0xfffff8c5),
                    shadows: [
                      Shadow(
                        color: context.skin.ink,
                        offset: const Offset(0, 2),
                        blurRadius: 2,
                      ),
                      Shadow(color: context.skin.ink, blurRadius: 3),
                    ],
                  ),
                  if (!enabled)
                    Transform.rotate(
                      angle: -.78,
                      child: Container(
                        width: 7,
                        height: 54,
                        decoration: BoxDecoration(
                          color: GameMenuTheme.coral,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: const Color(0xffa01c27)),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black38,
                              offset: Offset(-1, 1),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class PlayerProfile extends StatelessWidget {
  const PlayerProfile({super.key, required this.name, required this.onEdit});
  final String name;
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        height: 74,
        width: 74,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: context.skin.surface,
          border: Border.all(color: context.skin.track, width: 5),
          boxShadow: [
            BoxShadow(
              color: context.skin.ink,
              offset: const Offset(0, 3),
              blurRadius: 2,
            ),
          ],
        ),
        child: Icon(
          Icons.person_rounded,
          color: context.skin.tint,
          size: 62,
          shadows: [
            Shadow(
              color: context.skin.panel,
              blurRadius: 3,
              offset: const Offset(0, 2),
            ),
          ],
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Container(
          padding: const EdgeInsets.only(left: 10, right: 2, top: 1, bottom: 2),
          decoration: BoxDecoration(
            color: context.skin.border,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.skin.accent, width: 1.5),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.skin.heading.copyWith(
                    color: GameMenuTheme.cream,
                  ),
                ),
              ),
              Tooltip(
                message: 'Edit player name',
                child: GamePressable(
                  onTap: onEdit,
                  child: SizedBox.square(
                    dimension: 48,
                    child: Center(
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: context.skin.disc,
                          ),
                          border: Border.all(
                            color: context.skin.border,
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: context.skin.ink,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.edit_rounded,
                          color: GameMenuTheme.cream,
                          size: 23,
                          shadows: [
                            Shadow(
                              color: context.skin.ink,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class PlayerNameEditor extends ConsumerStatefulWidget {
  const PlayerNameEditor({super.key});
  @override
  ConsumerState<PlayerNameEditor> createState() => _PlayerNameEditorState();
}

class _PlayerNameEditorState extends ConsumerState<PlayerNameEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: ref.read(playerNameProvider));
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final saved = await ref
          .read(storageServiceProvider)
          .setPlayerName(_name.text.trim());
      if (!mounted) return;
      if (saved) {
        ref.invalidate(playerNameProvider);
        Navigator.of(context).pop();
        return;
      }
    } catch (_) {
      if (!mounted) return;
    }
    setState(() {
      _saving = false;
      _error = 'Could not save your name. Try again.';
    });
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      children: [
        TextFormField(
          controller: _name,
          autofocus: true,
          maxLength: 20,
          style: context.skin.body,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _save(),
          validator: (s) => (s ?? '').trim().isEmpty ? 'Enter a name.' : null,
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            errorText: _error,
            counterStyle: context.skin.caption,
            hintText: 'Player name',
            hintStyle: context.skin.caption,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 10),
        GamePrimaryButton(label: 'Save', onPressed: _saving ? null : _save),
      ],
    ),
  );
}

class QuickPreferences extends ConsumerWidget {
  const QuickPreferences({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final haptics = settings.hapticIntensity != HapticIntensity.off;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        PreferenceDisc(
          label: 'Background Music',
          icon: Icons.music_note_rounded,
          enabled: settings.musicEnabled,
          onTap: () => notifier.setMusicEnabled(!settings.musicEnabled),
        ),
        PreferenceDisc(
          label: 'Sound Effects',
          icon: Icons.volume_up_rounded,
          enabled: settings.soundEnabled,
          onTap: () => notifier.setSoundEnabled(!settings.soundEnabled),
        ),
        PreferenceDisc(
          label: 'Vibration',
          icon: Icons.vibration_rounded,
          enabled: haptics,
          onTap: () => notifier.setHapticIntensity(
            haptics
                ? HapticIntensity.off
                : ref.read(storageServiceProvider).getLastActiveHaptics(),
          ),
        ),
      ],
    );
  }
}

String _hapticLabel(HapticIntensity level) =>
    level.name[0].toUpperCase() + level.name.substring(1);

class _PauseToggle extends StatelessWidget {
  const _PauseToggle({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    const width = 66.0;
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label, style: context.skin.body),
          onTap: () => onChanged(!value),
          trailing: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onHorizontalDragEnd: (details) {
              final next = details.localPosition.dx >= width / 2;
              if (next != value) onChanged(next);
            },
            child: SizedBox(
              width: width,
              height: 48,
              child: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 120),
                child: Image.asset(
                  value
                      ? 'assets/menu/toggle_on.webp'
                      : 'assets/menu/toggle_off.webp',
                  key: ValueKey(value),
                  excludeFromSemantics: true,
                  width: width,
                  height: 32.5,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GamePreferences extends ConsumerWidget {
  const GamePreferences({super.key, this.inGame = false});
  final bool inGame;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(settingsProvider);
    final settings = ref.read(settingsProvider.notifier);
    Widget toggle({
      required String label,
      required bool value,
      required ValueChanged<bool> onChanged,
    }) => inGame
        ? _PauseToggle(label: label, value: value, onChanged: onChanged)
        : GameToggle(label: label, value: value, onChanged: onChanged);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (inGame)
          toggle(
            label: 'Sound Effects',
            value: state.soundEnabled,
            onChanged: settings.setSoundEnabled,
          ),
        toggle(
          label: 'Combo Voice',
          value: state.comboVoiceEnabled,
          onChanged: settings.setComboVoiceEnabled,
        ),
        toggle(
          label: 'Background Music',
          value: state.musicEnabled,
          onChanged: settings.setMusicEnabled,
        ),
        Text(
          'Music Volume  ${(state.musicVolume * 100).round()}%',
          style: context.skin.caption,
        ),
        Slider(
          value: state.musicVolume,
          divisions: 10,
          activeColor: context.skin.accent,
          inactiveColor: context.skin.track,
          onChanged: state.musicEnabled ? settings.setMusicVolume : null,
        ),
        Row(
          children: [
            Flexible(
              child: Text('Haptic Feedback', style: context.skin.caption),
            ),
            Expanded(
              child: Semantics(
                label: 'Haptic Feedback',
                child: Slider(
                  key: const Key('haptic-intensity'),
                  value: state.hapticIntensity.index.toDouble(),
                  max: (HapticIntensity.values.length - 1).toDouble(),
                  divisions: HapticIntensity.values.length - 1,
                  activeColor: context.skin.accent,
                  inactiveColor: context.skin.track,
                  semanticFormatterCallback: (value) =>
                      _hapticLabel(HapticIntensity.values[value.round()]),
                  onChanged: (value) => settings.setHapticIntensity(
                    HapticIntensity.values[value.round()],
                  ),
                ),
              ),
            ),
            // Reserve the widest label so the track stays still during a drag.
            IndexedStack(
              index: state.hapticIntensity.index,
              alignment: Alignment.centerRight,
              children: [
                for (final level in HapticIntensity.values)
                  Text(_hapticLabel(level), style: context.skin.caption),
              ],
            ),
          ],
        ),
        if (!inGame)
          GameToggle(
            label: 'Animated Opening',
            value: state.animatedOpeningEnabled,
            onChanged: settings.setAnimatedOpeningEnabled,
          ),
        toggle(
          label: 'Show Tile Names',
          value: state.showTileNames,
          onChanged: settings.setShowTileNames,
        ),
      ],
    );
  }
}

class GameThemePicker extends ConsumerWidget {
  const GameThemePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(settingsProvider.select((s) => s.skin));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Game Theme'),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final skin in GameSkin.values) ...[
              if (skin != GameSkin.values.first) const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  selected: current == skin,
                  inMutuallyExclusiveGroup: true,
                  child: GamePressable(
                    onTap: () =>
                        ref.read(settingsProvider.notifier).setSkin(skin),
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [skin.accent, skin.panel, skin.border],
                        ),
                        border: Border.all(
                          color: current == skin
                              ? GameMenuTheme.gold
                              : skin.ink,
                          width: current == skin ? 3 : 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: skin.ink,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          children: [
                            Icon(
                              current == skin
                                  ? Icons.check_circle_rounded
                                  : Icons.circle_outlined,
                              size: 19,
                              color: current == skin
                                  ? GameMenuTheme.lightGold
                                  : Colors.white70,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              skin.label,
                              style: GameMenuTheme.badge.copyWith(fontSize: 17),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class TileStylePicker extends ConsumerWidget {
  const TileStylePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(settingsProvider.select((s) => s.tileStyle));
    final sample = kAllTiles.firstWhere((t) => t.id == 'gye_nyame');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Tile Appearance'),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final style in TileStyle.values) ...[
              if (style != TileStyle.values.first) const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  selected: current == style,
                  inMutuallyExclusiveGroup: true,
                  child: GamePressable(
                    onTap: () =>
                        ref.read(settingsProvider.notifier).setTileStyle(style),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 5,
                        horizontal: 4,
                      ),
                      decoration: BoxDecoration(
                        color: current == style
                            ? context.skin.ink
                            : Colors.white70,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: current == style
                              ? GameMenuTheme.gold
                              : context.skin.track,
                          width: 2,
                        ),
                      ),
                      child: Column(
                        children: [
                          Stack(
                            alignment: Alignment.topRight,
                            children: [
                              Center(
                                child: Image.asset(
                                  style.face(sample)!,
                                  width: 39,
                                  height: 52,
                                  excludeFromSemantics: true,
                                ),
                              ),
                              if (current == style)
                                const Icon(
                                  Icons.check_circle_rounded,
                                  size: 16,
                                  color: GameMenuTheme.gold,
                                ),
                            ],
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              style.label,
                              style: context.skin.caption.copyWith(
                                color: current == style
                                    ? Colors.white
                                    : context.skin.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
