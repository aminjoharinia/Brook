// The swipe back (iOS): it closes the page under the finger, whatever else
// is going on.
import 'dart:async';

import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget text(String s) => Scaffold(body: Center(child: Text(s)));

BrookPage page(String name) => BrookPage(
  name: '/$name',
  popGesture: true,
  transition: Transition.cupertino,
  page: () => text(name),
);

void main() {
  tearDown(Brook.reset);

  Future<void> pump(WidgetTester t, List<BrookPage> pages) async {
    await t.pumpWidget(
      BrookApp.router(
        getPages: [
          BrookPage(name: '/', page: () => text('home')),
          ...pages,
        ],
      ),
    );
    await t.pumpAndSettle();
  }

  Future<TestGesture> drag(WidgetTester t, {int steps = 6}) async {
    final gesture = await t.startGesture(const Offset(5, 300));
    for (var i = 0; i < steps; i++) {
      await gesture.moveBy(const Offset(100, 0));
      await t.pump();
    }
    return gesture;
  }

  Future<void> swipe(WidgetTester t, {int steps = 6}) async {
    await (await drag(t, steps: steps)).up();
    await t.pumpAndSettle();
  }

  String current() => Brook.rootController.rootDelegate.routing.current;

  bool swiping(WidgetTester t, String shown) =>
      Navigator.of(t.element(find.text(shown))).userGestureInProgress;

  testWidgets('closes the page, and completes its future', (t) async {
    await pump(t, [page('a')]);
    var done = false;
    Brook.toNamed('/a')!.then((_) => done = true);
    await t.pumpAndSettle();
    await swipe(t);
    expect(find.text('a'), findsNothing);
    expect(current(), '/');
    expect(done, isTrue);
    expect(swiping(t, 'home'), isFalse);
  });

  testWidgets('a short one leaves the page where it was', (t) async {
    await pump(t, [page('a')]);
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    await swipe(t, steps: 2);
    expect(t.getCenter(find.text('a')).dx, 400);
    expect(current(), '/a');
  });

  testWidgets('with a snackbar open, closes the page', (t) async {
    await pump(t, [page('a')]);
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    Brook.snackbar('title', 'message');
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await swipe(t);
    expect(find.text('a'), findsNothing);
    expect(current(), '/');
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('cancels a page waiting for its redirect, and closes this one', (
    t,
  ) async {
    final gate = Completer<String?>();
    await pump(t, [
      page('a'),
      BrookPage(
        name: '/slow',
        redirect: (_) => gate.future,
        page: () => text('slow'),
      ),
    ]);
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    Brook.toNamed('/slow');
    await t.pump();
    await swipe(t);
    expect(find.text('a'), findsNothing);
    expect(current(), '/');
    gate.complete(null);
    await t.pumpAndSettle();
    expect(current(), '/');
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a page replaced during a swipe: later ones still work', (
    t,
  ) async {
    await pump(t, [page('a'), page('b'), page('c')]);
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    final gesture = await drag(t, steps: 3);
    Brook.offAllNamed('/b');
    await t.pumpAndSettle();
    await gesture.up();
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(swiping(t, 'b'), isFalse);

    Brook.toNamed('/c');
    await t.pumpAndSettle();
    await swipe(t);
    expect(find.text('c'), findsNothing);
    expect(current(), '/b');
  });

  testWidgets('a page replaced while it slides back: later ones still work', (
    t,
  ) async {
    await pump(t, [page('a'), page('b')]);
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    await (await drag(t, steps: 2)).up();
    await t.pump(const Duration(milliseconds: 20));
    Brook.offAllNamed('/b');
    await t.pumpAndSettle();
    expect(swiping(t, 'b'), isFalse);
  });

  testWidgets('a page closed by code during a swipe closes', (t) async {
    await pump(t, [page('a')]);
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    final gesture = await drag(t, steps: 2);
    Brook.back();
    await t.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(-20, 0));
    await t.pump();
    await gesture.up();
    await t.pumpAndSettle();
    expect(find.text('a'), findsNothing);
    expect(current(), '/');
    expect(swiping(t, 'home'), isFalse);
  });

  testWidgets('a page opened during a swipe stays', (t) async {
    await pump(t, [page('a'), page('b')]);
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    final gesture = await drag(t);
    Brook.toNamed('/b');
    await t.pumpAndSettle();
    await gesture.up();
    await t.pumpAndSettle();
    expect(current(), '/b');
    expect(t.getCenter(find.text('b')).dx, 400);
    Brook.back();
    await t.pumpAndSettle();
    expect(t.getCenter(find.text('a')).dx, 400);
  });

  group('nested pages', () {
    List<BrookPage> shell() => [
      BrookPage(
        name: '/shell',
        popGesture: true,
        participatesInRootNavigator: true,
        transition: Transition.cupertino,
        page: () => Scaffold(body: BrookRouterOutlet(parent: '/shell')),
        children: [
          BrookPage(
            name: '/list',
            popGesture: true,
            transition: Transition.cupertino,
            page: () => text('list'),
            children: [page('item')],
          ),
          page('other'),
        ],
      ),
    ];

    testWidgets('in the outlet, goes to the page under it', (t) async {
      await pump(t, shell());
      // The only entry: the shell itself has nothing to go back to.
      Brook.offAllNamed('/shell/list/item');
      await t.pumpAndSettle();
      expect(find.text('item'), findsOneWidget);
      await swipe(t);
      expect(current(), '/shell/list');
      expect(find.text('item'), findsNothing);
      expect(t.getCenter(find.text('list')).dx, 400);
    });

    testWidgets('with a page under the shell, still goes to the list first', (
      t,
    ) async {
      await pump(t, shell());
      Brook.toNamed('/shell/list');
      await t.pumpAndSettle();
      Brook.toNamed('/shell/list/item');
      await t.pumpAndSettle();
      await swipe(t);
      expect(current(), '/shell/list');
      expect(find.text('item'), findsNothing);
      expect(t.getCenter(find.text('list')).dx, 400);
      // Nothing left in the outlet: now the shell goes.
      await swipe(t);
      expect(current(), '/');
      expect(find.text('list'), findsNothing);
      expect(t.getCenter(find.text('home')).dx, 400);
    });

    testWidgets('a PopScope in the outlet keeps the shell too', (t) async {
      await pump(t, [
        BrookPage(
          name: '/shell',
          popGesture: true,
          participatesInRootNavigator: true,
          transition: Transition.cupertino,
          page: () => Scaffold(body: BrookRouterOutlet(parent: '/shell')),
          children: [
            BrookPage(
              name: '/list',
              page: () => text('list'),
              children: [
                BrookPage(
                  name: '/form',
                  popGesture: true,
                  page: () => PopScope(canPop: false, child: text('form')),
                ),
              ],
            ),
          ],
        ),
      ]);
      Brook.toNamed('/shell/list/form');
      await t.pumpAndSettle();
      await swipe(t);
      expect(current(), '/shell/list/form');
      expect(t.getCenter(find.text('form')).dx, 400);
    });

    testWidgets('of the shell itself, goes to the page under the shell', (
      t,
    ) async {
      await pump(t, shell());
      Brook.toNamed('/shell/list');
      await t.pumpAndSettle();
      Brook.toNamed('/shell/other');
      await t.pumpAndSettle();
      await swipe(t);
      expect(current(), '/');
      expect(find.text('other'), findsNothing);
      expect(t.getCenter(find.text('home')).dx, 400);
    });
  });
}
