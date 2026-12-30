import 'package:sankofa_tiles/screens/game/widgets/wood_impact.dart';
import 'package:sankofa_tiles/screens/game/widgets/tile_tray.dart';
import 'package:sankofa_tiles/screens/game/widgets/gameplay_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sankofa_tiles/screens/game/game_screen.dart';
import 'package:sankofa_tiles/screens/game/widgets/tile_widget.dart';
import 'package:sankofa_tiles/models/game_launch_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sankofa_tiles/core/constants/level_data.dart';
import 'package:sankofa_tiles/core/constants/tile_data.dart';
import 'package:sankofa_tiles/core/utils/audio_service.dart';
import 'package:sankofa_tiles/core/utils/analytics_service.dart';
import 'package:sankofa_tiles/core/utils/board_solver.dart';
import 'package:sankofa_tiles/core/utils/storage_service.dart';
import 'package:sankofa_tiles/models/game_state.dart';
import 'package:sankofa_tiles/models/saved_game.dart';
import 'package:sankofa_tiles/models/tile_model.dart';
import 'package:sankofa_tiles/widgets/tile_back.dart';
import 'package:sankofa_tiles/providers/game_provider.dart';
import 'package:sankofa_tiles/providers/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;
  late GameNotifier game;
  GameState read() => container.read(gameProvider);
  setUp(() async {
    for (final channel in [
      'xyz.luan/audioplayers.global/events',
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(channel), (call) async {
            if (call.method == 'create') {
              final id = call.arguments['playerId'];
              TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                  .setMockMethodCallHandler(
                    MethodChannel('xyz.luan/audioplayers/events/$id'),
                    (_) async => null,
                  );
            }
            return null;
          });
    }
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    container = ProviderContainer(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        audioServiceProvider.overrideWithValue(
          AudioService(sound: false, music: false),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(developerTrayProvider.notifier).state = true;
    game = container.read(gameProvider.notifier);
  });

  void board() {
    game.replaceStateForTesting(
      GameState(
        trayMode: true,
        status: GameStatus.playing,
        difficulty: DifficultyMode.relaxed,
        levelId: 1,
        moves: 0,
        score: 0,
        hintsUsed: 0,
        secondsElapsed: 0,
        tiles: [
          for (var i = 0; i < 8; i++)
            TileModel(uid: '$i', def: kAllTiles[i % 4], row: i * 3, col: 0),
        ],
      ),
    );
  }

  test(
    'large shuffles preserve tile identities, backs and a winning order',
    () {
      game.startLevel(380, DifficultyMode.relaxed);
      final before = {
        for (final tile in read().tiles)
          tile.uid: (tile.def.id, tile.visibility),
      };
      expect(game.shuffleRemaining(), isTrue);
      expect({
        for (final tile in read().tiles)
          tile.uid: (tile.def.id, tile.visibility),
      }, before);
      expect(BoardSolver.isSolvable(read().tiles), isTrue);
    },
  );

  test('continue restores a playable tray and cannot run twice', () {
    board();
    for (final id in ['0', '1', '2', '3']) {
      game.selectTile(id);
    }
    expect(read().status, GameStatus.lost);
    final score = read().score;
    expect(game.continueFullTray(), isTrue);
    expect(read().score, score);
    expect(read().tray, isEmpty);
    expect(read().status, GameStatus.playing);
    expect(BoardSolver.isSolvable(read().tiles), isTrue);
    expect(game.continueFullTray(), isFalse);
  });

  test('an extra Undo needs a booster after the free move', () {
    board();
    game.selectTile('0');
    expect(game.undoLastMatch(), isTrue);
    game.selectTile('1');
    expect(game.undoLastMatch(), isFalse);
    expect(game.undoLastMatch(useBooster: true), isTrue);
    expect(read().freeUndosRemaining, 0);
    expect(read().tray, isEmpty);
  });

  void cover(Set<String> ids) {
    game.replaceStateForTesting(
      read().copyWith(
        tiles: [
          for (final tile in read().tiles)
            ids.contains(tile.uid)
                ? tile.copyWith(visibility: TileVisibility.covered)
                : tile,
        ],
      ),
    );
  }

  test(
    'face-down picks survive save and shuffle, undo restores the back',
    () async {
      board();
      cover({'0', '1'});
      final storage = container.read(storageServiceProvider);
      await storage.saveActiveGame(read());
      final saved = storage.getActiveGame()!;
      final legacy = saved.toJson()..remove('trayMode');
      expect(SavedGameSnapshot.fromJson(legacy)!.toGameState().trayMode, false);
      expect(game.restoreSavedGame(saved.toGameState()), true);
      expect(read().trayMode, true);
      expect(read().availableTileUids, contains('0'));
      game.selectTile('0');
      expect(read().moves, 0);
      expect(read().tray, isEmpty);
      expect(read().tiles.first.isPeeked, true);
      await storage.saveActiveGame(read());
      expect(
        storage.getActiveGame()!.toGameState().tiles.first.isCovered,
        true,
      );
      game.selectTile('1');
      expect(read().tiles.first.isCovered, true);
      expect(read().tiles[1].isPeeked, true);
      game.selectTile('2');
      expect(read().tiles[1].isCovered, true);
      expect(read().tray.single.uid, '2');
      expect(read().moves, 1);
      game.restoreSavedGame(saved.toGameState());
      game.selectTile('0');
      game.selectTile('0');
      expect(read().tray.single.isRevealed, true);
      expect(read().moves, 1);
      expect(game.undoLastMatch(), true);
      expect(read().tray, isEmpty);
      expect(read().tiles.first.isCovered, true);
      game.selectTile('0');
      game.selectTile('0');
      await storage.saveActiveGame(read());
      game.restoreSavedGame(storage.getActiveGame()!.toGameState());
      expect(read().tray.single.isRevealed, true);
      expect(read().peekableTileUids, {'1'});
      expect(game.shuffleRemaining(), true);
      expect(read().tray, isEmpty);
      expect(read().peekableTileUids, {'1'});
    },
  );

  test('the last slot can match a hinted back or lose on a different back', () {
    for (final pick in ['4', '3']) {
      board();
      cover({'3', '4'});
      for (final id in ['0', '1', '2']) {
        game.selectTile(id);
      }
      expect(game.useHint(), true);
      expect(read().tiles[4].isHinted, true);
      expect(read().tiles[4].isCovered, true);
      game.selectTile(pick);
      expect(read().status, GameStatus.playing);
      expect(read().moves, 3);
      game.selectTile(pick);
      expect(read().status, pick == '4' ? GameStatus.playing : GameStatus.lost);
      expect(read().tray.length, pick == '4' ? 2 : 4);
      expect(read().tray.every((tile) => tile.isRevealed), true);
    }
  });

  testWidgets('level 21 teaches once and flips a free back before pickup', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Future<void> launch() async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: GameScreen(
              launchConfig: GameLaunchConfig(
                levelId: 21,
                launchMode: GameLaunchMode.normalProgression,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
    }

    await launch();
    expect(find.text('Face-down tiles'), findsOneWidget);
    expect(read().secondsElapsed, 0);
    await tester.tap(find.text('Got it'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.byType(TileBackWidget), findsNWidgets(2));
    final uid = read().peekableTileUids.first;
    final tile = find.byWidgetPredicate(
      (w) => w is TileWidget && w.tile.uid == uid,
    );
    await tester.tap(
      find.descendant(of: tile, matching: find.byType(GestureDetector)).first,
    );
    await tester.pump();
    expect(read().tray, isEmpty);
    expect(find.byType(TrayStrike), findsNothing);
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.widget<TileWidget>(tile).tile.isRevealed, true);
    await tester.tap(
      find.descendant(of: tile, matching: find.byType(GestureDetector)).first,
    );
    await tester.pump();
    expect(read().tray.single.uid, uid);
    await tester.pump(const Duration(milliseconds: 180));
    expect(
      find.descendant(of: find.byType(TrayStrike), matching: tile),
      findsOneWidget,
    );
    expect(tester.widget<TileTray>(find.byType(TileTray)).game.tray, isEmpty);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(
      tester.widget<TileTray>(find.byType(TileTray)).game.tray.single.uid,
      uid,
    );
    expect(find.byType(TileBackWidget), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await launch();
    expect(find.text('Face-down tiles'), findsNothing);
    expect(read().secondsElapsed, greaterThan(0));

    // Rapid taps should collect both tiles in order.
    board();
    cover({'0'});
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    for (final id in ['0', '0', '1']) {
      await tester.tap(
        find
            .descendant(
              of: find.byWidgetPredicate(
                (w) => w is TileWidget && w.tile.uid == id,
              ),
              matching: find.byType(GestureDetector),
            )
            .first,
      );
      await tester.pump();
    }
    expect(read().tray.map((t) => t.uid), ['0', '1']);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(
      tester.widget<TileTray>(find.byType(TileTray)).game.tray,
      hasLength(2),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test(
    'a player-created dead end survives resume without a free shuffle',
    () async {
      board();
      // The two D tiles bookend A, B and C. Clearing D first wins, but
      // collecting all three loose tiles first leaves no safe fourth pick.
      game.replaceStateForTesting(
        read().copyWith(
          tiles: [
            for (var i = 0; i < 3; i++)
              TileModel(uid: 'loose$i', def: kAllTiles[i], row: 4, col: i * 3),
            for (var i = 0; i < 5; i++)
              TileModel(
                uid: 'row$i',
                def: kAllTiles[(i + 3) % 4],
                row: 0,
                col: i * 2,
              ),
          ],
        ),
      );
      expect(BoardSolver.isSolvable(read().tiles), isTrue);
      for (var i = 0; i < 3; i++) {
        game.selectTile('loose$i');
      }
      void expectDeadEnd() {
        expect(read().status, GameStatus.playing);
        expect(read().isStuck, isTrue);
        expect(read().tray.map((tile) => tile.uid), [
          'loose0',
          'loose1',
          'loose2',
        ]);
        expect(read().availableTileUids, {'row0', 'row4'});
        expect(read().automaticRefreshes, 0);
        expect(read().recoveryNeeded, isFalse);
      }

      expectDeadEnd();
      expect(read().canUndo, isTrue);
      final storage = container.read(storageServiceProvider);
      await storage.saveActiveGame(read());
      expect(
        game.restoreSavedGame(storage.getActiveGame()!.toGameState()),
        isTrue,
      );
      expectDeadEnd();
      game.selectTile('row0');
      expect(read().status, GameStatus.lost);
      expect(read().automaticRefreshes, 0);
      expect(read().trayFull, isTrue);
    },
  );

  group('Gameplay analytics', () {
    final events = <(String, Map<String, Object>)>[];
    setUp(() {
      events.clear();
      AnalyticsService.observer = (name, params) => events.add((name, params));
      addTearDown(() => AnalyticsService.observer = null);
      board();
      game.replaceStateForTesting(read().copyWith(attemptId: 'test-id'));
    });

    test(
      'one first pair survives undo and storage, tray loss is terminal',
      () async {
        game.selectTile('0');
        game.selectTile('4');
        expect(game.undoLastMatch(), isTrue);
        final storage = container.read(storageServiceProvider);
        await storage.saveActiveGame(read());
        game.restoreSavedGame(storage.getActiveGame()!.toGameState());
        for (final id in ['0', '4', '1', '2', '3']) {
          game.selectTile(id);
        }
        expect(events.map((e) => e.$1), [
          'first_match',
          'undo_used',
          'level_resumed',
        ]);
        expect(events.every((e) => e.$2['attempt_id'] == 'test-id'), isTrue);
        expect(events.last.$2['legacy_save'], 0);
        board();
        game.replaceStateForTesting(read().copyWith(attemptId: 'second'));
        for (final id in ['0', '1', '2', '3', '4']) {
          game.selectTile(id);
        }
        expect(events.where((e) => e.$1 == 'level_failed'), hasLength(1));
        expect(events.last.$2['reason'], 'tray_full');
        expect(events.last.$2['pairs_left'], 4);
        expect(events.last.$2['attempt_id'], 'second');
      },
    );

    test('win is logged once without needing result screen', () {
      for (final id in ['0', '4', '1', '5', '2', '6', '3', '7']) {
        game.selectTile(id);
      }
      expect(events.map((e) => e.$1), ['first_match', 'level_completed']);
      expect(events.last.$2['pairs_left'], 0);
      expect(events.last.$2['stars'], isA<int>());
    });

    test('restart gets new ID and developer boards emit no events', () {
      game.startLevel(
        1,
        DifficultyMode.relaxed,
        source: 'restart',
        replacing: read(),
      );
      expect(events.map((e) => e.$1), [
        'board_requested',
        'level_abandoned',
        'level_started',
      ]);
      expect(events.first.$2['attempt_id'], read().attemptId);
      expect(events[1].$2['attempt_id'], 'test-id');
      expect(read().attemptId, isNot('test-id'));
      game.startLevel(1, DifficultyMode.relaxed, isDeveloperTest: true);
      game.pauseGame();
      expect(events, hasLength(3));
    });
  });

  test(
    'one parked tile preserves a streak, a third unmatched tile breaks it',
    () {
      board();
      game.selectTile('0');
      game.selectTile('4');
      expect(read().currentStreak, 1);
      game.selectTile('1');
      game.selectTile('2');
      game.selectTile('6');
      expect(read().currentStreak, 2);
      expect(read().tray.single.uid, '1');
      game.selectTile('3');
      game.selectTile('5');
      expect(read().currentStreak, 3);
      expect(read().bestStreak, 3);
      board();
      for (final uid in ['0', '4', '1', '2', '3']) {
        game.selectTile(uid);
      }
      expect(read().currentStreak, 0);
      expect(read().bestStreak, 1);
      game.undoLastMatch();
      expect(read().currentStreak, 1);
    },
  );

  test('fourth tile can clear a pair, undo restores the tray and board', () {
    board();
    for (final id in ['0', '1', '2']) {
      game.selectTile(id);
    }
    expect(read().remainingPairs, 4);
    expect(read().isStuck, isFalse);
    expect(game.useHint(), true);
    expect(read().tiles[4].isHinted, true);
    game.selectTile('4');
    expect(read().tray.length, 2);
    expect(read().remainingPairs, 3);
    expect(game.undoLastMatch(), true);
    expect(read().tray.length, 3);
    expect(read().availableTileUids, contains('4'));
    game.selectTile('3');
    expect(read().status, GameStatus.lost);
    expect(read().remainingPairs, 4);
  });
  testWidgets(
    'a full tray offers a paid continue and a free restart on a small screen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final storage = container.read(storageServiceProvider);
      await storage.setCowries(350);
      await storage.setConsecutiveClears(3);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: GameScreen(
              launchConfig: GameLaunchConfig(
                levelId: 1,
                launchMode: GameLaunchMode.normalProgression,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      board();
      await tester.pump();
      for (final id in ['0', '1', '2', '3']) {
        game.selectTile(id);
      }
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Restart Free'), findsOneWidget);
      expect(find.text('Watch Ad'), findsOneWidget);
      expect(storage.getCowries(), 350);
      expect(storage.consecutiveClears, 0);
      await tester.tap(find.text('Continue · 300 Cowries'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(storage.getCowries(), 50);
      expect(read().status, GameStatus.playing);
      expect(read().tray, isEmpty);
      expect(find.textContaining('Cowries'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('campaign shows a compact tray header while tracking combos', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    container.read(developerTrayProvider.notifier).state = false;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: GameScreen(
            launchConfig: GameLaunchConfig(
              levelId: 1,
              launchMode: GameLaunchMode.normalProgression,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    final rack = tester.getRect(find.byType(TileTray));
    expect(find.text('LEVEL'), findsNothing);
    expect(find.text('TIME'), findsNothing);
    final score = tester.getRect(find.bySemanticsLabel('Score 0'));
    expect(score.center.dx, closeTo(rack.center.dx, .5));
    expect(score.center.dy, lessThan(rack.top));
    expect(find.byKey(const Key('gameplay-progress-bar')), findsNothing);
    expect(find.byIcon(Icons.bolt_rounded), findsNothing);
    expect(find.text('1.0×'), findsNothing);
    final header = tester.getRect(
      find.byKey(const Key('compact-gameplay-header')),
    );
    expect(header.bottom - rack.bottom, inInclusiveRange(0, 5));
    expect(find.text('Pause'), findsNothing);
    expect(find.byType(GameplayButton), findsNWidgets(3));
    expect(find.textContaining('Shuffle '), findsOneWidget);
    final pair = BoardSolver.findAvailableMatchingPairs(read().tiles).first;
    game.selectTile(pair.first.uid);
    await tester.pump();
    expect(read().tray.single.uid, pair.first.uid);
    game.selectTile(pair.second.uid);
    await tester.pump(const Duration(milliseconds: 100));
    expect(read().currentStreak, 1);
    expect(find.bySemanticsLabel(RegExp('Match multiplier .*')), findsNothing);
    await tester.tap(find.byIcon(Icons.undo_rounded));
    await tester.pump();
    expect(read().tray.single.uid, pair.first.uid);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('tap into the tray and undo on a small screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: GameScreen(
            launchConfig: GameLaunchConfig(
              levelId: 1,
              launchMode: GameLaunchMode.developerTest,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    final header = tester.getRect(
      find.byKey(const Key('compact-gameplay-header')),
    );
    final rack = tester.getRect(find.byType(TileTray));
    expect(header.contains(rack.center), isTrue);
    final score = tester.getRect(find.bySemanticsLabel('Score 0'));
    expect(score.center.dx, closeTo(rack.center.dx, .5));
    expect(score.center.dy, lessThan(rack.top));
    expect(tester.getCenter(find.byTooltip('Back')).dx, lessThan(rack.left));
    expect(
      tester.getCenter(find.byTooltip('Settings')).dx,
      greaterThan(rack.right),
    );
    expect(find.byKey(const Key('gameplay-progress-bar')), findsNothing);
    expect(find.text('LEVEL'), findsNothing);
    expect(find.text('TIME'), findsNothing);
    expect(find.byTooltip('Settings'), findsOneWidget);
    final pair = BoardSolver.findAvailableMatchingPairs(read().tiles).first;
    final uid = pair.first.uid;
    Future<void> tapBoard(String uid) async {
      await tester.tap(
        find
            .descendant(
              of: find.byWidgetPredicate(
                (w) => w is TileWidget && w.tile.uid == uid,
              ),
              matching: find.byType(GestureDetector),
            )
            .first,
      );
      await tester.pump();
    }

    await tapBoard(uid);
    await tester.pump(const Duration(milliseconds: 350));
    expect(read().tray.single.uid, uid);
    expect(find.text('0/${read().tiles.length ~/ 2}'), findsNothing);
    await tapBoard(pair.second.uid);
    expect(find.byType(WoodImpact), findsNothing);
    expect(
      tester.widget<TileTray>(find.byType(TileTray)).game.tray.single.uid,
      uid,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.byType(WoodImpact), findsOneWidget);
    Offset faceCenter(String id) => tester.getCenter(
      find.byWidgetPredicate((w) => w is TileWidget && w.tile.uid == id),
    );
    final firstCenter = faceCenter(uid);
    final secondCenter = faceCenter(pair.second.uid);
    expect(secondCenter - firstCenter, const Offset(44, 0));
    await tester.pump(const Duration(milliseconds: 80));
    expect(faceCenter(uid), firstCenter);
    expect(faceCenter(pair.second.uid), secondCenter);
    await tester.pump(const Duration(milliseconds: 185));
    expect(faceCenter(uid).dx, greaterThan(firstCenter.dx));
    expect(faceCenter(pair.second.uid).dx, lessThan(secondCenter.dx));
    await tester.pump(const Duration(milliseconds: 35));
    await tester.pump();
    expect(tester.widget<TileTray>(find.byType(TileTray)).game.tray, isEmpty);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(find.byType(WoodImpact), findsNothing);
    expect(find.text('1/${read().tiles.length ~/ 2}'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(read().tray.single.uid, uid);
    await tester.pump(const Duration(seconds: 1));
    // Fill the final opening with a match for the first slot.
    board();
    for (final id in ['0', '1', '2']) {
      game.selectTile(id);
    }
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tapBoard('4');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(faceCenter('4') - faceCenter('0'), const Offset(132, 0));
    final middle = faceCenter('1');
    await tester.pump(const Duration(milliseconds: 200));
    expect(faceCenter('1'), middle);
    expect(faceCenter('4').dy, lessThan(middle.dy));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(read().status, GameStatus.playing);
    expect(read().tray.map((t) => t.uid), ['1', '2']);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('a blocked back cannot flip until the tile above is collected', () {
    board();
    game.replaceStateForTesting(
      read().copyWith(
        tiles: [
          TileModel(uid: 'top', def: kAllTiles.first, row: 0, col: 0, layer: 1),
          TileModel(
            uid: 'bottom',
            def: kAllTiles.first,
            row: 0,
            col: 0,
            visibility: TileVisibility.covered,
          ),
        ],
      ),
    );
    expect(read().isStuck, false);
    expect(read().availableTileUids, {'top'});
    game.selectTile('bottom');
    expect(read().moves, 0);
    expect(read().tiles.last.isCovered, true);
    game.selectTile('top');
    expect(read().availableTileUids, {'bottom'});
    expect(read().remainingPairs, 1);
    game.selectTile('bottom');
    game.selectTile('bottom');
    expect(read().status, GameStatus.won);
  });

  test(
    'normal play saves held tiles in order and shuffles them back',
    () async {
      container.read(developerTrayProvider.notifier).state = false;
      game.startLevel(1, DifficultyMode.relaxed);
      expect(read().trayMode, true);
      final storage = container.read(storageServiceProvider);
      board();
      final count = read().tiles.length;
      game.selectTile('2');
      game.selectTile('0');
      game.selectTile('0');
      await storage.saveActiveGame(read());
      expect(storage.getActiveGameSummary()!.remainingTiles, count);
      expect(
        game.restoreSavedGame(storage.getActiveGame()!.toGameState()),
        true,
      );
      expect(read().trayMode, true);
      expect(read().tray.map((tile) => tile.uid), ['2', '0']);
      expect(read().availableTileUids.intersection({'2', '0'}), isEmpty);
      expect(game.shuffleRemaining(), true);
      expect(read().tray, isEmpty);
      expect(read().tiles.where((tile) => !tile.isMatched), hasLength(count));
    },
  );
  test(
    'each campaign board has a winning tray sequence',
    () {
      for (final level in kLevels) {
        game.startLevel(
          level.id,
          DifficultyMode.relaxed,
          isDeveloperTest: true,
        );
        expect(read().trayMode, true);
        final (minimum, maximum) = switch (level.id) {
          <= 20 => (0, 0),
          <= 40 => (2, 4),
          <= 80 => (4, 6),
          <= 120 => (6, 8),
          _ => (8, 12),
        };
        expect(
          read().tiles.where((t) => t.isCovered).length,
          inInclusiveRange(minimum, maximum),
          reason: 'Level ${level.id}',
        );
        if (minimum > 0) {
          expect(read().peekableTileUids, isNotEmpty);
        }
        final path = <String>[];
        final seen = <String>{};
        bool solve(List<TileModel> tiles) {
          if (tiles.isEmpty) return true;
          if (!seen.add(tiles.map((t) => t.uid).join(','))) return false;
          for (final pair in BoardSolver.findAvailableMatchingPairs(tiles)) {
            path.addAll([pair.first.uid, pair.second.uid]);
            if (solve(
              tiles.where((t) => t != pair.first && t != pair.second).toList(),
            )) {
              return true;
            }
            path.removeRange(path.length - 2, path.length);
          }
          return false;
        }

        expect(solve(read().tiles), true, reason: 'Level ${level.id}');
        for (final uid in path) {
          if (read().peekableTileUids.contains(uid)) game.selectTile(uid);
          game.selectTile(uid);
        }
        expect(read().status, GameStatus.won, reason: 'Level ${level.id}');
        expect(read().tray, isEmpty);
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
