import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meta_progress/meta_progress.dart';
import 'package:metropole/firstrun/intro_card.dart';
import 'package:metropole/gamepad/input_mix.dart';
import 'package:metropole/gamepad/pad_overlay.dart';
import 'package:metropole/l10n/app_localizations.dart';
import 'package:metropole/minigames/world_hud.dart';
import 'package:metropole/ui/passport.dart';
import 'package:mg_api/mg_api.dart';
import 'package:npc_dialogue/npc_dialogue.dart';
import 'package:world_engine/world_engine.dart';

import 'pad_harness.dart';

// Every overlay can be opened, walked through and closed with the controller alone (specs/gamepad.md
// v2 "Překryvy ovladačem", plan 09 G3): presses go through the `gamepad` module in overlay mode,
// landscape 852 × 393, no overflow. The overlays of the running game are in
// pad_overlays_game_test.dart.

Widget _app(Widget home, {String locale = 'en'}) => MaterialApp(
  locale: Locale(locale),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());

  late PadHarness pad;
  setUp(() async => pad = await PadHarness.start(tuning));
  tearDown(() => pad.dispose());

  group('the generic overlay', () {
    testWidgets('main element, directional focus, A, scroll into view, right stick, B levels, ≡, ring', (tester) async {
      landscape(tester);
      final hits = <String>[];
      var level = 1, closed = 0;
      final scroll = ScrollController();
      Widget button(String id, {bool filled = false}) => filled
          ? FilledButton(key: ValueKey(id), onPressed: () => hits.add(id), child: Text(id))
          : OutlinedButton(key: ValueKey(id), onPressed: () => hits.add(id), child: Text(id));
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => PadOverlay(
                onBack: () {
                  if (level == 0) return false;
                  setState(() => level--);
                  return true;
                },
                onClose: () => closed++,
                focusKey: level,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(children: [button('left'), button('ok', filled: true), button('below')]),
                    Expanded(
                      child: SizedBox(
                        height: 300,
                        child: ListView(
                          controller: scroll,
                          children: [
                            for (var i = 0; i < 30; i++)
                              ListTile(key: ValueKey('row$i'), title: Text('row $i'), onTap: () => hits.add('row$i')),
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
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      // The filled button is the main element; touch: no ring.
      expect(focusOn(find.byKey(const ValueKey('ok'))), isTrue);
      expect(padOverlays.debugRing, isNull);
      await pad.nav(tester, 'down');
      expect(focusOn(find.byKey(const ValueKey('below'))), isTrue);
      expect(pad.pad.active.value, InputDevice.gamepad);
      expect(padOverlays.debugRing, isNotNull);
      // Nothing further down in that column; nothing left of it: the focus stays.
      await pad.nav(tester, 'left');
      expect(focusOn(find.byKey(const ValueKey('below'))), isTrue);
      await pad.nav(tester, 'right');
      expect(focusedWidget(), isNotNull);
      expect(focusOn(find.byType(ListTile)), isTrue);
      // Walking down the list scrolls it.
      for (var i = 0; i < 12; i++) {
        await pad.nav(tester, 'down');
      }
      expect(scroll.offset, greaterThan(0));
      await pad.press(tester, 'a');
      expect(hits.single, startsWith('row'));
      // The right stick scrolls the list with the focus.
      final before = scroll.offset;
      await pad.scroll(tester, -1);
      expect(scroll.offset, greaterThan(before));
      await pad.scroll(tester, 1, frames: 200);
      expect(scroll.offset, 0);
      // B: one level back (the main element again), then close; ≡ closes at once.
      await pad.press(tester, 'b');
      expect(level, 0);
      expect(focusOn(find.byKey(const ValueKey('ok'))), isTrue);
      await pad.press(tester, 'b');
      expect(closed, 1);
      await pad.press(tester, 'menu');
      expect(closed, 2);
      expect(pad.actions, containsAll(['nav_down', 'confirm', 'back', 'close']));
      expect(tester.takeException(), isNull);
    });

    testWidgets('L1 / R1 switch a TabBar and focus the first element of the new tab', (tester) async {
      landscape(tester);
      final hits = <String>[];
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: PadOverlay(
              onClose: () {},
              child: DefaultTabController(
                length: 2,
                child: Column(
                  children: [
                    const TabBar(
                      tabs: [
                        Tab(text: 'one'),
                        Tab(text: 'two'),
                      ],
                    ),
                    Expanded(
                      child: PadPrimary(
                        child: TabBarView(
                          children: [
                            for (final t in ['one', 'two'])
                              Center(
                                child: FilledButton(
                                  key: ValueKey('b_$t'),
                                  onPressed: () => hits.add(t),
                                  child: Text('go $t'),
                                ),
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
      );
      await tester.pump();
      expect(focusOn(find.byKey(const ValueKey('b_one'))), isTrue);
      await pad.press(tester, 'r1');
      await tester.pumpAndSettle();
      expect(focusOn(find.byKey(const ValueKey('b_two'))), isTrue);
      await pad.press(tester, 'a');
      expect(hits, ['two']);
      // R1 on the last tab: nothing; L1 back.
      await pad.press(tester, 'r1');
      await pad.press(tester, 'l1');
      await tester.pumpAndSettle();
      expect(focusOn(find.byKey(const ValueKey('b_one'))), isTrue);
    });

    testWidgets('a card without close confirms its main element on B; nested overlays pass B and ≡ out', (
      tester,
    ) async {
      landscape(tester);
      final hits = <String>[];
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: PadOverlay(
              child: Center(
                child: FilledButton(onPressed: () => hits.add('drive'), child: const Text('drive')),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await pad.press(tester, 'b');
      expect(hits, ['drive']);
      var closed = 0;
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: PadOverlay(
              onClose: () => closed++,
              child: PadOverlay(
                onNav: (d) {
                  hits.add('nav_$d');
                  return true;
                },
                child: Center(
                  child: OutlinedButton(onPressed: () => hits.add('inner'), child: const Text('in')),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await pad.nav(tester, 'down');
      expect(hits.last, 'nav_down');
      await pad.press(tester, 'a');
      expect(hits.last, 'inner');
      await pad.press(tester, 'b');
      await pad.press(tester, 'menu');
      expect(closed, 2);
    });
  });

  testWidgets('first-run card: "Jedeme" has the focus, a city by the d-pad, B goes', (tester) async {
    landscape(tester);
    final got = <CityId?>[];
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Stack(
            children: [IntroCard(current: CityId.nyc, onClose: got.add)],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(focusOn(find.byKey(const ValueKey('introGo'))), isTrue);
    // Up from "Jedeme" reaches the city buttons; A picks one (the current city = null target).
    await pad.nav(tester, 'up');
    expect(focusOn(find.byKey(const ValueKey('introGo'))), isFalse);
    await pad.press(tester, 'a');
    expect(got, hasLength(1));
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Stack(
            children: [IntroCard(key: UniqueKey(), current: CityId.nyc, onClose: got.add)],
          ),
        ),
      ),
    );
    await tester.pump();
    await pad.press(tester, 'b');
    expect(got, [got.first, null]);
  });

  group('Passport', () {
    const city = PassportCity(
      landmarks: [
        (id: 'empire_state', name: 'Empire State Building', x: 0, y: 0, heightM: 381, hero: true),
        (id: 'central_park', name: 'Central Park', x: 5000, y: 0, heightM: 0, hero: true),
      ],
      districts: ['Midtown', "Hell's Kitchen"],
      spotMinigames: ['sirky'],
    );

    testWidgets('the screen, its postcard and About: focus, A, B back to the game', (tester) async {
      landscape(tester);
      final t = PassportTracker(city, tuning.passport)..update(0, 0, 'Midtown');
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () =>
                      PassportScreen.open(context, t, 'New York', const AboutInfo(overtureRelease: 'r', builtAt: 'b')),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The first stamped landmark has the focus; A shows its postcard, B closes it.
      expect(focusOn(find.text('Empire State Building')), isTrue);
      await pad.press(tester, 'a');
      await tester.pumpAndSettle();
      expect(find.text('STAMPED IN YOUR PASSPORT'), findsOneWidget);
      await pad.press(tester, 'b');
      await tester.pumpAndSettle();
      expect(find.text('STAMPED IN YOUR PASSPORT'), findsNothing);
      expect(focusOn(find.text('Empire State Building')), isTrue);
      // Down to "About the maps", A opens it, B back, B closes the Passport.
      for (var i = 0; i < 4; i++) {
        await pad.nav(tester, 'down');
      }
      expect(focusOn(find.byType(FilledButton)), isTrue);
      await pad.press(tester, 'a');
      await tester.pumpAndSettle();
      expect(find.byType(AboutMapsScreen), findsOneWidget);
      await pad.press(tester, 'b');
      await tester.pumpAndSettle();
      expect(find.byType(AboutMapsScreen), findsNothing);
      await pad.press(tester, 'b');
      await tester.pumpAndSettle();
      expect(find.byType(PassportScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the postcard of a new landmark in the game: focus, A closes, ≡ closes', (tester) async {
      landscape(tester);
      final events = ValueNotifier<StampEvent?>(null);
      const lm = PassportLandmark('empire_state', 'Empire State Building', 0, 0, 381);
      await tester.pumpWidget(_app(Scaffold(body: PassportOverlay(events: events, seconds: 60))));
      for (final b in ['a', 'menu']) {
        events.value = StampEvent('landmark', '${lm.id}$b', landmark: lm);
        await tester.pumpAndSettle();
        expect(find.text('STAMPED IN YOUR PASSPORT'), findsOneWidget);
        expect(focusOn(find.byType(PostcardCard)), isTrue);
        await pad.press(tester, b);
        await tester.pumpAndSettle();
        expect(find.text('STAMPED IN YOUR PASSPORT'), findsNothing);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('a world minigame card (Gallery): the start button has the focus, B gives up', (tester) async {
    landscape(tester);
    final results = <MinigameResult>[];
    var started = 0;
    WorldCardGame.startInCity[MinigameId.drift] = () => started++;
    addTearDown(() => WorldCardGame.startInCity.remove(MinigameId.drift));
    final game = WorldCardGame(MinigameId.drift, MessageKey.driftGallery, MessageKey.driftGalleryGo);
    final env = MinigameEnv(tuning: tuning, locale: 'en');
    final ctx = MinigameContext(cityId: 'nyc', difficulty: 1, seed: 1, locale: 'en');
    await tester.pumpWidget(_app(game.build(ctx, env, results.add)));
    await tester.pump();
    expect(focusOn(find.byType(FilledButton)), isTrue);
    await pad.nav(tester, 'down');
    expect(focusOn(find.byType(TextButton)), isTrue);
    await pad.nav(tester, 'up');
    await pad.press(tester, 'a');
    expect(started, 1);
    await pad.press(tester, 'b');
    expect(results.single.aborted, isTrue);
    expect(tester.takeException(), isNull);
  });

  final npcFile = File('assets/shared/content/npc.json');
  testWidgets('NPC dialogue: the first reply has the focus, A replies, ≡ walks away', (tester) async {
    landscape(tester);
    DialogueView.padWrap = padWrapClose;
    addTearDown(() => DialogueView.padWrap = null);
    final s = DialogueSession(
      NpcPack.fromJson(jsonDecode(npcFile.readAsStringSync()) as Map<String, Object?>),
      tuning.npc,
      'nyc',
      7,
    );
    final ch = s.pack.characters.firstWhere((c) => s.canStart(c.id, 'street'));
    expect(s.startSkit(ch.id, 'street'), isTrue);
    var closed = 0;
    await tester.pumpWidget(_app(DialogueView(session: s, locale: 'en', onClose: () => closed++)));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(focusOn(find.byType(InkWell).first), isTrue);
    await pad.nav(tester, 'down');
    expect(focusOn(find.byType(InkWell).at(1)), isTrue);
    final before = (s.state.beat, s.state.skit);
    await pad.press(tester, 'a');
    expect((s.state.beat, s.state.skit), isNot(before));
    await pad.press(tester, 'menu');
    expect(closed, 1);
  }, skip: !npcFile.existsSync());
}
