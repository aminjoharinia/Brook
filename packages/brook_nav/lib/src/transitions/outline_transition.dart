import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'custom_transition.dart';
import 'fun_transitions.dart';
import 'outline_icon.dart';
import 'page_route.dart';
import 'svg_path.dart';

/// The page opens through an outline of your own, such as a logo: it grows
/// from where the screen was tapped (or the `alignment` of the page) until the
/// page is all there.
///
/// ```dart
/// final logoTransition = OutlineTransition.svg('M50 0 L100 100 H0 Z');
///
/// BrookPage(name: '/a', page: APage.new, customTransition: logoTransition)
/// ```
///
/// Keep it in a `final`, as here: it measures the outline once.
///
/// [stroke], [shadow] and [color] make the outline easier to see. Each is off
/// when null, and none of them blurs, so they cost next to nothing.
class OutlineTransition extends CustomTransition {
  OutlineTransition(
    this.outline, {
    this.size = .5,
    this.duration = const Duration(milliseconds: 500),
    this.stroke,
    this.shadow,
    this.color,
    this.spin = 0,
  }) : _body = null,
       _hand = null,
       assert(size > 0 && size <= 1) {
    _solid; // measured now, not in the first frame of the transition
  }

  /// The outline from an SVG: [data] is the text in the `d="..."` of its
  /// `<path>`. Join those of several paths with a space; each has to start
  /// with a capital `M`. A `transform` of the SVG is not in that text.
  ///
  /// Set [evenOdd] for an SVG with `fill-rule="evenodd"`.
  ///
  /// Throws a [FormatException] when [data] is something else.
  OutlineTransition.svg(
    String data, {
    bool evenOdd = false,
    double size = .5,
    Duration duration = const Duration(milliseconds: 500),
    BorderSide? stroke,
    Color? shadow,
    Color? color,
    double spin = 0,
  }) : this(
         parseSvgPath(data, evenOdd: evenOdd),
         size: size,
         duration: duration,
         stroke: stroke,
         shadow: shadow,
         color: color,
         spin: spin,
       );

  /// The outline of a ready-made [icon], which tells where the page leads:
  /// a gear for the settings, a stopwatch for a timer.
  ///
  /// With [animated] the icon moves as it grows, if it has a motion: the gear
  /// of [OutlineIcon.settings] turns, the hand of [OutlineIcon.timer] goes
  /// round.
  OutlineTransition.icon(
    OutlineIcon icon, {
    this.size = .5,
    this.duration = const Duration(milliseconds: 500),
    this.stroke,
    this.shadow,
    this.color,
    bool animated = false,
  }) : outline = parseSvgPath(icon.data),
       spin = animated && icon == OutlineIcon.settings ? .75 : 0,
       _body = animated && icon.hand != null ? parseSvgPath(icon.body) : null,
       _hand = animated && icon.hand != null ? parseSvgPath(icon.hand!) : null,
       assert(size > 0 && size <= 1) {
    _solid;
  }

  /// The shape, in any size and place. It needs a filled part: that is what
  /// covers the screen in the end.
  final Path outline;

  /// How large the outline is a bit before half of the way, as a part of the
  /// page's shorter side. Larger shows more of it, and grows calmer after.
  final double size;

  /// Used when neither the page nor the app names a duration.
  final Duration duration;

  /// A line around the outline, as wide on screen at any size of it.
  final BorderSide? stroke;

  /// A soft shadow around the outline, in this color where it is darkest. It
  /// fades as the outline grows over the screen.
  final Color? shadow;

  /// The outline starts filled with this color, which then clears to show the
  /// page: it reads as an icon whatever the page looks like.
  final Color? color;

  /// How many turns the outline makes around its middle, clockwise (negative:
  /// the other way), before it is upright and too large to read. For round
  /// shapes, such as a gear.
  final double spin;

  /// The outline in two parts, when one of them moves: see [OutlineIcon.hand].
  final Path? _body, _hand;

  late final Rect _bounds = outline.getBounds();

  /// A circle that is filled all over: the outline grows around its center.
  late final ({Offset center, double radius}) _solid = _findSolid();

