import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sankofa_tiles/core/ads/admob_service.dart';
import 'package:sankofa_tiles/providers/admob_provider.dart';
import 'package:sankofa_tiles/core/constants/tile_data.dart';
import 'package:sankofa_tiles/core/constants/level_data.dart';
import 'package:sankofa_tiles/core/theme/tile_style.dart';
import 'package:sankofa_tiles/core/economy/economy_models.dart';
import 'package:sankofa_tiles/core/monetization/monetization_config.dart';
import 'package:sankofa_tiles/core/monetization/monetization_models.dart';
import 'package:sankofa_tiles/core/router/app_router.dart';
import 'package:sankofa_tiles/core/utils/audio_service.dart';
import 'package:sankofa_tiles/core/utils/board_solver.dart';
import 'package:sankofa_tiles/core/utils/haptic_service.dart';
import 'package:sankofa_tiles/features/entry_flow/entry_flow_director.dart';
import 'package:sankofa_tiles/core/utils/storage_service.dart';
import 'package:sankofa_tiles/models/game_launch_config.dart';
import 'package:sankofa_tiles/models/game_state.dart';
import 'package:sankofa_tiles/models/tile_model.dart';
import 'package:sankofa_tiles/providers/game_provider.dart';
import 'package:sankofa_tiles/providers/settings_provider.dart';
import 'package:sankofa_tiles/core/theme/game_skin.dart';
import 'package:sankofa_tiles/screens/game/widgets/board_widget.dart';
import 'package:sankofa_tiles/screens/game/widgets/tile_selection_light.dart';
import 'package:sankofa_tiles/screens/game/widgets/wood_impact.dart';
import 'package:sankofa_tiles/screens/home/home_screen.dart';
import 'package:sankofa_tiles/widgets/game_menu_components.dart';
import 'package:sankofa_tiles/widgets/sankofa_background.dart';

const _previewDir = String.fromEnvironment('HOME_PREVIEW_DIR');
const _previewFont = String.fromEnvironment('HOME_PREVIEW_FONT');
final _capture = GlobalKey();

class _OfflineAds extends AdMobService {
  @override
  Future<bool> initialize() async => false;
}

class _PreviewAudio extends Fake implements AudioService {
  @override
  Future<void> playWin() async {}
  @override
  Future<void> stopSfx() async {}
  @override
  Future<void> startBackgroundMusic() async {}
  @override
  Future<void> stopBackgroundMusic() async {}
  @override
  Future<void> stopGameAudio() async {}
  @override
  Future<void> playTileTap() async {}
  @override
  Future<void> playMatch() async {}
  @override
  Future<void> playStar(int index) async {}
  @override
  Future<void> playShuffle() async {}
}

Future<StorageService> _storage({int completed = 8}) async {
  SharedPreferences.setMockInitialValues({
    'campaign_progress_schema_version': 4,
    'highest_completed_level': completed,
    for (var i = 1; i <= completed; i++) 'completed_$i': true,
    'economy_cowries': 731,
    'tutorial_complete': true,
  });
  final storage = StorageService();
  await storage.init();
  return storage;
}

