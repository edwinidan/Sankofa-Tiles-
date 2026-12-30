import 'package:sankofa_tiles/widgets/symbol_story.dart';
import 'package:sankofa_tiles/widgets/tile_back.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sankofa_tiles/core/constants/tile_data.dart';
import 'package:sankofa_tiles/core/utils/audio_service.dart';
import 'package:sankofa_tiles/core/utils/storage_service.dart';
import 'package:sankofa_tiles/models/game_launch_config.dart';
import 'package:sankofa_tiles/models/game_state.dart';
import 'package:sankofa_tiles/providers/game_provider.dart';
import 'package:sankofa_tiles/providers/settings_provider.dart';
import 'package:sankofa_tiles/screens/result/result_screen.dart';
import 'package:sankofa_tiles/screens/preview/tile_preview_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<StorageService> _storage(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  final storage = StorageService();
  await storage.init();
  return storage;
}

Map<String, Object> _starterCollectionUnlocked() => {
      for (final tileId in kTileIds.take(10))
        'collection_unlocked_$tileId': true,
      'collection_unlocked_nea_onnim': true,
    };

const _wonUnlockLevel = GameState(
  tiles: [],
  status: GameStatus.won,
  difficulty: DifficultyMode.normal,
  score: 999999,
  moves: 12,
  hintsUsed: 0,
  secondsElapsed: 30,
  levelId: 4,
  bestStreak: 5,
  shufflesUsed: 0,
);

class _RevealAudio extends AudioService {
  _RevealAudio() : super(sound: false, music: false);

  int accents = 0;
  int clicks = 0;

  @override
  Future<void> playLockOpen() async {
    clicks++;
  }

  @override
  Future<void> playDiscovery() async {
    accents++;
  }
}

Widget _resultHarness(
  StorageService storage, {
  bool disableAnimations = false,
  AudioService? audio,
}) {
  return ProviderScope(
    overrides: [
      audioServiceProvider.overrideWithValue(
        audio ?? AudioService(sound: false, music: false),
      ),
      storageServiceProvider.overrideWithValue(storage),
    ],
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: disableAnimations,
        ),
        child: child!,
      ),
      home: const ResultScreen(
        gameState: _wonUnlockLevel,
        launchConfig: GameLaunchConfig(
          levelId: 4,
          launchMode: GameLaunchMode.normalProgression,
        ),
      ),
    ),
  );
}

Future<void> _pumpUntilRevealAppears(WidgetTester tester) async {
  for (var attempt = 0; attempt < 110; attempt++) {
    if (find
        .byKey(const ValueKey('artifact-tile-reveal'))
        .evaluate()
        .isNotEmpty) {
      return;
    }
    await tester.pump(const Duration(milliseconds: 25));
  }
  fail('Unlock reveal did not appear');
}