  ({Offset center, double radius}) _findSolid() {
    if (_bounds.isEmpty) throw _notFilled;
    const cells = 40;
    final step = _bounds.longestSide / cells;
    final columns = (_bounds.width / step).ceil();
    final rows = (_bounds.height / step).ceil();
    // For each cell, the largest filled square that ends there.
    final squares = <({Offset center, double radius})>[];
    var above = List.filled(columns + 1, 0);
    for (var row = 0; row < rows; row++) {
      final current = List.filled(columns + 1, 0);
      for (var column = 0; column < columns; column++) {
        final corner =
            _bounds.topLeft + Offset((column + .5) * step, (row + .5) * step);
        if (!outline.contains(corner)) continue;
        final diagonal = math.min(above[column], above[column + 1]);
        final int side = 1 + math.min(diagonal, current[column]);
        current[column + 1] = side;
        final half = (side - 1) / 2 * step;
        squares.add((
          center: corner - Offset(half, half),
          radius: math.max(half, step / 2),
        ));
      }
      above = current;
    }
    squares.sort((a, b) => b.radius.compareTo(a.radius));
    // A gap can be thinner than a cell, so check the circles themselves, in
    // places apart from each other: those side by side share their gaps.
    final tried = <Offset>[];
    ({Offset center, double radius})? best;
    for (final (:center, :radius) in squares) {
      if (tried.length == 12 || radius <= (best?.radius ?? 0)) break;
      if (tried.any((other) => (other - center).distance < radius / 2)) {
        continue;
      }
      tried.add(center);
      for (final part in const [1.0, .7, .45, .25]) {
        if (radius * part <= (best?.radius ?? 0)) break;
        if (_isFilled(center, radius * part)) {
          best = (center: center, radius: radius * part);
          break;
        }
      }
    }
    if (best != null) return best;
    throw _notFilled;
  }

  static FlutterError get _notFilled => FlutterError(
    'The outline of an OutlineTransition has no filled part to grow from.\n'
    'Lines have no inside: use a closed shape, without parts thinner than '
    'about 1/40 of its size only.',
  );

  bool _isFilled(Offset center, double radius) {
    final missing = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
      outline,
    ).getBounds();
    return missing.shortestSide < radius * .001;
  }

  /// What shows of the page, [progress] of the way in.
  OutlineClipper clipper(double progress, Alignment origin) =>
      OutlineClipper(progress, origin, this);

  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final route = ModalRoute.of(context);
    final (progress, origin) = route is BrookPageRoute
        ? (
            route.motionProgress(animation.value, soft: Curves.linear),
            route.motionOrigin,
          )
        : (animation.value, alignment ?? Alignment.center);
    final shape = clipper(progress.clamp(0, 1), origin);
    final page = ShapeTransition(
      progress: progress,
      shape: (_, _) => shape,
      child: color == null
          ? child
          : CustomPaint(
              foregroundPainter: _FillPainter(shape.asIcon, color!),
              child: child,
            ),
    );
    if (stroke == null && shadow == null) return page;
    return CustomPaint(painter: _EdgePainter(shape), child: page);
  }
}

/// The outline of [transition], growing from [origin].
class OutlineClipper extends ShapeClipper {
  OutlineClipper(super.progress, this.origin, this.transition);
  final Alignment origin;
  final OutlineTransition transition;

  static const _smallAt = .45;

  /// How much of a turn is still ahead, from 1 to 0. It is over well before the
  /// outline covers the page: by then a small turn would move all of it.
  double get _turnLeft =>
      1 - Curves.easeInOut.transform(((progress - .1) / .65).clamp(0, 1));

  static Matrix4 _turned(double turns, Offset around) =>
      Matrix4.translationValues(around.dx, around.dy, 0)
        ..rotateZ(turns * 2 * math.pi)
        ..multiply(Matrix4.translationValues(-around.dx, -around.dy, 0));

  /// The outline at this moment, in its own size.
  Path get _shape {
    final OutlineTransition(:_body, :_hand, :outline) = transition;
    if (_body == null || _hand == null || _turnLeft == 0) return outline;
    return Path.from(_body)..addPath(
      _hand,
      Offset.zero,
      matrix4: _turned(-_turnLeft, OutlineIcon.pivot).storage,
    );
  }

  /// 1 while the outline reads as an icon, then down to 0 as it outgrows that.
  double get asIcon => 1 - ((progress - _smallAt) / .35).clamp(0, 1);

