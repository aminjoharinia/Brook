// OutlineTransition: a page opens through a shape of your own.
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:brook_nav/src/transitions/fun_transitions.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A ring with a dot in it: the middle of the shape is not where it is solid.
Path ring() => Path()
  ..fillType = PathFillType.evenOdd
  ..addOval(const Rect.fromLTWH(100, 100, 200, 200))
  ..addOval(const Rect.fromLTWH(140, 140, 120, 120))
  ..addOval(const Rect.fromLTWH(195, 195, 10, 10));

/// Two blocks with a gap much thinner than what the search looks at.
Path split() => Path()
  ..addRect(const Rect.fromLTWH(0, 0, 49.9, 100))
  ..addRect(const Rect.fromLTWH(50.1, 0, 49.9, 100));

void main() {
  tearDown(Brook.reset);

  double covered(ShapeClipper clipper, Size size) {
    final path = clipper.getClip(size);
    var inside = 0;
    const n = 60;
    for (var x = 0; x < n; x++) {
      for (var y = 0; y < n; y++) {
        final point = Offset(
          (x + .5) / n * size.width,
          (y + .5) / n * size.height,
        );
        if (path.contains(point)) inside++;
      }
    }
    return inside / (n * n);
  }

  for (final (name, shape) in [('ring', ring()), ('split', split())]) {
    test('$name grows from nothing to everything', () {
      final transition = OutlineTransition(shape);
      for (final size in const [
        Size(390, 844),
        Size(1600, 900),
        Size(48, 30),
      ]) {
        for (final origin in const [Alignment.center, Alignment(.95, -.9)]) {
          double at(double p) => covered(transition.clipper(p, origin), size);
          expect(at(0), 0);
          expect(at(.02), lessThan(.15));
          expect(at(.45), inExclusiveRange(.005, .5));
          expect(at(.985), 1, reason: '$size $origin');
          expect(at(1), 1);
        }
      }
    });
  }

  test('as large as the page, at any width of it', () {
    final transition = OutlineTransition(
      Path()..addRect(const Rect.fromLTWH(0, 0, 97, 31)),
      size: 1,
    );
    // Half of the outline and half of the page differ by a rounding error at
    // some of these.
    for (var i = 0; i < 2000; i++) {
      final size = Size(320 + i * .37142857, 1200);
      double left(Alignment origin) =>
          transition.clipper(.45, origin).getClip(size).getBounds().left;
      // It fills the width, so there is no room to move it to the tap.
      expect(
        left(Alignment.centerLeft),
        closeTo(left(Alignment.center), .01),
        reason: '$size',
      );
    }
  });

  test('a page without a size shows nothing, and does not throw', () {
    final transition = OutlineTransition(ring());
    for (final size in const [Size.zero, Size(0, 900), Size(400, 0)]) {
      final clip = transition.clipper(.5, Alignment.center).getClip(size);
      expect(clip.getBounds(), Rect.zero);
    }
  });

  test('is one even zoom: no change of place or pace on the way', () {
    const size = Size(390, 844);
    final transition = OutlineTransition(ring());
    Rect at(double p) => transition
        .clipper(p, const Alignment(.5, -.5))
        .getClip(size)
        .getBounds();
    // The place that stays put between two frames, and how much it grew.
    (Offset, double) step(double p) {
      final a = at(p), b = at(p + .02);
      final by = b.width / a.width;
      return ((b.topLeft - a.topLeft * by) / (1 - by), by);
    }

    final (place, first) = step(.2);
    var before = first;
    for (var p = .22; p < .95; p += .02) {
      final (stays, by) = step(p);
      expect((stays - place).distance, lessThan(1), reason: 'at $p');
      expect(by, greaterThan(1));
      // The growth settles to an even one, and never speeds up again.
      expect(by, lessThanOrEqualTo(before + .001), reason: 'at $p');
      expect(before - by, lessThan(.05), reason: 'at $p');
      before = by;
    }
  });

  test('all of it is on screen at its small size, at a corner', () {
    const size = Size(390, 844);
    final shown = OutlineTransition(ring())
        .clipper(.44, Alignment.bottomRight)
        .getClip(size)
        .getBounds();
    expect(shown.right, lessThanOrEqualTo(size.width + .1));
    expect(shown.bottom, lessThanOrEqualTo(size.height + .1));
    expect(shown.longestSide, closeTo(195, 15));
  });

  test('a shape without an inside says so', () {
    final line = Path()
      ..moveTo(0, 0)
      ..lineTo(100, 50);
    expect(() => OutlineTransition(line), throwsFlutterError);
  });

  test('an empty shape says so', () {
    expect(() => OutlineTransition(Path()), throwsFlutterError);
  });

  group('svg', () {
    const size = Size(390, 844);

    test('opens as the same shape given as a Path', () {
      const block = 'M0 0H100V100H0Z';
      final svg = OutlineTransition.svg(block, size: .3);
      final path = OutlineTransition(
        Path()..addRect(const Rect.fromLTWH(0, 0, 100, 100)),
        size: .3,
      );
      Rect at(OutlineTransition of) =>
          of.clipper(.45, Alignment.center).getClip(size).getBounds();
      expect(at(svg), rectMoreOrLessEquals(at(path), epsilon: .01));
      expect(svg.size, .3);
      expect(svg.duration, path.duration);
      expect(
        OutlineTransition.svg(block, duration: Duration.zero).duration,
        Duration.zero,
      );
    });

    test('evenOdd leaves a hole that turns the same way', () {
      const data = 'M0 0H100V100H0Z M60 60H90V90H60Z';
      const hole = Offset(75, 75);
      expect(OutlineTransition.svg(data).outline.contains(hole), isTrue);
      expect(
        OutlineTransition.svg(data, evenOdd: true).outline.contains(hole),
        isFalse,
      );
    });

    test('the one in the README', () {
      final star = OutlineTransition.svg(
        'M50 0 L61 35 H98 L68 57 L79 91 L50 70 L21 91 L32 57 L2 35 H39 Z',
      );
      expect(covered(star.clipper(.985, Alignment.center), size), 1);
    });

    test('says what is wrong', () {
      expect(() => OutlineTransition.svg('<svg></svg>'), throwsFormatException);
      expect(() => OutlineTransition.svg('M0 0L50 50'), throwsFlutterError);
    });
  });

  for (final icon in OutlineIcon.values) {
    test('the $icon icon fills any page, from any place', () {
      final transition = OutlineTransition.icon(icon);
      final bounds = transition.outline.getBounds();
      expect(
        const Rect.fromLTRB(-5, 0, 105, 101).expandToInclude(bounds),
        const Rect.fromLTRB(-5, 0, 105, 101),
      );
      for (final size in const [Size(390, 844), Size(1600, 900)]) {
        for (final origin in const [Alignment.center, Alignment(-.9, .95)]) {
          final small = covered(transition.clipper(.45, origin), size);
          expect(small, inExclusiveRange(.005, .5));
          expect(covered(transition.clipper(.985, origin), size), 1);
        }
      }
    });
  }

  group('animated', () {
    const size = Size(390, 844);
    Path at(OutlineTransition of, double progress) =>
        of.clipper(progress, Alignment.center).getClip(size);

    /// Whether two paths cover the same points of the page.
    bool same(Path a, Path b) {
      for (var x = 0.5; x < size.width; x += 5) {
        for (var y = 0.5; y < size.height; y += 5) {
          if (a.contains(Offset(x, y)) != b.contains(Offset(x, y))) {
            return false;
          }
        }
      }
      return true;
    }

    for (final icon in OutlineIcon.values) {
      final moves = {OutlineIcon.settings, OutlineIcon.timer}.contains(icon);
      test('$icon ${moves ? 'moves , then rests' : 'has no motion'}', () {
        final still = OutlineTransition.icon(icon);
        final animated = OutlineTransition.icon(icon, animated: true);
        expect(same(at(still, .4), at(animated, .4)), !moves);
        expect(same(at(animated, .4), at(animated, .4)), isTrue);
        // Upright while it covers the page: a turn would show as a jolt.
        for (final progress in [.76, .85, .95]) {
          expect(same(at(still, progress), at(animated, progress)), isTrue);
        }
        expect(covered(animated.clipper(.985, Alignment.center), size), 1);
        expect(at(animated, 0).getBounds().isEmpty, isTrue);
      });
    }

    test('spin turns any outline around its middle, either way', () {
      const data = 'M0 0H100V20H0Z';
      Rect half(double spin) => at(
        OutlineTransition.svg(data, spin: spin),
        .425, // half of the turn is left
      ).getBounds();
      final still = half(0);
      expect(still.width, greaterThan(still.height * 4));
      for (final spin in [.5, -.5]) {
        final turned = half(spin); // a quarter turn
        expect(turned.height, greaterThan(turned.width * 4));
        expect(turned.height, closeTo(still.width, 1));
        expect((turned.center - still.center).distance, lessThan(1));
      }
    });
  });

  group('styles', () {
    /// The colors at places of a white page over a black one, [progress] in.
    Future<List<Color>> colors(
      WidgetTester t,
      OutlineTransition transition,
      double progress,
      List<Offset> places,
    ) async {
      final key = GlobalKey();
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox.square(
                dimension: 200,
                child: ColoredBox(
                  color: const Color(0xFF000000),
                  child: Builder(
                    builder: (context) => transition.buildTransition(
                      context,
                      null,
                      Alignment.center,
                      AlwaysStoppedAnimation(progress),
                      kAlwaysDismissedAnimation,
                      const ColoredBox(color: Color(0xFFFFFFFF)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await t.runAsync(() async {
        final image = await box.toImage();
        final data = (await image.toByteData())!;
        image.dispose();
        return [
          for (final place in places)
            Color(
              0xFF000000 |
                  data.getUint32(
                        (place.dy.toInt() * 200 + place.dx.toInt()) * 4,
                      ) >>
                      8,
            ),
        ];
      }))!;
    }

    const green = Color(0xFF00FF00), white = Color(0xFFFFFFFF);
    const black = Color(0xFF000000);
    const inside = Offset(100, 100), far = Offset(5, 5);
    OutlineTransition block({
      BorderSide? stroke,
      Color? shadow,
      Color? color,
    }) => OutlineTransition.svg(
      'M0 0H100V100H0Z',
      stroke: stroke,
      shadow: shadow,
      color: color,
    );
    final edge = block()
        .clipper(.45, Alignment.center)
        .getClip(const Size.square(200))
        .getBounds()
        .left;
    final beside = Offset(edge - 3, 100);
    final places = [inside, beside, far];

    testWidgets('none unless asked for', (t) async {
      expect(await colors(t, block(), .45, places), [white, black, black]);
      expect(find.byType(CustomPaint), findsNothing);
    });

    testWidgets('stroke: outside of the outline only', (t) async {
      final style = block(stroke: const BorderSide(color: green, width: 6));
      expect(await colors(t, style, .45, places), [white, green, black]);
      final none = block(
        stroke: const BorderSide(color: green, style: BorderStyle.none),
      );
      expect(await colors(t, none, .45, places), [white, black, black]);
    });

    testWidgets('shadow: fades out, nothing on the page', (t) async {
      final [on, near, middle, away] = await colors(
        t,
        block(shadow: green),
        .45,
        [inside, beside, Offset(edge - 8, 100), far],
      );
      expect((on, away), (white, black));
      expect(near.g, greaterThan(middle.g));
      expect(middle.g, greaterThan(0));
      expect(near.r, 0);
    });

    testWidgets('color: first all of it, then the page', (t) async {
      final style = block(color: green);
      expect(await colors(t, style, .4, places), [green, black, black]);
      final [mixed] = await colors(t, style, .6, const [inside]);
      expect(mixed.r, inExclusiveRange(.1, .9));
      expect(await colors(t, style, .85, const [inside]), [white]);
    });

    testWidgets('nothing is left of them at the end', (t) async {
      final all = block(
        stroke: const BorderSide(color: green, width: 6),
        shadow: green,
        color: green,
      );
      final everywhere = [inside, beside, far, const Offset(199, 199)];
      for (final progress in [.985, 1.0]) {
        expect(
          await colors(t, all, progress, everywhere),
          List.filled(4, white),
        );
      }
      expect(await colors(t, all, 0, everywhere), List.filled(4, black));
    });
  });

  Widget screen(String s, {VoidCallback? onTap}) => Scaffold(
    body: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(child: Text(s)),
    ),
  );

  Future<void> pump(
    WidgetTester t, {
    CustomTransition? page,
    CustomTransition? app,
    Duration? duration,
  }) async {
    await t.pumpWidget(
      BrookApp(
        customTransition: app,
        transitionDuration: duration,
        getPages: [
          BrookPage(
            name: '/',
            page: () => screen('home', onTap: () => Brook.toNamed('/a')),
          ),
          BrookPage(
            name: '/a',
            customTransition: page,
            popGesture: true,
            page: () => screen('a'),
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
  }

  for (final ofApp in [false, true]) {
    testWidgets('of the ${ofApp ? 'app' : 'page'}: from the tap, over a page '
        'that stays', (t) async {
      final transition = OutlineTransition(ring());
      await pump(
        t,
        page: ofApp ? null : transition,
        app: ofApp ? transition : null,
      );
      final home = t.getRect(find.text('home'));
      await t.tapAt(const Offset(600, 400));
      await t.pump();
      await t.pump(const Duration(milliseconds: 221));
      expect(t.getRect(find.text('home')), home);
      final clip = t.widget<ClipPath>(
        find
            .ancestor(of: find.text('a'), matching: find.byType(ClipPath))
            .first,
      );
      final shown = clip.clipper!.getClip(const Size(800, 600)).getBounds();
      expect(
        shown.center,
        offsetMoreOrLessEquals(const Offset(600, 400), epsilon: 10),
      );
      // Longer than the 300 ms of a page without a duration.
      await t.pump(const Duration(milliseconds: 200));
      expect(find.text('home'), findsOneWidget);
      await t.pumpAndSettle();
      expect(find.text('home'), findsNothing);
      Brook.back();
      await t.pumpAndSettle();
      expect(find.text('a'), findsNothing);
      expect(t.getRect(find.text('home')), home);
    });
  }

  testWidgets('of Brook.to, off and offAll, at its own pace', (t) async {
    final transition = OutlineTransition(ring());
    await pump(t);
    for (final (name, go) in <(String, void Function(String))>[
      (
        'to',
        (s) => Brook.to(
          () => screen(s),
          routeName: '/$s',
          customTransition: transition,
        ),
      ),
      (
        'off',
        (s) => Brook.off(
          () => screen(s),
          routeName: '/$s',
          customTransition: transition,
        ),
      ),
      (
        'offAll',
        (s) => Brook.offAll(
          () => screen(s),
          routeName: '/$s',
          customTransition: transition,
        ),
      ),
    ]) {
      go(name);
      await t.pump();
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      final route = ModalRoute.of(t.element(find.text(name)))!;
      expect(route.transitionDuration, transition.duration, reason: name);
      final shown = t.widget<ShapeTransition>(
        find.ancestor(
          of: find.text(name),
          matching: find.byType(ShapeTransition),
        ),
      );
      expect(route.animation!.value, inExclusiveRange(0, 1), reason: name);
      expect(shown.progress, route.animation!.value, reason: name);
      await t.pumpAndSettle();
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('home'), findsNothing);
  });

  testWidgets("the app's transitionDuration wins", (t) async {
    await pump(
      t,
      page: OutlineTransition(ring()),
      duration: const Duration(milliseconds: 100),
    );
    await t.tap(find.text('home'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 110));
    await t.pump();
    expect(find.text('home'), findsNothing);
  });

  testWidgets('follows the swipe back', (t) async {
    await pump(t, page: OutlineTransition(ring()));
    await t.tap(find.text('home'));
    await t.pumpAndSettle();
    final gesture = await t.startGesture(const Offset(5, 300));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(50, 0));
      await t.pump();
    }
    final value = ModalRoute.of(t.element(find.text('a')))!.animation!.value;
    expect(value, lessThan(.5));
    expect(
      t.widget<ShapeTransition>(find.byType(ShapeTransition)).progress,
      value,
    );
    await gesture.up();
    await t.pumpAndSettle();
    expect(find.text('a'), findsNothing);
  });
}
