// Transition.tapReveal, liquid and depth.
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const motions = [Transition.tapReveal, Transition.liquid, Transition.depth];

void main() {
  tearDown(Brook.reset);

  Widget screen(String s, {VoidCallback? onTap}) => Scaffold(
    body: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(child: Text(s)),
    ),
  );

  Future<void> pump(
    WidgetTester t,
    Transition transition, {
    Alignment? alignment,
    Duration? duration,
    TextDirection? direction,
    Transition? homeTransition,
  }) async {
    await t.pumpWidget(
      BrookApp(
        transitionDuration: duration,
        textDirection: direction,
        getPages: [
          BrookPage(
            name: '/',
            transition: homeTransition,
            page: () => screen('home', onTap: () => Brook.toNamed('/a')),
          ),
          BrookPage(
            name: '/a',
            transition: transition,
            alignment: alignment,
            popGesture: true,
            page: () => screen('a'),
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
  }

  ModalRoute<Object?> routeOf(WidgetTester t, String s) =>
      ModalRoute.of(t.element(find.text(s)))!;

  /// Whether page a is drawn at [place] (its clip lets it through).
  bool shows(WidgetTester t, Offset place) {
    final clip = t.renderObject<RenderClipPath>(
      find.ancestor(of: find.text('a'), matching: find.byType(ClipPath)).first,
    );
    return clip.clipper!.getClip(clip.size).contains(place);
  }

  Alignment origin(WidgetTester t) =>
      t.widget<TapRevealTransition>(find.byType(TapRevealTransition)).origin;

  for (final motion in motions) {
    testWidgets('$motion ends with the page in place, and goes back', (
      t,
    ) async {
      await pump(t, motion);
      final home = t.getRect(find.text('home'));
      await t.tapAt(const Offset(700, 500));
      await t.pump();
      await t.pump(const Duration(milliseconds: 150));
      expect(routeOf(t, 'a').animation!.isAnimating, isTrue);
      await t.pumpAndSettle();
      expect(t.getCenter(find.text('a')).dx, 400);
      expect(
        t.getRect(find.byType(Scaffold)),
        const Rect.fromLTWH(0, 0, 800, 600),
      );
      Brook.back();
      await t.pump();
      await t.pump(const Duration(milliseconds: 150));
      await t.pumpAndSettle();
      expect(find.text('a'), findsNothing);
      expect(t.getRect(find.text('home')), home);
      expect(t.takeException(), isNull);
    });

    testWidgets('$motion follows a swipe back', (t) async {
      await pump(t, motion);
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      final gesture = await t.startGesture(const Offset(5, 300));
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(100, 0));
        await t.pump();
      }
      // As far as the finger, not along the curve.
      final value = routeOf(t, 'a').animation!.value;
      final shown = switch (motion) {
        Transition.tapReveal =>
          t
              .widget<TapRevealTransition>(find.byType(TapRevealTransition))
              .progress,
        Transition.liquid =>
          t.widget<LiquidTransition>(find.byType(LiquidTransition)).progress,
        _ => t.widget<DepthTransition>(find.byType(DepthTransition)).progress,
      };
      expect(value, lessThan(.5));
      expect(shown, value);
      await gesture.up();
      await t.pumpAndSettle();
      expect(find.text('a'), findsNothing);
      expect(t.getCenter(find.text('home')), const Offset(400, 300));
    });

    testWidgets('$motion as the default of the app, with Brook.to', (t) async {
      await t.pumpWidget(
        BrookApp(defaultTransition: motion, home: screen('home')),
      );
      await t.pumpAndSettle();
      Brook.to(() => screen('b'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      // Longer than the 300 ms of the others.
      expect(routeOf(t, 'b').animation!.isAnimating, isTrue);
      await t.pumpAndSettle();
      expect(find.text('b'), findsOneWidget);
    });

    testWidgets('$motion keeps the state of the page under it', (t) async {
      var inits = 0;
      await t.pumpWidget(
        BrookApp(
          getPages: [
            BrookPage(name: '/', page: () => _Counted(() => inits++)),
            BrookPage(name: '/a', transition: motion, page: () => screen('a')),
          ],
        ),
      );
      await t.pumpAndSettle();
      Brook.toNamed<int>('/a');
      await t.pumpAndSettle();
      Brook.back();
      await t.pumpAndSettle();
      expect(inits, 1);
    });
  }

  group('tapReveal', () {
    testWidgets('opens where the tap was', (t) async {
      await pump(t, Transition.tapReveal);
      await t.tapAt(const Offset(700, 500));
      await t.pump();
      await t.pump(const Duration(milliseconds: 120));
      expect(shows(t, const Offset(700, 500)), isTrue);
      expect(shows(t, const Offset(100, 100)), isFalse);
    });

    testWidgets('leaves the page under it still, on every platform', (t) async {
      await pump(t, Transition.tapReveal);
      final home = t.getRect(find.text('home'));
      Brook.toNamed('/a');
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(t.getRect(find.text('home')), home);
      final fades = t.widgetList<FadeTransition>(
        find.ancestor(
          of: find.text('home'),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(fades.every((fade) => fade.opacity.value == 1), isTrue);
      await t.pumpAndSettle();
    }, variant: TargetPlatformVariant.all());

    testWidgets('opens at the alignment of the page instead', (t) async {
      await pump(t, Transition.tapReveal, alignment: Alignment.topLeft);
      await t.tapAt(const Offset(700, 500));
      await t.pumpAndSettle();
      expect(origin(t), Alignment.topLeft);
    });

    testWidgets('without a tap of its own, opens in the center', (t) async {
      await pump(t, Transition.tapReveal);
      await t.tapAt(const Offset(700, 500));
      await t.pumpAndSettle();
      expect(origin(t).x, closeTo(.75, .01));
      Brook.back();
      await t.pumpAndSettle();
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      expect(origin(t), Alignment.center);
    });

    testWidgets('in an outlet, opens where the tap was on screen', (t) async {
      await t.pumpWidget(
        BrookApp.router(
          initialRoute: '/shell/list',
          getPages: [
            BrookPage(
              name: '/shell',
              participatesInRootNavigator: true,
              page: () => Row(
                children: [
                  const SizedBox(width: 400),
                  Expanded(child: BrookRouterOutlet(parent: '/shell')),
                ],
              ),
              children: [
                BrookPage(
                  name: '/list',
                  page: () => screen(
                    'list',
                    onTap: () => Brook.toNamed('/shell/list/item'),
                  ),
                  children: [
                    BrookPage(
                      name: '/item',
                      transition: Transition.tapReveal,
                      page: () => screen('item'),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
      await t.pumpAndSettle();
      await t.tapAt(const Offset(500, 300));
      await t.pumpAndSettle();
      // A quarter into the outlet, which is 400 wide.
      expect(origin(t).x, closeTo(-.5, .01));
      expect(origin(t).y, closeTo(0, .01));
    });
  });

  group('liquid', () {
    Future<void> half(WidgetTester t) async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 280));
    }

    testWidgets('is ahead at the height of the tap', (t) async {
      await pump(t, Transition.liquid);
      await t.tapAt(const Offset(400, 150));
      await half(t);
      final clip = t.widget<LiquidTransition>(find.byType(LiquidTransition));
      final clipper = LiquidClipper(
        progress: clip.progress,
        crest: (clip.origin.y + 1) / 2,
        fromRight: true,
      );
      expect(clipper.crest, closeTo(.25, .01));
      expect(clipper.coverAt(.25), greaterThan(clipper.coverAt(.9) + .2));
      // The page under it drifts the other way.
      expect(t.getCenter(find.text('home')).dx, lessThan(400));
      await t.pumpAndSettle();
    });

    testWidgets('comes from the left in right-to-left apps', (t) async {
      await pump(t, Transition.liquid, direction: TextDirection.rtl);
      Brook.toNamed('/a');
      await half(t);
      expect(shows(t, const Offset(5, 300)), isTrue);
      expect(shows(t, const Offset(795, 300)), isFalse);
      expect(t.getCenter(find.text('home')).dx, greaterThan(400));
      await t.pumpAndSettle();
    });

    test('covers nothing at 0, everything at 1, and more all the way', () {
      LiquidClipper at(double p) =>
          LiquidClipper(progress: p, crest: .5, fromRight: true);
      const size = Size(300, 600);
      expect(at(0).getClip(size).getBounds().isEmpty, isTrue);
      expect(at(1).getClip(size).getBounds(), Offset.zero & size);
      for (final y in [0.0, .3, .5, 1.0]) {
        expect(at(0).coverAt(y), 0);
        expect(at(1).coverAt(y), closeTo(1, 1e-9));
      }
    });
  });

  testWidgets('depth shrinks the page under it, whatever its own transition', (
    t,
  ) async {
    for (final own in [null, Transition.cupertino, Transition.depth]) {
      await pump(t, Transition.depth, homeTransition: own);
      Brook.toNamed<int>('/a');
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      final home = t.getRect(find.byType(Scaffold).first);
      expect(home.width, lessThan(790), reason: '$own');
      // In place: only smaller, not moved aside as well.
      expect(home.center.dx, closeTo(400, .01), reason: '$own');
      expect(t.getCenter(find.text('a')).dy, greaterThan(300));
      await t.pumpAndSettle();
      Brook.back();
      await t.pumpAndSettle();
    }
  });

  testWidgets("the app's transitionDuration and a page's own win", (t) async {
    await pump(
      t,
      Transition.liquid,
      duration: const Duration(milliseconds: 100),
    );
    Brook.toNamed('/a');
    await t.pump();
    await t.pump(const Duration(milliseconds: 150));
    expect(routeOf(t, 'a').animation!.isCompleted, isTrue);
    Brook.to(
      () => screen('b'),
      transition: Transition.liquid,
      duration: const Duration(seconds: 1),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 900));
    expect(routeOf(t, 'b').animation!.isAnimating, isTrue);
    await t.pumpAndSettle();
  });
}

class _Counted extends StatefulWidget {
  const _Counted(this.onInit);
  final VoidCallback onInit;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('home'));
}