Future<GoRouter> _mount(
  WidgetTester tester,
  StorageService storage, {
  Size size = const Size(390, 844),
  double textScale = 1,
  bool livePopups = false,
  bool reducedMotion = false,
  EdgeInsets safePadding = const EdgeInsets.only(top: 24, bottom: 20),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final router = livePopups
      ? createAppRouter(storage)
      : GoRouter(
          routes: [
            GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
            for (final path in [
              '/daily-reward',
              '/journey',
              '/tile-preview',
              '/shop',
              '/settings',
              '/tutorial',
              '/level/:levelId',
              '/game/:levelId',
            ])
              GoRoute(
                path: path,
                builder: (_, state) =>
                    Scaffold(body: Text('Destination ${state.uri}')),
              ),
          ],
        );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        if (livePopups) adMobServiceProvider.overrideWithValue(_OfflineAds()),
        if (livePopups) audioServiceProvider.overrideWithValue(_PreviewAudio()),
      ],
      child: RepaintBoundary(
        key: _capture,
        child: Consumer(
          builder: (context, ref, _) => MaterialApp.router(
            themeAnimationDuration: Duration.zero,
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              extensions: [ref.watch(settingsProvider.select((s) => s.skin))],
              useMaterial3: true,
              brightness: livePopups ? Brightness.dark : Brightness.light,
              fontFamily: _previewFont.isEmpty ? null : 'HomePreview',
              // Reproduce the wider inherited button styling that previously
              // made Collection wrap, without requiring network font downloads.
              elevatedButtonTheme: ElevatedButtonThemeData(
                style: ElevatedButton.styleFrom(
                  textStyle: TextStyle(
                    fontFamily: _previewFont.isEmpty ? null : 'HomePreview',
                    fontSize: 16,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ),
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                devicePixelRatio: 2,
                disableAnimations: reducedMotion,
                textScaler: TextScaler.linear(textScale),
                padding: safePadding,
              ),
              child: child!,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Future<void> _savePreview(
  WidgetTester tester,
  String name, {
  bool opening = false,
}) async {
  if (_previewDir.isEmpty) return;
  final context = tester.element(find.byType(Scaffold).last);
  final providers = tester
      .widgetList<Image>(find.byType(Image))
      .map((image) => image.image)
      .toList();
  await tester.runAsync(() async {
    for (final provider in providers) {
      await precacheImage(provider, context);
    }
  });
  if (opening) {
    await tester.pump();
  } else {
    await tester.pumpAndSettle();
  }
  for (final rawImage in find.byType(RawImage).evaluate()) {
    expect(
      (rawImage.renderObject! as RenderImage).image,
      isNotNull,
      reason: 'All Home artwork must be decoded before capture',
    );
  }
  final boundary =
      _capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = await Directory(_previewDir).create(recursive: true);
    await File(
      '${dir.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    if (_previewFont.isNotEmpty) {
      final font = FontLoader('HomePreview')
        ..addFont(File(_previewFont).readAsBytes().then(ByteData.sublistView));
      await font.load();
    }
  });

  Future<void> tapIcon(WidgetTester tester, String label) async {
    await tester.tap(find.byTooltip(label));
    await tester.pumpAndSettle();
  }

  for (final style in [TileStyle.jade, TileStyle.ivory]) {
    final folder = style.directory!;
    test('${style.label} covers the full collection and every level', () {
      final ids = kAllTiles.map((tile) => tile.id).toSet();
      expect(ids, unorderedEquals(kTileIds));
      for (final level in kLevels) {
        expect(ids, containsAll(level.tileIds));
      }
      for (final tile in kAllTiles) {
        final path = style.face(tile)!;
        expect(path, endsWith('$folder/${tile.id}.png'));
        expect(File(path).lengthSync(), greaterThan(0), reason: path);
      }
      expect(File(style.back).lengthSync(), greaterThan(0));
    });

    testWidgets('${style.label} persists and can change during play', (
      tester,
    ) async {
      final storage = await _storage(completed: 40);
      await _mount(tester, storage, livePopups: true);
      await tapIcon(tester, 'Settings');
      await _tapText(tester, style.label);
      await _savePreview(tester, '${style.name}-settings');
      final restored = SettingsNotifier(storage);
      expect(restored.state.tileStyle, style);
      restored.dispose();
      await tapIcon(tester, 'Close settings');
      await _tapText(tester, 'Level 41');
      final board = tester.element(find.byType(BoardWidget));
      final providers = ProviderScope.containerOf(board, listen: false);
      final tiles = providers.read(gameProvider).tiles;
      final styledTiles = find.descendant(
        of: find.byType(BoardWidget),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName.contains('/$folder/'),
        ),
      );
      expect(styledTiles, findsWidgets);
      await _savePreview(tester, '${style.name}-level-41');
      await tapIcon(tester, 'Settings');
      await _tapText(tester, 'Classic Wood');
      await tapIcon(tester, 'Close');
      expect(styledTiles, findsNothing);
      expect(providers.read(gameProvider).tiles, same(tiles));
      expect(storage.getTileStyle(), 'wood');
      await tapIcon(tester, 'Back');
      await _tapText(tester, 'Leave');
    });
  }
  testWidgets(
    'Game Theme updates open settings and the active board and persists',
    (tester) async {
      final storage = await _storage();
      await _mount(tester, storage, livePopups: true);
      await tapIcon(tester, 'Settings');
      GameSkin active() => tester.element(find.text('Game Theme')).skin;
      expect(active(), GameSkin.green);
      await _savePreview(tester, 'green-home-settings');
      await _tapText(tester, 'Blue');
      expect(active(), GameSkin.blue);
      expect(storage.getGameSkin(), 'blue');
      final restored = SettingsNotifier(storage);
      expect(restored.state.skin, GameSkin.blue);
      restored.dispose();
      await tapIcon(tester, 'Close settings');
      await _savePreview(tester, 'blue-home');
      await _tapText(tester, 'Level 9');
      final board = tester.element(find.byType(BoardWidget));
      final providers = ProviderScope.containerOf(board, listen: false);
      final tiles = providers.read(gameProvider).tiles;
      expect(tiles, isNotEmpty);
      expect(board.skin, GameSkin.blue);
      await _savePreview(tester, 'blue-game');
      await tapIcon(tester, 'Settings');
      await _savePreview(tester, 'blue-settings');
      await _tapText(tester, 'Green');
      expect(active(), GameSkin.green);
      await _savePreview(tester, 'green-settings');
      await tapIcon(tester, 'Close');
      expect(tester.element(find.byType(BoardWidget)), same(board));
      expect(board.skin, GameSkin.green);
      expect(providers.read(gameProvider).tiles, same(tiles));
      await _savePreview(tester, 'green-game');
      expect(storage.getGameSkin(), 'green');
      await tapIcon(tester, 'Back');
      await _tapText(tester, 'Leave');
      await _savePreview(tester, 'green-home');
    },
  );

  for (final inset in [0.0, 34.0]) {
    testWidgets('Gameplay felt fills the bottom with a $inset inset', (
      tester,
    ) async {
      await _mount(
        tester,
        await _storage(),
        livePopups: true,
        safePadding: EdgeInsets.only(top: 24, bottom: inset),
      );
      await _tapText(tester, 'Level 9');
      expect(tester.getRect(find.byType(GameFelt)).bottom, 844);
      expect(
        tester.getRect(find.byTooltip('Pause')).bottom,
        844 - (inset == 0 ? 4 : inset),
      );
      await tapIcon(tester, 'Back');
      await _tapText(tester, 'Leave');
    });
  }

  for (final reduced in [false, true]) {
    testWidgets('Tile lift and rapid matches with reduced motion $reduced', (
      tester,
    ) async {
      final storage = await _storage();
      await _mount(tester, storage, livePopups: true, reducedMotion: reduced);
      await _tapText(tester, 'Level 9');
      final providers = ProviderScope.containerOf(
        tester.element(find.byType(BoardWidget)),
        listen: false,
      );
      GameState state() => providers.read(gameProvider);
      TilePair pair() =>
          BoardSolver.findAvailableMatchingPairs(state().tiles).first;
      Future<void> tap(TileModel tile) async {
        await tester.tapAt(tester.getCenter(find.byKey(ValueKey(tile.uid))));
        await tester.pump();
      }

      final first = pair();
      final resting = tester.getCenter(find.byKey(ValueKey(first.first.uid)));
      await tap(first.first);
      await tester.pump(const Duration(milliseconds: 180));
      expect(find.byType(TileSelectionLight), findsOneWidget);
      final lifted = tester.getCenter(find.byType(TileSelectionLight));
      expect(lifted.dy, reduced ? resting.dy : lessThan(resting.dy));
      expect(state().selectedTileUid, first.first.uid);
      await tap(first.second);
      expect(find.byType(TileSelectionLight), findsNothing);
      await tester.pump(const Duration(milliseconds: 330));
      expect(find.byType(WoodImpact), reduced ? findsNothing : findsOneWidget);
      final next = pair();
      await tap(next.first);
      expect(state().selectedTileUid, next.first.uid);
      await tap(next.second);
      expect(state().pendingMatchAnimations, hasLength(2));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 600));
      expect(state().pendingMatchAnimations, isEmpty);
      expect(find.byType(WoodImpact), findsNothing);
      await tapIcon(tester, 'Back');
      await _tapText(tester, 'Leave');
    });
  }

  testWidgets('Phase 5 pause, restart, settings and saved exit', (
    tester,
  ) async {
    final storage = await _storage();
    await storage.setSoundEnabled(false);
    await storage.setMusicEnabled(false);
    await storage.setBooster(BoosterType.hint, 3);
    await storage.setBooster(BoosterType.shuffle, 2);
    await _mount(tester, storage, livePopups: true);
    await _tapText(tester, 'Level 9');
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BoardWidget)),
    );
    final game = container.read(gameProvider.notifier);
    GameState state() => container.read(gameProvider);
    final pair = BoardSolver.findAvailableMatchingPairs(state().tiles).first;
    game.selectTile(pair.first.uid);
    game.selectTile(pair.second.uid);
    await tester.pumpAndSettle();
    expect(state().canUndo, isTrue);
    final score = state().score;
    expect(score, greaterThan(0));
    await tester.pumpAndSettle();
    final board = state().tiles;
    final bounds = tester.getRect(find.byType(BoardWidget));
    await _savePreview(tester, 'game');
    await _tapText(tester, 'Pause');
    final time = state().secondsElapsed;
    await tester.pump(const Duration(seconds: 2));
    expect(state().secondsElapsed, time);
    await _savePreview(tester, 'paused');
    await _tapText(tester, 'Restart Level');
    await _savePreview(tester, 'restart');
    await _tapText(tester, 'Cancel');
    expect(state().status, GameStatus.paused);
    await tester.tap(find.text('Resume').hitTestable());
    await tester.pumpAndSettle();
    expect(state().status, GameStatus.playing);
    expect(state().tiles, same(board));
    expect(tester.getRect(find.byType(BoardWidget)), bounds);
    await tapIcon(tester, 'Settings');
    await _savePreview(tester, 'settings');
    await tapIcon(tester, 'Close');
    await tapIcon(tester, 'Back');
    for (final label in ['Stay', 'Leave']) {
      final button = tester.widget<GamePrimaryButton>(
        find.widgetWithText(GamePrimaryButton, label),
      );
      expect(button.showGoldRim, isFalse);
    }
    await _savePreview(tester, 'quit');
    await _tapText(tester, 'Stay');
    expect(state().score, score);
    expect(state().moves, 1);
    await tapIcon(tester, 'Back');
    await _tapText(tester, 'Leave');
    expect(storage.getActiveGame()!.toGameState().score, score);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('Phase 5 compact recovery, Open Path, shuffle and retry', (
    tester,
  ) async {
    final storage = await _storage();
    await storage.setSoundEnabled(false);
    await storage.setMusicEnabled(false);
    await storage.setBooster(BoosterType.shuffle, 2);
    await storage.setBooster(BoosterType.openPath, 1);
    await _mount(
      tester,
      storage,
      livePopups: true,
      size: const Size(320, 568),
      reducedMotion: true,
      textScale: 1.4,
    );
    await _tapText(tester, 'Level 9');
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BoardWidget)),
    );
    final game = container.read(gameProvider.notifier);
    GameState state() => container.read(gameProvider);
    await _savePreview(tester, 'compact');
    final pairs = state().remainingPairs;
    game.replaceStateForTesting(state().copyWith(recoveryNeeded: true));
    await tester.pumpAndSettle();
    await _savePreview(tester, 'recovery');
    await _tapText(tester, 'Open Path (1)');
    expect(state().remainingPairs, pairs - 1);
    expect(storage.getBooster(BoosterType.openPath), 0);
    game.replaceStateForTesting(state().copyWith(recoveryNeeded: true));
    await tester.pumpAndSettle();
    await _tapText(tester, 'Shuffle (2)');
    expect(state().recoveryNeeded, isFalse);
    expect(storage.getBooster(BoosterType.shuffle), 1);
    await _tapText(tester, 'Pause');
    await _tapText(tester, 'Restart Level');
    await _tapText(tester, 'Restart');
    expect(state().score, 0);
    expect(state().remainingPairs, pairs);
    game.replaceStateForTesting(
      state().copyWith(status: GameStatus.loadFailed),
    );
    await tester.pumpAndSettle();
    await _savePreview(tester, 'unavailable');
    await _tapText(tester, 'Try Again');
    expect(state().status, GameStatus.playing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Phase 4 journey picker and collection entry points', (
    tester,
  ) async {
    final storage = await _storage();
    for (var i = 1; i <= 8; i++) {
      await storage.saveLevelResult(i, 2000, 3 - i % 3);
    }
    await _mount(tester, storage, livePopups: true);
    await _tapText(tester, 'Journey');
    await _savePreview(tester, 'journey');
    expect(find.text('8/20 complete'), findsOneWidget);
    await _tapText(tester, 'Chapter 1');
    await _tapText(tester, '2. Aburi to Axim');
    expect(find.text('Chapter 2'), findsOneWidget);
    await tapIcon(tester, 'Previous chapter');
    expect(find.text('Chapter 1'), findsOneWidget);
    await tapIcon(tester, 'Back from Ghana Journey');
    await _tapText(tester, 'Collection');
    await _savePreview(tester, 'collection');
    await _tapText(tester, 'Heritage');
    expect(find.text('Undiscovered Portrait'), findsOneWidget);
    expect(find.text('Clear Level 21 to unlock'), findsOneWidget);
    await _savePreview(tester, 'locked');
    await _tapText(tester, 'Adinkra');
    expect(find.text('Gye Nyame'), findsOneWidget);
    await tapIcon(tester, 'Back from Tile Collection');
    await tapIcon(tester, 'Settings');
    await _tapText(tester, 'Adinkra Collection');
    expect(find.text('Tile Collection'), findsOneWidget);
    await tapIcon(tester, 'Back from Tile Collection');
    await tapIcon(tester, 'Close settings');
    await tapIcon(tester, 'Journey progress');
    await _tapText(tester, 'View Collection');
    expect(find.text('Tile Collection'), findsOneWidget);
    await tapIcon(tester, 'Back from Tile Collection');
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('Phase 4 unlocked Heritage portrait and compact navigation', (
    tester,
  ) async {
    final storage = await _storage(completed: 21);
    await storage.unlockCollectionId('kwame_nkrumah');
    await _mount(
      tester,
      storage,
      livePopups: true,
      size: const Size(320, 568),
      textScale: 1.4,
      reducedMotion: true,
    );
    await _tapText(tester, 'Journey');
    expect(find.text('Chapter 2'), findsOneWidget);
    await tester.ensureVisible(find.text('CONTINUE LEVEL 22'));
    await tester.pumpAndSettle();
    await tapIcon(tester, 'Back from Ghana Journey');
    await _tapText(tester, 'Collection');
    await tester.tap(find.text('Heritage'));
    await tester.pumpAndSettle();
    expect(find.text('Kwame Nkrumah'), findsOneWidget);
    await _savePreview(tester, 'heritage');
    await tapIcon(tester, 'Back from Tile Collection');
  });

  testWidgets('Popup shop shows inventory and applies a bundle once', (
    tester,
  ) async {
    final storage = await _storage();
    await _mount(tester, storage, livePopups: true);
    await tapIcon(tester, 'Shop');
    await _savePreview(tester, 'shop');
    await _tapText(tester, 'Boosters');
    await _savePreview(tester, 'boosters');
    expect(find.text('Mixed Booster Pack'), findsOneWidget);
    await _tapText(tester, 'Cowries');
    await _savePreview(tester, 'cowries');
    expect(find.text('900'), findsOneWidget);
    await _tapText(tester, 'Featured');
    final hints = storage.getBooster(BoosterType.hint);
    final buy = find.text('Buy (Sandbox)');
    await tester.ensureVisible(buy);
    await tester.pumpAndSettle();
    await tester.tap(buy);
    await tester.tap(buy);
    await tester.pumpAndSettle();
    expect(storage.getCowries(), 1031);
    expect(storage.getBooster(BoosterType.hint), hints + 5);
    expect(find.text('Owned'), findsOneWidget);
    expect(find.text('Remove Ads active'), findsOneWidget);
    await _tapText(tester, 'Cosmetics');
    expect(find.text('Owned'), findsOneWidget);
    await tapIcon(tester, 'Close shop');
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('Popup shop restores only permanent unlocks on compact screens', (
    tester,
  ) async {
    final storage = await _storage();
    await storage.recordMonetizationPurchase(ProductIds.starterPack);
    await _mount(
      tester,
      storage,
      livePopups: true,
      size: const Size(320, 568),
      textScale: 1.4,
      reducedMotion: true,
    );
    await tapIcon(tester, 'Shop');
    await _tapText(tester, 'Restore Purchases');
    expect(
      storage.hasMonetizationEntitlement(MonetizationEntitlements.removeAds),
      isTrue,
    );
    expect(storage.getCowries(), 731);
    await tapIcon(tester, 'Close shop');
  });

  testWidgets('Popup settings saves player name, sound and haptics over Home', (
    tester,
  ) async {
    final storage = await _storage();
    await storage.setHapticIntensity(HapticIntensity.low);
    await _mount(tester, storage, livePopups: true);
    await tapIcon(tester, 'Settings');
    expect(find.byType(HomeScreen), findsOneWidget);
    await _savePreview(tester, 'settings');
    await tapIcon(tester, 'Background Music');
    await tapIcon(tester, 'Sound Effects');
    await tapIcon(tester, 'Vibration');
    expect(storage.isMusicEnabled(), isFalse);
    expect(storage.isSoundEnabled(), isFalse);
    expect(storage.getHapticIntensity(), HapticIntensity.off);
    await tapIcon(tester, 'Vibration');
    expect(storage.getHapticIntensity(), HapticIntensity.low);
    await tapIcon(tester, 'Edit player name');
    await tester.enterText(find.byType(TextFormField), ' Ama ');
    await _tapText(tester, 'Save');
    expect(storage.getPlayerName(), 'Ama');
    expect(find.text('Ama'), findsOneWidget);
    await _savePreview(tester, 'settings-muted');
    await tapIcon(tester, 'Background Music');
    await _tapText(tester, 'Game preferences');
    expect(find.byType(Slider), findsOneWidget);
    await _savePreview(tester, 'preferences');
    await tapIcon(tester, 'Close preferences');
    await tapIcon(tester, 'Close settings');
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Game preferences'), findsNothing);
  });

  testWidgets(
    'Popup daily rewards grants once and highlights the claimed day',
    (tester) async {
      final storage = await _storage();
      await _mount(tester, storage, livePopups: true);
      await _tapText(tester, 'Daily');
      expect(find.byType(HomeScreen), findsOneWidget);
      for (var day = 1; day <= 7; day++) {
        expect(find.text('Day $day'), findsOneWidget);
      }
      await _savePreview(tester, 'daily');
      await tester.tap(find.text('Claim'));
      await tester.tap(find.text('Claim'));
      await tester.pumpAndSettle();
      expect(storage.getCowries(), 771);
      expect(storage.getDailyRewardDay(), 2);
      expect(find.text('Claimed today'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Day 1, .*today, claimed')),
        findsOneWidget,
      );
      await _savePreview(tester, 'claimed');
      await tapIcon(tester, 'Close daily rewards');
      await _tapText(tester, 'Daily');
      expect(find.text('Claim'), findsNothing);
      expect(find.text('Claimed today'), findsOneWidget);
      await tester.tapAt(const Offset(8, 100));
      await tester.pumpAndSettle();
      expect(find.text('Daily Rewards'), findsNothing);
    },
  );

  testWidgets(
    'Popup compact layouts scroll and retain Day 7 after the cycle rolls over',
    (tester) async {
      final storage = await _storage();
      await storage.setDailyRewardDay(7);
      await _mount(
        tester,
        storage,
        livePopups: true,
        size: const Size(320, 568),
        textScale: 1.4,
        reducedMotion: true,
      );
      await tapIcon(tester, 'Settings');
      await tester.ensureVisible(find.text('Privacy Policy'));
      await tester.pumpAndSettle();
      await tapIcon(tester, 'Close settings');
      await _tapText(tester, 'Daily');
      await _tapText(tester, 'Claim');
      expect(storage.getCowries(), 851);
      expect(storage.getBooster(BoosterType.openPath), 1);
      expect(storage.getDailyRewardDay(), 1);
      expect(
        find.bySemanticsLabel(RegExp('Day 7, .*today, claimed')),
        findsOneWidget,
      );
      await tapIcon(tester, 'Close daily rewards');
    },
  );

  testWidgets('Arch frame expands into the home scene', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final storage = await _storage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageServiceProvider.overrideWithValue(storage)],
        child: RepaintBoundary(
          key: _capture,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: EntryFlowDirector(
              storage: storage,
              child: const HomeScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1500));
    final frame = find.descendant(
      of: find.byKey(const ValueKey('arch-frame')),
      matching: find.byType(ClipOval),
    );
    expect(tester.getSize(frame).width, lessThan(390));
    await _savePreview(tester, 'opening', opening: true);
    await tester.pump(const Duration(milliseconds: 840));
    await _savePreview(tester, 'zoom', opening: true);
    await tester.pump(const Duration(milliseconds: 160));
    expect(tester.getSize(frame).width, greaterThan(390));
    await tester.pumpAndSettle();
    expect(frame, findsNothing);
    expect(find.text('Level 9').hitTestable(), findsOneWidget);
  });

  for (final reduced in [false, true]) {
    testWidgets('Shortcut idle lift respects reduced motion ($reduced)', (
      tester,
    ) async {
      await _mount(tester, await _storage(), reducedMotion: reduced);
      final chest = find.image(const AssetImage('assets/menu/daily.webp'));
      final start = tester.getCenter(chest);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 460));
      final dy = tester.getCenter(chest).dy - start.dy;
      expect(dy, closeTo(reduced ? 0 : -3.5, .1));
      await tester.pumpAndSettle();
      expect(tester.getCenter(chest).dy, closeTo(start.dy, .1));
    });
  }

  testWidgets('Level press moves down and cancels without launching', (
    tester,
  ) async {
    final router = await _mount(tester, await _storage());
    final text = find.text('Level 9');
    final start = tester.getCenter(text);
    final press = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.getCenter(text).dy, greaterThan(start.dy + 2));
    await press.cancel();
    await tester.pumpAndSettle();
    expect(tester.getCenter(text).dy, closeTo(start.dy, .1));
    expect(router.routeInformationProvider.value.uri.path, '/');
  });

  testWidgets('Collection displays three gameplay tiles', (tester) async {
    await _mount(tester, await _storage());
    final collection = find.ancestor(
      of: find.text('Collection'),
      matching: find.byType(GameShortcut),
    );
    for (final id in ['gye_nyame', 'sankofa2', 'dwennimmen']) {
      final path = kAllTiles.firstWhere((tile) => tile.id == id).assetPath!;
      expect(
        find.descendant(of: collection, matching: find.image(AssetImage(path))),
        findsOneWidget,
      );
    }
  });

  for (final scenario in const [
    ('compact', Size(320, 568), 1.0),
    ('standard', Size(390, 844), 1.0),
    ('tall', Size(430, 932), 1.0),
    ('notched', Size(393, 852), 1.0),
    ('large-text', Size(320, 568), 2.0),
  ]) {
    testWidgets('Home renders ${scenario.$1} with reachable navigation', (
      tester,
    ) async {
      final insets = scenario.$1 == 'notched'
          ? const EdgeInsets.only(top: 59, bottom: 34)
          : const EdgeInsets.only(top: 24, bottom: 20);
      await _mount(
        tester,
        await _storage(),
        size: scenario.$2,
        textScale: scenario.$3,
        safePadding: insets,
      );
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Level 9'), findsOneWidget);
      if (const bool.fromEnvironment('HOME_MEASUREMENTS')) {
        final primary = tester.getSize(
          find.byKey(const ValueKey('home-continue')),
        );
        final navigation = tester
            .widgetList<GameShortcut>(find.byType(GameShortcut))
            .map(
              (button) =>
                  '${button.label}:${tester.getSize(find.byWidget(button))}',
            )
            .join(', ');
        debugPrint(
          'HOME_METRICS ${scenario.$1}: primary=$primary; navigation=$navigation; wallet=${tester.getSize(find.byType(GameCurrencyDisplay))}; iconTarget=${tester.getSize(find.byTooltip('Settings'))}',
        );
      }
      expect(tester.takeException(), isNull);
      final navigationButtons = find.byType(GameShortcut);
      final navigationSizes = tester
          .widgetList<GameShortcut>(navigationButtons)
          .map((button) => tester.getSize(find.byWidget(button)))
          .toList();
      expect(navigationSizes.map((size) => size.height).toSet(), hasLength(1));
      expect(
        navigationSizes.every((size) => size.height >= 48 && size.width >= 48),
        isTrue,
      );
      for (final label in ['Journey progress', 'Shop', 'Settings']) {
        final bounds = tester.getRect(find.byTooltip(label));
        expect(bounds.top, greaterThanOrEqualTo(insets.top));
        expect(bounds.bottom, lessThanOrEqualTo(insets.top + 64));
        expect(bounds.size.shortestSide, greaterThanOrEqualTo(48));
      }
      final actionBounds = tester.getRect(
        find.byKey(const ValueKey('home-continue')),
      );
      expect(actionBounds.height, greaterThanOrEqualTo(48));
      for (final button in tester.widgetList<GameShortcut>(navigationButtons)) {
        expect(
          tester.getRect(find.byWidget(button)).bottom,
          lessThan(actionBounds.top),
        );
      }
      for (final label in ['Daily', 'Journey', 'Collection']) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(label),
        );
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: label.length),
        );
        expect(
          boxes.map((box) => box.top).toSet(),
          hasLength(1),
          reason: '$label must stay on one line',
        );
        expect(
          boxes.last.right,
          lessThanOrEqualTo(paragraph.size.width + .5),
          reason: '$label must fit without clipping',
        );
      }
      await _savePreview(tester, scenario.$1);
      await tester.ensureVisible(find.text('Collection'));
      await tester.pumpAndSettle();
      expect(find.text('Collection').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('large Cowries balance remains readable on compact Home', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final storage = await _storage();
    await storage.setCowries(987654321);
    await _mount(tester, storage, size: const Size(320, 568));
    expect(find.text('987654321'), findsOneWidget);
    expect(find.bySemanticsLabel('987654321 Cowries'), findsOneWidget);
    final paragraph = tester.renderObject<RenderParagraph>(
      find.text('987654321'),
    );
    final boxes = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: 9),
    );
    expect(
      boxes.every((box) => box.right <= paragraph.size.width + .1),
      isTrue,
    );
    await _savePreview(tester, 'large-balance');
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('Continue opens the actual next board without changing saves', (
    tester,
  ) async {
    final storage = await _storage();
    await _mount(tester, storage);
    await _tapText(tester, 'Level 9');
    expect(find.text('Destination /game/9'), findsOneWidget);
    expect(storage.getHighestCompletedLevel(), 8);
    expect(storage.getCowries(), 731);
  });

  testWidgets(
    'Resume preserves the saved board and sends the resume launch flag',
    (tester) async {
      final storage = await _storage();
      await storage.saveActiveGame(
        GameState.initial().copyWith(
          levelId: 7,
          status: GameStatus.playing,
          score: 450,
          tiles: [
            TileModel(def: kAllTiles.first, row: 0, col: 0),
            TileModel(def: kAllTiles.first, row: 0, col: 4),
          ],
        ),
      );
      await _mount(tester, storage);
      expect(find.text('Level 7'), findsOneWidget);
      expect(find.textContaining('tiles remaining'), findsNothing);
      expect(find.text('Start another level'), findsNothing);
      await _savePreview(tester, 'resume');
      await _tapText(tester, 'Level 7');
      expect(find.text('Destination /game/7'), findsOneWidget);
      final config =
          GoRouterState.of(
                tester.element(find.text('Destination /game/7')),
              ).extra
              as GameLaunchConfig;
      expect(config.resumeSavedGame, isTrue);
      expect(config.levelId, 7);
      expect(storage.getActiveGame()!.score, 450);
    },
  );

  testWidgets('Completed campaign does not advertise an unimplemented level', (
    tester,
  ) async {
    final router = await _mount(tester, await _storage(completed: 380));
    expect(find.text('JOURNEY COMPLETE'), findsOneWidget);
    expect(find.text('Level 381'), findsNothing);
    await _tapText(tester, 'JOURNEY COMPLETE');
    expect(router.routeInformationProvider.value.uri.path, '/');
    expect(find.text('All Current Levels Completed'), findsOneWidget);
  });

  for (final destination in const [
    ('Daily', '/daily-reward', false),
    ('Journey', '/journey', false),
    ('Collection', '/tile-preview', false),
    ('Shop', '/shop', true),
    ('Settings', '/settings', true),
  ]) {
    testWidgets('${destination.$1} retains its real route', (tester) async {
      await _mount(tester, await _storage());
      if (destination.$3) {
        await tester.tap(find.byTooltip(destination.$1));
        await tester.pumpAndSettle();
      } else {
        await _tapText(tester, destination.$1);
      }
      expect(find.text('Destination ${destination.$2}'), findsOneWidget);
    });
  }

  testWidgets(
    'Progress dialog retains chapter, boosters and next symbol access',
    (tester) async {
      await _mount(tester, await _storage());
      await tester.tap(find.byTooltip('Journey progress'));
      await tester.pumpAndSettle();
      expect(find.text('Kokrobite to Ada Foah'), findsOneWidget);
      expect(find.textContaining('Levels 8/380'), findsOneWidget);
      expect(find.textContaining('Hints '), findsOneWidget);
      expect(find.text('View Collection'), findsOneWidget);
      await _savePreview(tester, 'progress');
      await tester.tap(find.byTooltip('Close progress'));
      await tester.pumpAndSettle();
      expect(find.text('Level 9'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Progress remains scrollable and opens Collection with large text',
    (tester) async {
      await _mount(
        tester,
        await _storage(),
        size: const Size(320, 568),
        textScale: 2,
      );
      await tester.tap(find.byTooltip('Journey progress'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('View Collection'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close progress').hitTestable(), findsOneWidget);
      await tester.tap(find.text('View Collection'));
      await tester.pumpAndSettle();
      expect(find.text('Destination /tile-preview'), findsOneWidget);
      expect(find.text('Journey Progress'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('New players keep tutorial replay access', (tester) async {
    await _mount(tester, await _storage(completed: 0));
    expect(find.text('Level 1'), findsOneWidget);
    await _tapText(tester, 'HOW TO PLAY');
    expect(find.text('Destination /tutorial?replay=1'), findsOneWidget);
  });
}
