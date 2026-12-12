import 'dart:io';

import 'package:feed_hub/feed_hub.dart' hide Navigator;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/booths/booths_layer.dart';
import 'package:metropole/phone/feed_screen.dart';
import 'package:mg_api/mg_api.dart' show ArtImage, HostBust;
import 'package:shared_gen/shared_gen.dart';

/// Feed card gestures (specs/phone.md v5, v10 ring) on the [FeedPager] with plain test cards, and the
/// card layout on a narrow and a wide (landscape) feed.
void main() {
  final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
  final ph = tuning.phone;
  FeedCandidate cand(String spot) => FeedCandidate(
    spot: spot,
    game: 'dama',
    engine: 'board',
    local: false,
    district: '',
    distDm: 9000,
    visits: 0,
    landmark: false,
  );

  group('gesture maths', () {
    test('axis lock after feed_axis_lock_px by the larger component', () {
      final l = ph.feedAxisLockPx;
      expect(feedLockAxis(l - 1, -(l - 1), l), isNull);
      expect(feedLockAxis(3, -l, l), FeedAxis.vertical);
      expect(feedLockAxis(-l - 1, l, l), FeedAxis.horizontal);
    });

    test('release velocity over the last feed_velocity_ms', () {
      final w = ph.feedVelocityMs.toDouble();
      final s = [(t: 0.0, p: 0.0), (t: 1000 - w - 1, p: -500.0), (t: 1000 - w, p: -100.0), (t: 1000.0, p: -200.0)];
      expect(feedReleaseVelocity(s, ph.feedVelocityMs), closeTo(-100 * 1000 / w, 1e-9));
      expect(feedReleaseVelocity(const [], ph.feedVelocityMs), 0);
    });

    test('rubber band, vertical and sideways release, tilt and hint', () {
      const h = 800.0;
      expect(feedStripOffset(-120, false, true, ph), -120);
      expect(feedStripOffset(120, false, true, ph), closeTo(120 * ph.feedRubber, 1e-9));
      final far = h * ph.feedCommitPct / 100 + 1, near = far - 2;
      expect(feedVerticalRelease(-far, 0, h, true, true, ph), FeedOp.next);
      expect(feedVerticalRelease(far, 0, h, true, true, ph), FeedOp.prev);
      expect(feedVerticalRelease(-near, 0, h, true, true, ph), isNull);
      expect(feedVerticalRelease(-near, -ph.feedFlickPxS - 1, h, true, true, ph), FeedOp.next);
      expect(feedVerticalRelease(far, ph.feedFlickPxS + 1, h, false, true, ph), isNull);
      expect(feedSideRelease(ph.swipePx + 1, 0, ph), FeedOp.accept);
      expect(feedSideRelease(-ph.swipePx - 1, 0, ph), FeedOp.less);
      expect(feedSideRelease(ph.swipePx - 1, 0, ph), isNull);
      expect(feedSideRelease(5, -ph.feedFlickPxS - 1, ph), isNull);
      expect(feedTiltDeg(400, 400, ph), closeTo(ph.feedTiltDeg, 1e-9));
      expect(feedHintOpacity(ph.swipePx / 2, ph), closeTo(0.5, 1e-9));
      expect(feedHintOpacity(-3 * ph.swipePx, ph), 1);
    });

    test('ring neighbours, page pitch, outgoing card, wide card (v10)', () {
      expect(feedRingNeighbours(0, 4), (prev: 3, next: 1));
      expect(feedRingNeighbours(3, 4), (prev: 2, next: 0));
      expect(feedRingNeighbours(0, 1), isNull);
      final p = feedPagePitch(600, ph);
      expect(p, 600 + ph.feedGapPx);
      expect(feedOutgoing(0, p, ph), (scale: 1.0, dim: 0.0));
      expect(feedOutgoing(-p / 2, p, ph).scale, closeTo(1 - (100 - ph.feedScalePct) / 200, 1e-9));
      expect(feedOutgoing(2 * p, p, ph), (scale: ph.feedScalePct / 100, dim: 1.0));
      expect(feedWideCard(460, 300), isTrue);
      expect(feedWideCard(400, 700), isFalse);
      expect(feedWideCard(0, 0), isFalse);
    });
  });

  group('FeedPager', () {
    late FeedRules rules;
    late FeedState state;
    late List<FeedOp> ops;

    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) => FeedPager(
              state: state,
              tuning: ph,
              goLabel: 'GO',
              lessLabel: 'LESS',
              onAction: (op) {
                ops.add(op);
                setState(() => state = rules.apply(state, op));
              },
              card: (s, at) => ColoredBox(
                color: Colors.purple,
                child: Center(child: Text('card $at${s.liked.contains(s.deck[at].spot) ? ' liked' : ''}')),
              ),
              done: () => const Center(child: Text('done')),
            ),
          ),
        ),
      );
    }

    setUp(() {
      rules = FeedRules();
      state = rules.deal(
        FeedConfig.fromTuning(
          tuning.feed,
          [
            for (final s in ['a', 'b', 'c']) cand(s),
          ],
          {},
          [],
        ),
        4,
      );
      ops = [];
    });

    testWidgets('mid-drag shows the current and the next card, release past the threshold commits next', (
      tester,
    ) async {
      await pump(tester);
      final screen = tester.getRect(find.byType(FeedPager));
      expect(tester.getRect(find.text('card 1')).top, greaterThanOrEqualTo(screen.bottom));
      final g = await tester.startGesture(screen.center);
      await g.moveBy(const Offset(0, -20));
      await g.moveBy(const Offset(0, -180));
      await tester.pump();
      Rect page(String t) => tester.getRect(find.ancestor(of: find.text(t), matching: find.byType(ColoredBox)).first);
      final cur = page('card 0'), next = page('card 1').intersect(screen);
      // Both cards are on screen: the next one follows the finger 1:1 a gap below the current one,
      // which shrinks and dims while it leaves (v10).
      expect(next.top, closeTo(screen.bottom + ph.feedGapPx - 200, 0.5));
      expect(cur.height, lessThan(screen.height));
      expect(cur.bottom, lessThan(next.top));
      await g.moveBy(Offset(0, -screen.height * ph.feedCommitPct / 100));
      await g.up();
      await tester.pumpAndSettle();
      expect(ops, [FeedOp.next]);
      expect(state.at, 1);
      expect(screen.contains(tester.getRect(find.text('card 1')).center), isTrue);
    });

    Future<void> swipe(WidgetTester tester, double dy) async {
      final screen = tester.getRect(find.byType(FeedPager));
      final g = await tester.startGesture(screen.center);
      await g.moveBy(Offset(0, dy.sign * 20));
      await g.moveBy(Offset(0, dy.sign * (screen.height * ph.feedCommitPct / 100 + 10)));
      await g.up();
      await tester.pumpAndSettle();
    }

    testWidgets('drag down goes back (prev), from the first card to the last one (v3 ring)', (tester) async {
      await pump(tester);
      await swipe(tester, 1);
      expect(ops, [FeedOp.prev]);
      expect(state.at, 2);
      await swipe(tester, 1);
      expect(state.at, 1);
      final screen = tester.getRect(find.byType(FeedPager));
      expect(screen.contains(tester.getRect(find.text('card 1')).center), isTrue);
    });

    testWidgets('swiping up past the last card shows the first again, never feedDone (v3)', (tester) async {
      await pump(tester);
      for (var i = 0; i < 4; i++) {
        await swipe(tester, -1);
      }
      expect(ops, List.filled(4, FeedOp.next));
      expect(state.at, 1);
      expect(state.over, isFalse);
      expect(find.text('done'), findsNothing);
    });

    testWidgets('a deck of one rubber-bands both ways', (tester) async {
      state = rules.deal(FeedConfig.fromTuning(tuning.feed, [cand('a')], {}, []), 4);
      await pump(tester);
      final screen = tester.getRect(find.byType(FeedPager));
      final g = await tester.startGesture(screen.center);
      await g.moveBy(const Offset(0, 20));
      await g.moveBy(const Offset(0, 300));
      await tester.pump();
      expect(tester.getRect(find.text('card 0')).center.dy - screen.center.dy, closeTo(320 * ph.feedRubber, 0.5));
      await g.up();
      await tester.pumpAndSettle();
      expect(ops, isEmpty);
      expect(tester.getRect(find.text('card 0')).center, screen.center);
    });

    testWidgets('sideways drag tilts with a hint; small moves spring back; past swipe_px = less', (tester) async {
      await pump(tester);
      final screen = tester.getRect(find.byType(FeedPager));
      var g = await tester.startGesture(screen.center);
      await g.moveBy(Offset(ph.swipePx / 2, 0));
      await tester.pump();
      final go = tester.widget<Opacity>(find.ancestor(of: find.text('GO'), matching: find.byType(Opacity)).first);
      expect(go.opacity, closeTo(0.5, 1e-6));
      await g.up();
      await tester.pumpAndSettle();
      expect(ops, isEmpty);

      g = await tester.startGesture(screen.center);
      await g.moveBy(Offset(-ph.swipePx - 20, 0));
      await g.up();
      await tester.pumpAndSettle();
      expect(ops, [FeedOp.less]);
      // v3: only a confirmed card leaves the deck; the next one takes its place.
      expect(state.deck, hasLength(2));
      expect(state.at, 0);
      expect(state.over, isFalse);
    });

    testWidgets('double tap likes; the heart stays after going back', (tester) async {
      await pump(tester);
      final screen = tester.getRect(find.byType(FeedPager));
      await tester.tapAt(screen.center);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(screen.center);
      await tester.pump();
      expect(ops, [FeedOp.like]);
      expect(find.text('card 0 liked'), findsOneWidget);
    });
  });

  group('card layout (specs/phone.md v10)', () {
    Future<Rect> bust(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayoutBuilder(
              builder: (context, box) => FeedCardLayout(
                size: box.biggest,
                tuning: ph,
                portrait: (h) => HostBust(path: 'npc/dana_bust.png', height: h, fallback: const SizedBox.expand()),
                info: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 8; i++) const SizedBox(height: 48, child: Text('line')),
                    FilledButton(onPressed: () {}, child: const Text('GO')),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      return tester.getRect(find.byType(ArtImage));
    }

    testWidgets('landscape: the wide card lays the portrait out left over the full height', (tester) async {
      // A landscape phone (specs/gamepad.md 852 × 393): the feed is wider than tall.
      final r = await bust(tester, const Size(852, 393));
      expect(r.height, greaterThan(393 * 0.7));
      expect(r.width, greaterThan(0));
      expect(r.center.dx, lessThan(852 / 2));
      expect(find.text('GO'), findsOneWidget);
    });

    testWidgets('a phone rotated with the feed open gets the wide card (dogfood 0.4.0)', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = FeedRules().deal(FeedConfig.fromTuning(tuning.feed, [cand('a'), cand('b')], {}, []), 4);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LayoutBuilder(
              builder: (context, box) => FeedPager(
                state: state,
                tuning: ph,
                onAction: (_) {},
                goLabel: 'go',
                lessLabel: 'less',
                done: () => const SizedBox(),
                card: (s, at) => FeedCardLayout(
                  size: box.biggest,
                  tuning: ph,
                  portrait: (h) => HostBust(path: 'npc/dana_bust.png', height: h, fallback: const SizedBox.expand()),
                  info: const SizedBox(height: 420, child: Text('info')),
                ),
              ),
            ),
          ),
        ),
      );
      tester.view.physicalSize = const Size(852, 393);
      await tester.pump();
      expect(tester.takeException(), isNull);
      for (final e in find.byType(ArtImage).evaluate()) {
        expect(e.size!.height, greaterThan(393 * 0.7));
      }
    });

    for (final size in const [Size(852, 393), Size(667, 375), Size(393, 852)]) {
      testWidgets('booth offer fits ${size.width.toInt()} × ${size.height.toInt()}: bust and both buttons', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BoothOfferCard(
                title: 'Piazza Navona',
                bust: 'npc/dana_bust.png',
                text: 'Hello, this is Dana. Finish the game at the long named place today and get a bonus of 150.',
                goLabel: 'GO',
                skipLabel: 'SKIP',
                onGo: () {},
                onSkip: () {},
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(ArtImage)).height, greaterThan(60));
        expect(tester.getRect(find.byType(OutlinedButton)).bottom, lessThan(size.height));
      });
    }

    testWidgets('portrait: tall text never squeezes the portrait below feed_host_min_pct', (tester) async {
      final r = await bust(tester, const Size(360, 520));
      expect(r.height, greaterThanOrEqualTo((520 - 2 * Tokens.spaceLg) * ph.feedHostMinPct / 100 - 1));
      expect(r.top, lessThan(520 / 2));
    });
  });
}
