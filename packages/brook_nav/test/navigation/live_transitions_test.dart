// How pages open can change while the app runs, and follows "reduce motion".
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:brook_nav/src/transitions/fun_transitions.dart';
import 'package:brook_nav/src/transitions/motion_transitions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(Brook.reset);

  Widget screen(String s) => Scaffold(body: Center(child: Text(s)));
  final logo = OutlineTransition.svg('M0 0H100V100H0Z');
  final pages = [
    BrookPage(name: '/', page: () => screen('home')),
    BrookPage(name: '/a', page: () => screen('a')),
    BrookPage(
      name: '/cube',
      transition: Transition.cube,
      page: () => screen('cube'),
    ),
    BrookPage(
      name: '/logo',
      customTransition: logo,
      page: () => screen('logo'),
    ),
    BrookPage(
      name: '/none',
      transition: Transition.noTransition,
      page: () => screen('none'),
    ),
    BrookPage(
      name: '/dialog',
      fullscreenDialog: true,
      page: () => screen('dialog'),
    ),
  ];

  Future<void> pump(
    WidgetTester t, {
    Transition? transition,
    List<Transition>? random,
    CustomTransition? custom,
    Duration? duration,
    bool? reduce,
    double speed = 1,
  }) async {
    await t.pumpWidget(
      BrookApp(
        defaultTransition: transition,
        randomTransitions: random,
        customTransition: custom,
        transitionDuration: duration,
        reduceMotion: reduce,
        transitionSpeed: speed,
        getPages: pages,
      ),
    );
    await t.pumpAndSettle();
  }

  BrookPageRoute<dynamic> routeOf(WidgetTester t, String s) =>
      ModalRoute.of(t.element(find.text(s)))! as BrookPageRoute<dynamic>;

  /// Halfway into what the last call started.
  Future<void> half(WidgetTester t) async {
    await t.pump();
    await t.pump();
    await t.pump(const Duration(milliseconds: 75));
  }

  Finder over(String s, Type type) =>
      find.ancestor(of: find.text(s), matching: find.byType(type));

  Future<void> back(WidgetTester t) async {
    Brook.back();
    await t.pumpAndSettle();
  }

  group('the default', () {
    testWidgets('changes while the app runs', (t) async {
      await pump(t, transition: Transition.liquid);
      for (final (transition, type) in [
        (Transition.cube, CubeTransition),
        (Transition.depth, DepthTransition),
      ]) {
        Brook.defaultTransition = transition;
        expect(Brook.defaultTransition, transition);
        for (final go in [
          () => Brook.toNamed('/a'),
          () => Brook.to(() => screen('a'), routeName: '/x'),
        ]) {
          go();
          await half(t);
          expect(over('a', type), findsOneWidget);
          await t.pumpAndSettle();
          expect(
            routeOf(t, 'a').transitionDuration,
            motionDuration(transition),
          );
          await back(t);
        }
      }
    });

    testWidgets('leaves the pages that are open as they came', (t) async {
      await pump(t, transition: Transition.liquid);
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      Brook.defaultTransition = Transition.cube;
      await t.pumpAndSettle();
      Brook.back();
      await half(t);
      expect(over('a', LiquidTransition), findsOneWidget);
      expect(find.byType(CubeTransition), findsNothing);
      await t.pumpAndSettle();
      expect(find.text('a'), findsNothing);
    });

    testWidgets("null goes back to the theme's", (t) async {
      await pump(t);
      final theme = Brook.defaultTransition;
      Brook.defaultTransition = Transition.star;
      expect(Brook.defaultTransition, Transition.star);
      Brook.defaultTransition = null;
      expect(Brook.defaultTransition, theme);
    });

    testWidgets('and a random one take turns: the last set is used', (t) async {
      await pump(t, transition: Transition.liquid);
      Brook.randomTransitions = const [Transition.star];
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      expect(routeOf(t, 'a').transition, Transition.star);
      await back(t);
      Brook.defaultTransition = Transition.cube;
      expect(Brook.randomTransitions, isNull);
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      expect(over('a', CubeTransition), findsOneWidget);
    });

    testWidgets('changes with a rebuilt app; the same one changes nothing', (
      t,
    ) async {
      await pump(t, transition: Transition.liquid);
      Brook.defaultTransition = Transition.cube;
      await pump(t, transition: Transition.liquid); // built again, no news
      expect(Brook.defaultTransition, Transition.cube);
      const duration = Duration(milliseconds: 90);
      await pump(t, transition: Transition.depth, duration: duration);
      expect(Brook.defaultTransition, Transition.depth);
      expect(Brook.defaultTransitionDuration, duration);
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      expect(routeOf(t, 'a').transitionDuration, duration);
      await back(t);
      await pump(t, random: const [Transition.star]);
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      expect(routeOf(t, 'a').transition, Transition.star);
    });
  });

  group('the speed', () {
    /// Opens the page at /[name] and goes back; how long each takes.
    Future<(int, int)> times(WidgetTester t, String name) async {
      Brook.toNamed('/$name');
      await t.pumpAndSettle();
      final route = routeOf(t, name);
      final open = route.transitionDuration;
      final close = route.reverseTransitionDuration;
      await back(t);
      return (open.inMilliseconds, close.inMilliseconds);
    }

    testWidgets('is for all pages: a logo, one of their own, the default', (
      t,
    ) async {
      await pump(t, transition: Transition.liquid, speed: 2);
      expect(Brook.transitionSpeed, 2);
      expect(await times(t, 'a'), (350, 350));
      expect(await times(t, 'cube'), (300, 300));
      expect(await times(t, 'logo'), (250, 250));
      Brook.transitionSpeed = .5;
      expect(await times(t, 'a'), (1400, 1400));
      Brook.to(
        () => screen('b'),
        transition: Transition.fade,
        duration: const Duration(milliseconds: 100),
      );
      await t.pumpAndSettle();
      expect(routeOf(t, 'b').transitionDuration.inMilliseconds, 200);
    });

    testWidgets('changes with a rebuilt app', (t) async {
      await pump(t, transition: Transition.cube);
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      await pump(t, transition: Transition.cube, speed: 1.5);
      await back(t);
      expect(await times(t, 'a'), (400, 400));
    });

    testWidgets('set while a page is open is for its way back', (t) async {
      await pump(t, transition: Transition.cube);
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      Brook.transitionSpeed = 2;
      Brook.back();
      await t.pump();
      await t.pump(const Duration(milliseconds: 280));
      expect(find.text('a'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 40));
      await t.pump();
      expect(find.text('a'), findsNothing);
    });

    testWidgets('leaves the fade of reduced motion', (t) async {
      await pump(t, reduce: true, speed: .5);
      expect(await times(t, 'cube'), (150, 150));
    });

    testWidgets('has to be above 0', (t) async {
      await pump(t);
      for (final speed in [0.0, -1.0, double.nan, double.infinity]) {
        expect(() => Brook.transitionSpeed = speed, throwsArgumentError);
      }
      expect(Brook.transitionSpeed, 1);
    });
  });

  group('reduced motion', () {
    /// Opens the page at /[name], and checks that it fades in and out.
    Future<void> expectFade(WidgetTester t, String name) async {
      final home = t.getRect(find.text('home'));
      void still() {
        expect(over(name, FadeTransition), findsWidgets, reason: name);
        expect(over(name, ClipPath), findsNothing, reason: name);
        expect(over(name, MotionTransition), findsNothing, reason: name);
        // Neither the page nor the one under it moves.
        expect(t.getCenter(find.text(name)), const Offset(400, 300));
        expect(t.getRect(find.text('home')), home, reason: name);
      }

      Brook.toNamed('/$name');
      await half(t);
      still();
      final route = routeOf(t, name);
      expect(route.animation!.value, inExclusiveRange(0, 1), reason: name);
      expect(route.transitionDuration, const Duration(milliseconds: 150));
      await t.pumpAndSettle();
      Brook.back();
      await half(t);
      still();
      await t.pumpAndSettle();
      expect(find.text(name), findsNothing);
      expect(t.takeException(), isNull);
    }

    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      testWidgets('every page only fades', (t) async {
        await pump(t, transition: Transition.liquid, reduce: true);
        expect(Brook.reduceMotion, isTrue);
        for (final name in ['a', 'cube', 'logo', 'dialog']) {
          await expectFade(t, name);
        }
      }, variant: TargetPlatformVariant.only(platform));
    }

    testWidgets('with a custom or random one of the app, or none', (t) async {
      await pump(t, custom: logo, reduce: true);
      await expectFade(t, 'a');
      await t.pumpWidget(const SizedBox());
      await pump(t, random: Transition.all, reduce: true);
      await expectFade(t, 'a');
      await t.pumpWidget(const SizedBox());
      await pump(t, reduce: true);
      await expectFade(t, 'a');
    });

    testWidgets('noTransition stays, and a shorter time', (t) async {
      await pump(t, reduce: true, duration: const Duration(milliseconds: 60));
      Brook.toNamed('/none');
      await t.pumpAndSettle();
      expect(routeOf(t, 'none').shownTransition, Transition.noTransition);
      await back(t);
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      expect(
        routeOf(t, 'a').transitionDuration,
        const Duration(milliseconds: 60),
      );
    });

    testWidgets('follows the phone unless the app says otherwise', (t) async {
      await pump(t);
      expect(Brook.reduceMotion, isFalse);
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      expect(Brook.reduceMotion, isTrue);
      await expectFade(t, 'cube');
      Brook.reduceMotion = false;
      expect(Brook.reduceMotion, isFalse);
      Brook.toNamed('/cube');
      await half(t);
      expect(over('cube', CubeTransition), findsOneWidget);
      await t.pumpAndSettle();
      await back(t);
      Brook.reduceMotion = null;
      expect(Brook.reduceMotion, isTrue);
    });

    testWidgets('switched while a page is open, it leaves as it came', (
      t,
    ) async {
      await pump(t);
      Brook.toNamed('/cube');
      await t.pumpAndSettle();
      Brook.reduceMotion = true;
      Brook.back();
      await half(t);
      expect(over('cube', CubeTransition), findsOneWidget);
      await t.pumpAndSettle();
      await expectFade(t, 'cube');
    });

    testWidgets('the swipe back still works', (t) async {
      await pump(t, reduce: true);
      Brook.to(() => screen('b'), popGesture: true);
      await t.pumpAndSettle();
      final gesture = await t.startGesture(const Offset(5, 300));
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(100, 0));
        await t.pump();
      }
      await gesture.up();
      await t.pumpAndSettle();
      expect(find.text('b'), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });
  });
}
