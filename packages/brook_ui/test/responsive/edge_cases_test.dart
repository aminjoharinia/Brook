// Edge cases of the responsive helpers: boundaries, custom and nested
// breakpoints, rebuild rules, asserts and MediaQuery overrides.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brook_ui/brook_ui.dart';

void setSize(WidgetTester t, double width, [double height = 800]) {
  t.view.physicalSize = Size(width, height);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

Widget ltr(Widget child) =>
    Directionality(textDirection: TextDirection.ltr, child: child);

void main() {
  group('ScreenBreakpoints', () {
    test('fractional widths just under a boundary stay below it', () {
      const b = ScreenBreakpoints();
      expect(b.typeFor(299.99), ScreenType.watch);
      expect(b.typeFor(599.99), ScreenType.phone);
      expect(b.typeFor(1199.99), ScreenType.tablet);
      expect(b.typeFor(0), ScreenType.watch);
      expect(b.typeFor(double.infinity), ScreenType.desktop);
    });

    test('custom breakpoints', () {
      const b = ScreenBreakpoints(phone: 200, tablet: 700, desktop: 1000);
      expect(b.typeFor(250), ScreenType.phone);
      expect(b.typeFor(699), ScreenType.phone);
      expect(b.typeFor(700), ScreenType.tablet);
      expect(b.typeFor(1000), ScreenType.desktop);
    });

    test('equal breakpoints skip a type', () {
      const b = ScreenBreakpoints(phone: 0, tablet: 600, desktop: 600);
      expect(b.typeFor(0), ScreenType.phone);
      expect(b.typeFor(599), ScreenType.phone);
      expect(b.typeFor(600), ScreenType.desktop);
    });

    test('value equality and hash', () {
      expect(const ScreenBreakpoints(), ScreenBreakpoints(tablet: 600));
      expect(
        const ScreenBreakpoints().hashCode,
        ScreenBreakpoints(tablet: 600).hashCode,
      );
      expect(const ScreenBreakpoints(), isNot(ScreenBreakpoints(tablet: 700)));
    });

    test('out-of-order breakpoints are rejected', () {
      expect(
        () => ScreenBreakpoints(phone: 700, tablet: 600),
        throwsAssertionError,
      );
      expect(
        () => ScreenBreakpoints(tablet: 1300, desktop: 1200),
        throwsAssertionError,
      );
    });
  });

  group('ScreenBreakpointsScope', () {
    testWidgets('the nearest scope wins', (t) async {
      setSize(t, 500);
      late ScreenType outer, inner;
      await t.pumpWidget(
        ltr(
          ScreenBreakpointsScope(
            breakpoints: const ScreenBreakpoints(tablet: 400),
            child: Column(
              children: [
                Builder(
                  builder: (c) {
                    outer = c.screenType;
                    return const SizedBox();
                  },
                ),
                ScreenBreakpointsScope(
                  breakpoints: const ScreenBreakpoints(
                    tablet: 450,
                    desktop: 480,
                  ),
                  child: Builder(
                    builder: (c) {
                      inner = c.screenType;
                      return const SizedBox();
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(outer, ScreenType.tablet);
      expect(inner, ScreenType.desktop);
    });

    testWidgets('equal new breakpoints do not rebuild dependents', (t) async {
      setSize(t, 500);
      var builds = 0;
      final child = Builder(
        builder: (c) {
          builds++;
          c.screenType;
          return const SizedBox();
        },
      );
      Widget scope(ScreenBreakpoints b) =>
          ltr(ScreenBreakpointsScope(breakpoints: b, child: child));

      await t.pumpWidget(scope(const ScreenBreakpoints()));
      // ignore: prefer_const_constructors
      await t.pumpWidget(scope(ScreenBreakpoints()));
      expect(builds, 1);

      await t.pumpWidget(scope(const ScreenBreakpoints(tablet: 450)));
      expect(builds, 2);
    });

    testWidgets('new breakpoints that change the type rebuild', (t) async {
      setSize(t, 500);
      late ScreenType seen;
      final child = Builder(
        builder: (c) {
          seen = c.screenType;
          return const SizedBox();
        },
      );
      await t.pumpWidget(
        ltr(
          ScreenBreakpointsScope(
            breakpoints: const ScreenBreakpoints(),
            child: child,
          ),
        ),
      );
      expect(seen, ScreenType.phone);
      await t.pumpWidget(
        ltr(
          ScreenBreakpointsScope(
            breakpoints: const ScreenBreakpoints(tablet: 500),
            child: child,
          ),
        ),
      );
      expect(seen, ScreenType.tablet);
    });
  });

  group('MediaQuery', () {
    testWidgets('a nested MediaQuery (a split pane) is what counts', (t) async {
      setSize(t, 1400);
      late ScreenType seen;
      late double wp;
      await t.pumpWidget(
        ltr(
          Builder(
            builder: (outer) => MediaQuery(
              data: MediaQuery.of(outer).copyWith(size: const Size(500, 800)),
              child: Builder(
                builder: (c) {
                  seen = c.screenType;
                  wp = c.wp(10);
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      );
      expect(seen, ScreenType.phone);
      expect(wp, 50);
    });

    testWidgets('a height change rebuilds (sizeOf), the type stays', (t) async {
      setSize(t, 500, 800);
      final seen = <ScreenType>[];
      await t.pumpWidget(
        ltr(
          Builder(
            builder: (c) {
              seen.add(c.screenType);
              return const SizedBox();
            },
          ),
        ),
      );
      t.view.physicalSize = const Size(500, 600);
      await t.pump();
      expect(seen, [ScreenType.phone, ScreenType.phone]);
    });

    testWidgets('a padding change does not rebuild screenType readers', (
      t,
    ) async {
      setSize(t, 500);
      var builds = 0;
      // One child instance, so only a dependency change can rebuild it.
      final child = Builder(
        builder: (c) {
          builds++;
          c.screenType;
          return const SizedBox();
        },
      );
      Widget app(EdgeInsets padding) => ltr(
        Builder(
          builder: (outer) => MediaQuery(
            data: MediaQuery.of(outer).copyWith(padding: padding),
            child: child,
          ),
        ),
      );
      await t.pumpWidget(app(EdgeInsets.zero));
      await t.pumpWidget(app(const EdgeInsets.only(top: 40)));
      expect(builds, 1, reason: 'reads MediaQuery.sizeOf only');
    });

    testWidgets('hp / wp take fractions and zero', (t) async {
      setSize(t, 400, 1000);
      late BuildContext ctx;
      await t.pumpWidget(
        ltr(
          Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(ctx.hp(12.5), 125);
      expect(ctx.wp(0), 0);
      expect(ctx.wp(100), 400);
    });
  });

  group('responsive / ScreenTypeBuilder', () {
    testWidgets('every type gets its own value when all are given', (t) async {
      for (final (width, expected) in [
        (100.0, 'w'),
        (400.0, 'p'),
        (800.0, 't'),
        (1300.0, 'd'),
      ]) {
        setSize(t, width);
        late String seen;
        await t.pumpWidget(
          ltr(
            Builder(
              builder: (c) {
                seen = c.responsive(
                  watch: 'w',
                  phone: 'p',
                  tablet: 't',
                  desktop: 'd',
                );
                return const SizedBox();
              },
            ),
          ),
        );
        expect(seen, expected, reason: 'width $width');
      }
    });

    testWidgets('only a desktop value is used everywhere', (t) async {
      setSize(t, 100);
      late int seen;
      await t.pumpWidget(
        ltr(
          Builder(
            builder: (c) {
              seen = c.responsive(desktop: 4);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(seen, 4);
    });

    testWidgets('responsive() with no value asserts', (t) async {
      setSize(t, 400);
      Object? error;
      await t.pumpWidget(
        ltr(
          Builder(
            builder: (c) {
              try {
                c.responsive<int>();
              } catch (e) {
                error = e;
              }
              return const SizedBox();
            },
          ),
        ),
      );
      expect(error, isA<AssertionError>());
    });

    test('ScreenTypeBuilder with no builder asserts', () {
      expect(() => ScreenTypeBuilder(), throwsAssertionError);
    });

    testWidgets('ScreenTypeBuilder switches builders on resize', (t) async {
      setSize(t, 400);
      await t.pumpWidget(
        ltr(
          ScreenTypeBuilder(
            phone: (_) => const Text('list'),
            tablet: (_) => const Text('split'),
          ),
        ),
      );
      expect(find.text('list'), findsOneWidget);

      t.view.physicalSize = const Size(1300, 800);
      await t.pump();
      expect(find.text('split'), findsOneWidget, reason: 'desktop falls back');

      t.view.physicalSize = const Size(200, 800);
      await t.pump();
      expect(find.text('list'), findsOneWidget, reason: 'watch falls back up');
    });
  });
}
