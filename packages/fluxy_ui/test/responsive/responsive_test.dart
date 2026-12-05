import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxy_ui/fluxy_ui.dart';

Future<void> setWidth(
  WidgetTester t,
  double width, [
  double height = 800,
]) async {
  t.view.physicalSize = Size(width, height);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

Widget probe(Widget Function(BuildContext) build) => Directionality(
  textDirection: TextDirection.ltr,
  child: Builder(builder: build),
);

void main() {
  test('default breakpoints', () {
    const b = ScreenBreakpoints();
    expect(b.typeFor(299), ScreenType.watch);
    expect(b.typeFor(300), ScreenType.phone);
    expect(b.typeFor(599), ScreenType.phone);
    expect(b.typeFor(600), ScreenType.tablet);
    expect(b.typeFor(1199), ScreenType.tablet);
    expect(b.typeFor(1200), ScreenType.desktop);
  });

  testWidgets('screenType follows the window and rebuilds on resize', (
    t,
  ) async {
    await setWidth(t, 400);
    ScreenType? seen;
    var builds = 0;
    await t.pumpWidget(
      probe((c) {
        builds++;
        seen = c.screenType;
        return const SizedBox();
      }),
    );
    expect(seen, ScreenType.phone);

    t.view.physicalSize = const Size(1300, 800);
    await t.pump();
    expect(seen, ScreenType.desktop);
    expect(builds, 2);
  });

  testWidgets('responsive() falls back to smaller, then larger', (t) async {
    await setWidth(t, 400); // phone
    late List<String> got;
    await t.pumpWidget(
      probe((c) {
        got = [
          c.responsive(phone: 'p', tablet: 't'),
          c.responsive(tablet: 't', desktop: 'd'), // nothing at or below phone
          c.responsive(watch: 'w', desktop: 'd'), // phone missing: watch
        ];
        return const SizedBox();
      }),
    );
    expect(got, ['p', 't', 'w']);
  });

  testWidgets('ScreenTypeBuilder picks the builder for the window', (t) async {
    await setWidth(t, 800); // tablet
    await t.pumpWidget(
      probe(
        (_) => ScreenTypeBuilder(
          phone: (_) => const Text('phone'),
          desktop: (_) => const Text('desktop'),
        ),
      ),
    );
    expect(find.text('phone'), findsOneWidget); // no tablet: the phone one

    t.view.physicalSize = const Size(1400, 800);
    await t.pump();
    expect(find.text('desktop'), findsOneWidget);
  });

  testWidgets('ScreenBreakpointsScope changes the breakpoints below it', (
    t,
  ) async {
    await setWidth(t, 700);
    late ScreenType inside, outside;
    await t.pumpWidget(
      probe((c) {
        outside = c.screenType;
        return ScreenBreakpointsScope(
          breakpoints: const ScreenBreakpoints(tablet: 720, desktop: 1000),
          child: Builder(
            builder: (c) {
              inside = c.screenType;
              return const SizedBox();
            },
          ),
        );
      }),
    );
    expect(outside, ScreenType.tablet);
    expect(inside, ScreenType.phone);
  });

  testWidgets('hp / wp are percents of the window', (t) async {
    await setWidth(t, 400, 1000);
    late double h, w;
    await t.pumpWidget(
      probe((c) {
        h = c.hp(50);
        w = c.wp(25);
        return const SizedBox();
      }),
    );
    expect(h, 500);
    expect(w, 100);
  });
}