Future<void> _dismissUnlockReveals(WidgetTester tester) async {
  while (find.text('NEXT SYMBOL').evaluate().isNotEmpty ||
      find.text('CONTINUE').evaluate().isNotEmpty) {
    final next = find.text('NEXT SYMBOL');
    final continueButton = find.text('CONTINUE');
    final action = next.evaluate().isNotEmpty ? next : continueButton;
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('new collection unlocks show reveal cards before result actions',
      (tester) async {
    final storage = await _storage({});

    await tester.pumpWidget(_resultHarness(storage));
    await _pumpUntilRevealAppears(tester);
    await tester.pump(const Duration(milliseconds: 3050));

    expect(find.text('New Symbol Unlocked'), findsOneWidget);
    expect(find.text('Nea Onnim'), findsOneWidget);
    expect(find.text('He who does not know'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label ==
                'New Adinkra symbol unlocked: Nea Onnim. He who does not know',
      ),
      findsOneWidget,
    );
    await _dismissUnlockReveals(tester);

    expect(
      find.textContaining('New symbol added to Collection'),
      findsOneWidget,
    );
    expect(find.textContaining('New symbol:'), findsNothing);
    expect(find.text('NEXT LEVEL'), findsOneWidget);
  });

  testWidgets('collection opens on the newly earned tile', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final storage = await _storage({});
    await tester.pumpWidget(_resultHarness(storage));
    await _pumpUntilRevealAppears(tester);
    await tester.pump(const Duration(milliseconds: 3050));
    expect(find.text('11 / ${kAllTiles.length} tiles collected'), findsOneWidget);
    await tester.tap(find.text('Read the story'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('“Nea onnim no sua a, ohu.”'), findsOneWidget);
    expect(find.textContaining('Ntonso, Ghana'), findsOneWidget);
    await tester.tap(find.byTooltip('Close story'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('View Collection').last);
    await tester.pumpAndSettle();
    expect(find.byType(TilePreviewScreen), findsOneWidget);
    await tester.tap(find.text('Read the story'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ntonso, Ghana'), findsOneWidget);
    await tester.tap(find.byTooltip('Close story'));
    await tester.pumpAndSettle();
    expect(find.text('He who does not know'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await _dismissUnlockReveals(tester);
  });

  testWidgets('ten earned discoveries exclude the starter tiles', (tester) async {
    final storage = await _storage({
      for (final id in kTileIds.skip(11).take(9))
        'collection_unlocked_$id': true,
    });
    await tester.pumpWidget(_resultHarness(storage, disableAnimations: true));
    await _pumpUntilRevealAppears(tester);
    expect(find.textContaining('10 DISCOVERIES'), findsOneWidget);
    expect(find.text('20 / ${kAllTiles.length} tiles collected'), findsOneWidget);
    await _dismissUnlockReveals(tester);
  });

  testWidgets('already unlocked symbols do not repeat the reveal popup',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final storage = await _storage(_starterCollectionUnlocked());

    await tester.pumpWidget(_resultHarness(storage));
    await tester.pumpAndSettle();

    expect(find.textContaining('New Symbol Unlocked'), findsNothing);
    expect(
        find.textContaining('new symbols added to Collection'), findsNothing);
    expect(find.text('NEXT LEVEL'), findsOneWidget);
    final logicalScreenHeight =
        tester.getSize(find.byType(Scaffold).first).height;
    expect(
      tester.getBottomRight(find.text('NEXT LEVEL')).dy,
      lessThanOrEqualTo(logicalScreenHeight),
    );
  });

  testWidgets('tile grows face-down and holds before turning', (tester) async {
    final storage = await _storage({});
    await tester.pumpWidget(_resultHarness(storage));
    await _pumpUntilRevealAppears(tester);
    final back = find.descendant(
      of: find.byKey(const ValueKey('artifact-tile-reveal')),
      matching: find.byType(TileBackWidget),
    );
    double width() => tester.getTopRight(back).dx - tester.getTopLeft(back).dx;
    await tester.pump(const Duration(milliseconds: 200));
    final small = width();
    await tester.pump(const Duration(milliseconds: 650));
    final full = width();
    final body = find.byKey(const ValueKey('unlock-tile-body'));
    final restingWidth = tester.getSize(body).width;
    expect(full, greaterThan(small * 1.5));
    await tester.pump(const Duration(milliseconds: 600));
    expect(width(), closeTo(full, .1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(width(), lessThan(full));
    // The nearer side of the back should appear taller in perspective.
    final near = (tester.getBottomLeft(back) - tester.getTopLeft(back)).distance;
    final far = (tester.getBottomRight(back) - tester.getTopRight(back)).distance;
    expect(near, greaterThan(far * 1.1));
    await tester.pump(const Duration(milliseconds: 150));
    // At 1900 ms the face is edge-on. Only the wood thickness remains.
    expect(find.byKey(const ValueKey('unlock-face-plane')), findsNothing);
    final edge = find.byKey(const ValueKey('unlock-wood-edge'));
    expect(tester.getSize(edge).width / restingWidth, closeTo(.18, .01));
    expect(tester.getSize(body).width, closeTo(tester.getSize(edge).width, 1));
    await tester.pump(const Duration(milliseconds: 450));
    expect(back, findsNothing);
    await tester.pump(const Duration(milliseconds: 700));
    await _dismissUnlockReveals(tester);
  });

  testWidgets('the reveal accent plays once when the tile lands', (tester) async {
    final storage = await _storage({'tile_style': 'jade'});
    final audio = _RevealAudio();
    await tester.pumpWidget(_resultHarness(storage, audio: audio));
    await _pumpUntilRevealAppears(tester);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(audio.clicks, 0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(audio.clicks, 1);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(audio.accents, 0);
    expect(
      find.image(const AssetImage('assets/tiles/royal_jade/nea_onnim.png')),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(audio.clicks, 1);
    expect(audio.accents, 1);
    final body = find.byKey(const ValueKey('unlock-tile-body'));
    final landing = tester.getCenter(body).dy;
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getCenter(body).dy, lessThan(landing - 3));
    await tester.pump(const Duration(seconds: 1));
    expect(audio.accents, 1);
    await _dismissUnlockReveals(tester);
  });

  testWidgets('tapping an active reveal completes it before continuing',
      (tester) async {
    final storage = await _storage({'tile_style': 'ivory'});
    final audio = _RevealAudio();

    await tester.pumpWidget(_resultHarness(storage, audio: audio));
    await _pumpUntilRevealAppears(tester);

    var actionGate = tester.widget<IgnorePointer>(
      find.byKey(const ValueKey('unlock-reveal-action-gate')),
    );
    expect(actionGate.ignoring, isTrue);

    await tester.tap(find.byKey(const ValueKey('artifact-tile-reveal')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 230));
    expect(audio.clicks, 0);
    expect(audio.accents, 1);
    expect(
      find.image(const AssetImage('assets/tiles/classic_ivory/nea_onnim.png')),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 3));
    expect(audio.accents, 1);

    actionGate = tester.widget<IgnorePointer>(
      find.byKey(const ValueKey('unlock-reveal-action-gate')),
    );
    expect(actionGate.ignoring, isFalse);
    expect(find.text('CONTINUE'), findsOneWidget);
  });

  testWidgets('skip celebrations keeps rewards and progress across reopening',
      (tester) async {
    final storage = await _storage({});
    await tester.pumpWidget(_resultHarness(storage));
    await _pumpUntilRevealAppears(tester);
    // Skip before the reveal's normal Continue action becomes available.
    final gate = tester.widget<IgnorePointer>(
      find.byKey(const ValueKey('unlock-reveal-action-gate')),
    );
    expect(gate.ignoring, isTrue);
    await tester.tap(find.byKey(const ValueKey('skip-unlock-celebrations')));
    await tester.pumpAndSettle();
    expect(find.text('New Symbol Unlocked'), findsNothing);
    expect(find.text('NEXT LEVEL'), findsOneWidget);
    expect(storage.isCollectionUnlocked('nea_onnim'), isTrue);
    expect(storage.isLevelCompleted(4), isTrue);
    final cowries = storage.getCowries();
    expect(cowries, greaterThan(0));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_resultHarness(storage));
    await tester.pumpAndSettle();
    expect(find.text('New Symbol Unlocked'), findsNothing);
    expect(storage.getCowries(), cowries);
    expect(storage.isCollectionUnlocked('nea_onnim'), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(ProviderScope(
      overrides: [storageServiceProvider.overrideWithValue(storage)],
      child: const MaterialApp(home: TilePreviewScreen()),
    ));
    await tester.pumpAndSettle();
    final thumbnail =
        find.byKey(const ValueKey('tile-preview-thumbnail-nea_onnim'));
    await tester.ensureVisible(thumbnail);
    await tester.pumpAndSettle();
    await tester.tap(thumbnail);
    await tester.pumpAndSettle();
    expect(find.text('He who does not know'), findsOneWidget);
  });

  testWidgets('cloth printing story scrolls with enlarged text', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final tile = kAllTiles.firstWhere((tile) => tile.id == 'gye_nyame');
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: Scaffold(body: Center(child: SymbolStoryButton(tile: tile))),
    ));
    await tester.tap(find.text('How Adinkra cloth is made'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Gye Nyame'), findsOneWidget);
    final question = find.text('What would you want the cloth to say?');
    await tester.ensureVisible(question);
    expect(question.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('skip remains reachable on a small screen with large text',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final storage = await _storage({});
    await tester.pumpWidget(ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        audioServiceProvider
            .overrideWithValue(AudioService(sound: false, music: false)),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: const ResultScreen(
            gameState: _wonUnlockLevel,
            launchConfig: GameLaunchConfig(
                levelId: 4, launchMode: GameLaunchMode.normalProgression)),
      ),
    ));
    await _pumpUntilRevealAppears(tester);
    await tester.tap(find.byKey(const ValueKey('skip-unlock-celebrations')));
    await tester.pumpAndSettle();
    expect(find.text('New Symbol Unlocked'), findsNothing);
    expect(storage.isCollectionUnlocked('nea_onnim'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion shows the completed reveal immediately',
      (tester) async {
    final storage = await _storage({});

    await tester.pumpWidget(
      _resultHarness(storage, disableAnimations: true),
    );
    await _pumpUntilRevealAppears(tester);

    final actionGate = tester.widget<IgnorePointer>(
      find.byKey(const ValueKey('unlock-reveal-action-gate')),
    );
    expect(actionGate.ignoring, isFalse);
    expect(find.text('CONTINUE'), findsOneWidget);
  });
}
