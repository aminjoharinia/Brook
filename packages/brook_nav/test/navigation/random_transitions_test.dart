// randomTransitions of the app: another transition for each page.
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageScaffold;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Own extends CustomTransition {
  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}

void main() {
  tearDown(Brook.reset);

  const some = [Transition.star, Transition.cube, Transition.fadeIn];

  final pages = [
    BrookPage(
      name: '/',
      page: () => const Scaffold(body: Text('home')),
    ),
    BrookPage(
      name: '/a',
      page: () => const Scaffold(body: Text('a')),
    ),
    BrookPage(
      name: '/own',
      transition: Transition.zoom,
      page: () => const Scaffold(body: Text('own')),
    ),
    BrookPage(
      name: '/custom',
      customTransition: _Own(),
      page: () => const Scaffold(body: Text('custom')),
    ),
    BrookPage(
      name: '/dialog',
      fullscreenDialog: true,
      page: () => const Scaffold(body: Text('dialog')),
    ),
  ];

  Future<void> pump(
    WidgetTester t,
    List<Transition>? random, {
    Transition? also,
    CustomTransition? custom,
    Duration? duration,
  }) async {
    await t.pumpWidget(
      BrookApp(
        randomTransitions: random,
        defaultTransition: also,
        customTransition: custom,
        transitionDuration: duration,
        getPages: pages,
      ),
    );
    await t.pumpAndSettle();
  }

  BrookPageRoute<dynamic> routeOf(WidgetTester t, String s) =>
      ModalRoute.of(t.element(find.text(s)))! as BrookPageRoute<dynamic>;

  /// Opens a page [times] times, and what it opened with.
  Future<List<Transition?>> open(
    WidgetTester t,
    void Function() go, {
    int times = 40,
  }) async {
    final seen = <Transition?>[];
    for (var i = 0; i < times; i++) {
      go();
      await t.pumpAndSettle();
      seen.add(routeOf(t, 'a').transition);
      Brook.back();
      await t.pumpAndSettle();
      expect(find.text('a'), findsNothing);
    }
    return seen;
  }

  void expectMixed(List<Transition?> seen) {
    expect(seen.toSet(), some.toSet());
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], isNot(seen[i - 1]));
    }
  }

  testWidgets('named pages: only those of the list, never twice in a row', (
    t,
  ) async {
    await pump(t, some);
    expectMixed(await open(t, () => Brook.toNamed('/a')));
  });

  testWidgets('Brook.to, over the other options of the app', (t) async {
    await pump(t, some, also: Transition.zoom, custom: _Own());
    expectMixed(
      await open(t, () => Brook.to(() => const Scaffold(body: Text('a')))),
    );
  });

  testWidgets('goes back the way it came, also after another page', (t) async {
    await pump(t, some);
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    final route = routeOf(t, 'a');
    final came = route.transition;
    Brook.toNamed('/own');
    await t.pumpAndSettle();
    Brook.back();
    await t.pumpAndSettle();
    expect(routeOf(t, 'a'), same(route));
    expect(route.transition, came);
  });

  testWidgets('takes the time that suits the one picked', (t) async {
    await pump(t, const [Transition.star]);
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    expect(routeOf(t, 'a').transition, Transition.star);
    final star = routeOf(t, 'a').transitionDuration;
    expect(star, greaterThan(const Duration(milliseconds: 300)));
    // One alone is used each time.
    expect((await _reopen(t, routeOf)).transition, Transition.star);
  });

  testWidgets("the app's transitionDuration wins", (t) async {
    const duration = Duration(milliseconds: 120);
    await pump(t, some, duration: duration);
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    expect(routeOf(t, 'a').transitionDuration, duration);
  });

  testWidgets('pages with their own keep it', (t) async {
    await pump(t, some);
    for (final (name, own) in [
      ('own', Transition.zoom),
      ('custom', null),
      ('dialog', null),
    ]) {
      Brook.toNamed('/$name');
      await t.pumpAndSettle();
      expect(routeOf(t, name).transition, own, reason: name);
    }
    Brook.to(
      () => const Scaffold(body: Text('b')),
      transition: Transition.size,
    );
    await t.pumpAndSettle();
    expect(routeOf(t, 'b').transition, Transition.size);
  });

  testWidgets('an empty list is as none', (t) async {
    await pump(t, const [], also: Transition.zoom);
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    expect(routeOf(t, 'a').transition, isNull);
    expect(Brook.defaultTransition, Transition.zoom);
  });

  testWidgets('in BrookCupertinoApp too', (t) async {
    await t.pumpWidget(
      BrookCupertinoApp(
        randomTransitions: const [Transition.cube],
        getPages: [
          for (final name in ['/', '/a'])
            BrookPage(
              name: name,
              page: () => CupertinoPageScaffold(
                child: Text(name == '/' ? 'home' : 'a'),
              ),
            ),
        ],
      ),
    );
    await t.pumpAndSettle();
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    expect(routeOf(t, 'a').transition, Transition.cube);
  });

  test('all has every transition but the three without a motion', () {
    expect(
      Transition.all.toSet(),
      {...Transition.values}..removeAll([
        Transition.noTransition,
        Transition.native,
        Transition.cupertinoDialog,
      ]),
    );
    expect(Transition.all.toSet().length, Transition.all.length);
  });

  testWidgets('all of them open and go back', (t) async {
    await pump(t, Transition.all);
    final seen = await open(t, () => Brook.toNamed('/a'), times: 120);
    expect(seen.toSet().length, greaterThan(15));
    expect(t.takeException(), isNull);
  });
}

Future<BrookPageRoute<dynamic>> _reopen(
  WidgetTester t,
  BrookPageRoute<dynamic> Function(WidgetTester, String) routeOf,
) async {
  Brook.back();
  await t.pumpAndSettle();
  Brook.toNamed('/a');
  await t.pumpAndSettle();
  return routeOf(t, 'a');
}