  (Size, Path)? _last;

  /// Kept, as the clip and the lines around it use the same one.
  @override
  Path between(Size size) {
    if (_last case (final of, final path) when of == size) return path;
    final path = _outlineIn(size);
    _last = (size, path);
    return path;
  }

  /// [at], moved so that [half] on both sides of it is inside [length]. In the
  /// middle when that just fits: a rounding error could leave no room at all.
  static double _inside(double at, double half, double length) =>
      half * 2 >= length ? length / 2 : at.clamp(half, length - half);

  Path _outlineIn(Size size) {
    // Nothing to show, and no scale to show it at.
    if (size.isEmpty) return Path();
    final bounds = transition._bounds;
    final (:center, :radius) = transition._solid;
    final small = size.shortestSide * transition.size / bounds.longestSide;
    // All of the outline is on screen at that size, also near an edge.
    final half = Offset(bounds.width, bounds.height) * (small / 2);
    final tapped = origin.alongSize(size);
    final middle = Offset(
      _inside(tapped.dx, half.dx, size.width),
      _inside(tapped.dy, half.dy, size.height),
    );
    // One zoom around one place, its filled part, from the first frame to the
    // last: any change of place or pace on the way shows as a jolt.
    final place = middle + (center - bounds.center) * small;
    final large = math.max(small * 2, farthestCorner(size, place) / radius);
    // Growing by the same factor in each frame looks even; the -1 lets it
    // start from nothing. It is [small] at [_smallAt].
    final rate = math.log(large / small) / (1 - _smallAt);
    final scale =
        large *
        (math.exp(rate * math.min(progress / .98, 1)) - 1) /
        (math.exp(rate) - 1);
    final matrix = Matrix4.translationValues(place.dx, place.dy, 0)
      ..multiply(Matrix4.diagonal3Values(scale, scale, 1))
      ..multiply(Matrix4.translationValues(-center.dx, -center.dy, 0));
    if (transition.spin != 0 && _turnLeft != 0) {
      matrix.multiply(_turned(-transition.spin * _turnLeft, bounds.center));
    }
    return _shape.transform(matrix.storage);
  }
}

/// The stroke and the shadow, under the page: it covers their inner half.
class _EdgePainter extends CustomPainter {
  const _EdgePainter(this.shape);
  final OutlineClipper shape;

  /// How far the shadow reaches, and in how many steps it fades out: lines
  /// over each other look soft, and need no blur.
  static const _reach = 12.0, _steps = 4;

  @override
  void paint(Canvas canvas, Size size) {
    if (shape.progress <= 0 || shape.progress >= 1) return;
    final OutlineTransition(:stroke, :shadow) = shape.transition;
    final path = shape.getClip(size);
    // Thinner while the outline is still tiny.
    final grown = math.min(1.0, shape.progress / OutlineClipper._smallAt);
    final line = stroke == null || stroke.style == BorderStyle.none
        ? 0.0
        : stroke.width * grown;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.clipRect(Offset.zero & size);
    // Gone once the outline is too large to read: that is also where so many
    // wide lines would cost the most.
    final left = shape.asIcon;
    if (shadow != null && left > 0) {
      // The wider, the fainter; all of them together are [shadow].
      const parts = _steps * (_steps + 1) / 2;
      for (var i = 1; i <= _steps; i++) {
        paint.color = shadow.withValues(
          alpha: shadow.a * left * (_steps + 1 - i) / parts,
        );
        paint.strokeWidth = 2 * (line + _reach * grown * i / _steps);
        canvas.drawPath(path, paint);
      }
    }
    if (line > 0) {
      canvas.drawPath(
        path,
        paint
          ..color = stroke!.color
          ..strokeWidth = 2 * line,
      );
    }
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_EdgePainter oldDelegate) => true;
}

/// [color] over the page, until the outline is large enough to look through.
class _FillPainter extends CustomPainter {
  const _FillPainter(this.left, this.color);

  /// How much of it is left, from 1 to 0.
  final double left;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (left <= 0) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = color.withValues(alpha: color.a * left),
    );
  }

  @override
  bool shouldRepaint(_FillPainter oldDelegate) =>
      left != oldDelegate.left || color != oldDelegate.color;
}
