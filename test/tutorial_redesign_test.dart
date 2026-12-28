import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sankofa_tiles/core/utils/audio_service.dart';
import 'package:sankofa_tiles/screens/game/widgets/tile_tray.dart';
import 'package:sankofa_tiles/core/utils/storage_service.dart';
import 'package:sankofa_tiles/providers/game_provider.dart';
import 'package:sankofa_tiles/providers/settings_provider.dart';
import 'package:sankofa_tiles/screens/game/widgets/tile_widget.dart';
import 'package:sankofa_tiles/screens/game/widgets/tile_selection_light.dart';
import 'package:sankofa_tiles/screens/tutorial/tutorial_controller.dart';
import 'package:sankofa_tiles/screens/tutorial/tutorial_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  kRunningTests = true;

  test('four stacked pairs clear in eight taps', () {
    final c = TutorialController();
    expect(c.game.tiles, hasLength(8));
    expect(c.game.tiles.where((t) => t.layer == 1).map((t) => t.col), [1, 3]);
    final bottom = c.game.tiles.where((t) => t.layer == 0);
    for (final row in [0, 2]) {
      expect(
        bottom.where((t) => t.row == row).map((t) => t.col),
        unorderedEquals([0, 2, 4]),
      );
    }
    expect(bottom.any(c.isFree), isFalse);
    expect(c.collect('bottom-a'), isFalse);
    for (final id in _guided) {
      if (id == 'bottom-a') expect(bottom.where(c.isFree), hasLength(4));
      expect(c.target!.uid, id);
      expect(c.collect(id), isTrue);
      expect(c.game.tray, hasLength(c.game.moves % 2));
    }
    expect(c.target, isNull);
    expect(c.cleared, isTrue);
  });

  testWidgets('only the guided tile lifts with the hand and no selection glow', (
    tester,
  ) async {
    await tester.pumpWidget(_tutorialApp(await _storage()));
    expect(find.byType(TileSelectionLight), findsNothing);
    await tester.pumpAndSettle();
    for (final uid in _guided) {
      final board = find.byType(TutorialBoard);
      final faces = tester.widgetList<TileWidget>(
        find.descendant(of: board, matching: find.byType(TileWidget)),
      );
      expect(faces.last.tile.uid, uid);
      expect(faces.where((face) => face.isHinted).single.tile.uid, uid);
      expect(find.byType(TileSelectionLight), findsNothing);
      expect(find.byKey(const ValueKey('tile-selection-outline')), findsNothing);
      final tile = find.byKey(ValueKey(uid));
      expect(
        find.descendant(of: tile, matching: find.byType(TutorialPointer)),
        findsOneWidget,
      );
      expect(
        tester
            .widget<AnimatedSlide>(
              find.descendant(of: tile, matching: find.byType(AnimatedSlide)),
            )
            .offset
            .dy,
        isNegative,
      );
      expect(
        tester
            .widget<AnimatedScale>(
              find.descendant(of: tile, matching: find.byType(AnimatedScale)),
            )
            .scale,
        greaterThan(1),
      );
      await tester.tap(tile);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the hand follows the repeating lift until a tap', (tester) async {
    kRunningTests = false;
    addTearDown(() => kRunningTests = true);
    await tester.pumpWidget(_tutorialApp(await _storage()));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    final hand = find.byType(TutorialPointer);
    final start = tester.getRect(hand);
    await tester.pump(const Duration(milliseconds: 350));
    final peak = tester.getRect(hand);
    expect(peak.center.dy, lessThan(start.center.dy));
    expect(peak.width, greaterThan(start.width));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.getRect(hand).center.dy, greaterThan(peak.center.dy));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.getRect(hand).center.dy, closeTo(peak.center.dy, .1));
    await tester.tapAt(tester.getCenter(hand));
    await tester.pump();
    expect(find.byType(TrayStrike), findsOneWidget);
    expect(hand, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('top pair overlaps the lower row and flies into the tray', (
    tester,
  ) async {
    await tester.pumpWidget(_tutorialApp(await _storage()));
    await tester.pumpAndSettle();
    expect(
      tester
          .getRect(find.byKey(const ValueKey('top-a')))
          .overlaps(tester.getRect(find.byKey(const ValueKey('bottom-a')))),
      isTrue,
    );
    await tester.tap(find.byKey(const ValueKey('top-a')));
    await tester.pump();
    expect(find.byType(TrayStrike), findsOneWidget);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TileTray>(find.byType(TileTray)).game.tray.single.uid,
      'top-a',
    );
  });

  for (final skip in [false, true]) {
    testWidgets('How to Play returns to the caller on skip = $skip', (
      tester,
    ) async {
      final storage = await _storage();
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => const Scaffold(body: Text('Paused game')),
          ),
          GoRoute(
            path: '/tutorial',
            builder: (_, __) => const TutorialScreen(replay: true),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            audioServiceProvider.overrideWithValue(
              AudioService(sound: false, music: false),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      router.push('/tutorial');
      await tester.pumpAndSettle();
      if (!skip) await _play(tester);
      await tester.tap(find.text(skip ? 'Skip' : 'DONE'));
      await tester.pumpAndSettle();
      expect(find.text('Paused game'), findsOneWidget);
      expect(storage.isTutorialComplete(), isFalse);
    });
  }

  testWidgets('tutorial is full screen with focused instruction and pointer', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          audioServiceProvider.overrideWithValue(
            AudioService(sound: false, music: false),
          ),
        ],
        child: const MaterialApp(home: TutorialScreen()),
      ),
    );
    await tester.pump();

    expect(
      find.text(
        'Match the top tiles to unlock the tiles below.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(find.text('Skip'), findsOneWidget);
    expect(find.byType(TutorialBoard), findsOneWidget);
    expect(find.byType(TutorialPointer), findsOneWidget);
    expect(find.text('Interactive Tutorial'), findsNothing);
    expect(find.text('Level 0.5'), findsNothing);
    expect(find.text('Free tile'), findsNothing);
  });

  testWidgets('reduced motion keeps the tutorial and target usable', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          audioServiceProvider.overrideWithValue(
            AudioService(sound: false, music: false),
          ),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: TutorialScreen(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(TutorialPointer), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('top-a')));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('top-b')),
        matching: find.byType(TutorialPointer),
      ),
      findsOneWidget,
    );
  });

  for (final viewport in const <({String name, Size size})>[
    (name: 'small phone', size: Size(320, 568)),
    (name: 'standard phone', size: Size(390, 844)),
    (name: 'tall phone', size: Size(430, 932)),
    (name: 'tablet', size: Size(768, 1024)),
  ]) {
    testWidgets('tutorial has no overflow on ${viewport.name}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = viewport.size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final storage = await _storage();

      await tester.pumpWidget(_tutorialApp(storage));
      await tester.pump();

      expect(find.byType(TutorialBoard), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('tutorial supports increased text scale on a small phone', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final storage = await _storage();

    await tester.pumpWidget(
      _tutorialApp(
        storage,
        mediaQuery: const MediaQueryData(
          size: Size(320, 568),
          textScaler: TextScaler.linear(1.6),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.text(
        'Match the top tiles to unlock the tiles below.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(find.text('Skip'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('completion persists once and Play Level 1 routes correctly', (
    tester,
  ) async {
    final storage = await _storage();
    final router = GoRouter(
      initialLocation: '/tutorial',
      routes: [
        GoRoute(path: '/tutorial', builder: (_, __) => const TutorialScreen()),
        GoRoute(
          path: '/game/1',
          builder: (_, __) => const Scaffold(body: Text('Level 1 game board')),
        ),
        GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: Text('Home destination')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          audioServiceProvider.overrideWithValue(
            AudioService(sound: false, music: false),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();

    await tester.pumpAndSettle();
    await _play(tester);

    expect(find.text('Tutorial Complete'), findsOneWidget);
    expect(find.text('PLAY LEVEL 1'), findsOneWidget);
    expect(find.text('Pairs matched'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('Points'), findsOneWidget);
    expect(find.text('475'), findsOneWidget);
    expect(
      find.image(const AssetImage('assets/images/level_complete_star.png')),
      findsNWidgets(2),
    );
    expect(
      find.image(const AssetImage('assets/menu/wooden_medallion.png')),
      findsNothing,
    );
    expect(
      storage.isTutorialComplete(),
      isFalse,
      reason: 'Completion is persisted when the player confirms the action.',
    );

    await tester.tap(find.text('PLAY LEVEL 1'));
    await tester.pumpAndSettle();
    expect(storage.isTutorialComplete(), isTrue);
    expect(find.text('Level 1 game board'), findsOneWidget);
    expect(find.text('Tutorial Complete'), findsNothing);
  });
}

Future<StorageService> _storage() async {
  SharedPreferences.setMockInitialValues({});
  final storage = StorageService();
  await storage.init();
  return storage;
}

Widget _tutorialApp(StorageService storage, {MediaQueryData? mediaQuery}) {
  final tutorial = mediaQuery == null
      ? const TutorialScreen()
      : MediaQuery(data: mediaQuery, child: const TutorialScreen());
  return ProviderScope(
    overrides: [
      storageServiceProvider.overrideWithValue(storage),
      audioServiceProvider.overrideWithValue(
        AudioService(sound: false, music: false),
      ),
    ],
    child: MaterialApp(home: tutorial),
  );
}

const _guided = [
  'top-a',
  'top-b',
  'bottom-a',
  'bottom-b',
  'outer-a',
  'outer-b',
  'middle-a',
  'middle-b',
];

Future<void> _play(WidgetTester tester) async {
  for (final id in _guided) {
    await tester.tap(find.byKey(ValueKey(id)));
    await tester.pumpAndSettle();
  }
}
