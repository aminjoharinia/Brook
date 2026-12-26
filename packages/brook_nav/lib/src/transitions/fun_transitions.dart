import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

import 'motion_transitions.dart';

double _part(double progress, double delay, double length) =>
    ((progress - delay) / length).clamp(0, 1);

/// A fixed "random" number from 0 to 1 for [seed]: the same in every frame.
double _noise(int seed) {
  final value = math.sin(seed * 127.1 + 11.7) * 43758.5453;
  return value - value.floorToDouble();
}

/// Shows the part of a page that a shape has reached so far.
class ShapeTransition extends MotionTransition {
  const ShapeTransition({
    super.key,
    required super.progress,
    required this.shape,
    required super.child,
  });

  final ShapeClipper Function(double progress, TextDirection direction) shape;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipBehavior: progress >= 1 ? Clip.none : Clip.antiAlias,
    clipper: shape(progress.clamp(0, 1), Directionality.of(context)),
    child: child,
  );
}

/// Nothing at [progress] 0, everything at 1, [between] in the meantime.
abstract class ShapeClipper extends CustomClipper<Path> {
  const ShapeClipper(this.progress);
  final double progress;

  Path between(Size size);

  @override
  Path getClip(Size size) {
    if (progress <= 0) return Path();
    if (progress >= 1) return Path()..addRect(Offset.zero & size);
    return between(size);
  }

  @override
  bool shouldReclip(ShapeClipper oldClipper) => true;
}

/// Upright strips that open one after another.
class ShuttersClipper extends ShapeClipper {
  const ShuttersClipper(super.progress, {this.fromRight = false});
  final bool fromRight;

  static const _count = 6;

  @override
  Path between(Size size) {
    final path = Path();
    final width = size.width / _count;
    for (var i = 0; i < _count; i++) {
      final open = _part(progress, i * .1, .5) * (width + .5);
      final left = fromRight ? size.width - i * width - open : i * width;
      path.addRect(Rect.fromLTWH(left, 0, open, size.height));
    }
    return path;
  }
}

/// Tiles that pop up in a ripple around [origin].
class MosaicClipper extends ShapeClipper {
  const MosaicClipper(super.progress, this.origin);
  final Alignment origin;

  @override
  Path between(Size size) {
    final path = Path();
    final side = math.max(size.shortestSide / 6, 40.0);
    final columns = (size.width / side).ceil(),
        rows = (size.height / side).ceil();
    final center = origin.alongSize(size);
    final farthest = farthestCorner(size, center);
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final tile = Offset((column + .5) * side, (row + .5) * side);
        final delay = ((tile - center).distance / farthest).clamp(0.0, 1.0);
        final open = _part(progress, delay * .6, .4);
        if (open == 0) continue;
        path.addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: tile,
              width: (side + 1) * open,
              height: (side + 1) * open,
            ),
            Radius.circular(side / 2 * (1 - open)),
          ),
        );
      }
    }
    return path;
  }
}

/// Bubbles that rise from the bottom and grow into each other.
class BubblesClipper extends ShapeClipper {
  const BubblesClipper(super.progress);

  @override
  Path between(Size size) {
    final path = Path();
    final side = size.shortestSide / 4;
    final columns = (size.width / side).ceil(),
        rows = (size.height / side).ceil();
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final seed = row * columns + column;
        final fromBottom = 1 - (row + .5) / rows;
        final delay = fromBottom * .45 + _noise(seed) * .15;
        final open = _part(progress, delay, .4);
        if (open == 0) continue;
        final center = Offset(
          (column + .5 + (_noise(seed + 500) - .5) * .5) * side,
          (row + .5 + (_noise(seed + 900) - .5) * .5 + (1 - open) * 1.5) * side,
        );
        // Wide enough to cover its cell from anywhere it can end up in it.
        path.addOval(
          Rect.fromCircle(center: center, radius: side * 1.1 * open),
        );
      }
    }
    return path;
  }
}

/// Paint that runs down from the top in drips.
class DripClipper extends ShapeClipper {
  const DripClipper(super.progress);

  /// How far behind the first drip the paint can be, in page heights.
  static const _spread = .35, _gap = .12;

  @override
  Path between(Size size) {
    final drips = math.max(4, (size.width / 65).round());
    final width = size.width / drips;
    double lag(int drip) => _spread * _noise(drip + 40);
    final path = Path()..moveTo(0, 0);
    // Each column is a drip with a round tip, then a round notch, higher
    // than the drips beside it.
    for (var i = 0; i < drips; i++) {
      for (final isDrip in [true, false]) {
        final left = (i + (isDrip ? 0 : .6)) * width;
        final right = (i + (isDrip ? .6 : 1)) * width;
        final behind = isDrip ? lag(i) : math.max(lag(i), lag(i + 1)) + _gap;
        final end =
            (progress * (1 + _spread + _gap + .02) - behind) * size.height;
        if (end <= 0) {
          path
            ..lineTo(left, 0)
            ..lineTo(right, 0);
          continue;
        }
        final round = Radius.circular((right - left) / 2);
        final side = isDrip ? end : end + round.y;
        path
          ..lineTo(left, side)
          ..arcToPoint(Offset(right, side), radius: round, clockwise: !isDrip);
      }
    }
    return path
      ..lineTo(size.width, 0)
      ..close();
  }
}

/// A star that spins as it grows from [origin].
class StarClipper extends ShapeClipper {
  const StarClipper(super.progress, this.origin);
  final Alignment origin;

  @override
  Path between(Size size) {
    final center = origin.alongSize(size);
    // The notches between the points reach the farthest corner at the end.
    const depth = .55;
    final outer =
        farthestCorner(size, center) / (depth * .8) * math.pow(progress, 1.7);
    final turn = (1 - progress) * math.pi * .8 - math.pi / 2;
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? outer : outer * depth;
      final point =
          center + Offset.fromDirection(turn + i * math.pi / 5, radius);
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    return path..close();
  }
}

/// The page shows through the opening of a camera's diaphragm, with its blades
/// in a ring around it.
class DiaphragmTransition extends MotionTransition {
  const DiaphragmTransition({
    super.key,
    required super.progress,
    required this.origin,
    required super.child,
  });

  final Alignment origin;

  @override
  Widget build(BuildContext context) {
    final clipper = DiaphragmClipper(progress.clamp(0, 1), origin);
    return CustomPaint(
      painter: _BladesPainter(clipper),
      child: ClipPath(
        clipBehavior: progress >= 1 ? Clip.none : Clip.antiAlias,
        clipper: clipper,
        child: child,
      ),
    );
  }
}

/// The opening between the blades, which turns as it grows from [origin].
class DiaphragmClipper extends ShapeClipper {
  const DiaphragmClipper(super.progress, this.origin);
  final Alignment origin;

  static const _blades = 8;

  /// The corners of the opening. Its sides, not only its corners, reach the
  /// farthest corner of the page at the end.
  List<Offset> corners(Size size) {
    final center = origin.alongSize(size);
    final radius =
        farthestCorner(size, center) /
        math.cos(math.pi / _blades) *
        math.pow(math.min(progress / .98, 1), 1.7);
    final turn = (progress - 1) * math.pi * .6;
    return [
      for (var i = 0; i < _blades; i++)
        center + Offset.fromDirection(turn + i * 2 * math.pi / _blades, radius),
    ];
  }

  @override
  Path between(Size size) => Path()..addPolygon(corners(size), true);
}

/// The blades: each lies along one side of the opening, and on to the rim.
class _BladesPainter extends CustomPainter {
  const _BladesPainter(this.opening);
  final DiaphragmClipper opening;

  static const _dark = Color(0xFF14161A), _light = Color(0xFF4A505A);

  @override
  void paint(Canvas canvas, Size size) {
    if (opening.progress <= 0 || opening.progress >= 1) return;
    final center = opening.origin.alongSize(size);
    final corners = opening.corners(size);
    final radius = (corners[0] - center).distance;
    final rim = radius * 1.5;
    final paint = Paint()..color = _dark;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawCircle(center, rim, paint);
    // Where the line along a side meets the rim, from the side's first corner.
    const count = DiaphragmClipper._blades;
    final half = radius * math.sin(math.pi / count);
    final apothem = radius * math.cos(math.pi / count);
    final reach = half + math.sqrt(rim * rim - apothem * apothem);
    final ends = [
      for (var i = 0; i < count; i++)
        corners[i] +
            (corners[(i + 1) % count] - corners[i]) / (2 * half) * reach,
    ];
    for (var i = 0; i < count; i++) {
      final next = (i + 1) % count;
      // Lit from the top left, so that each blade has a shade of its own.
      final lit = (math.cos((ends[i] - center).direction + 2.4) + 1) / 2;
      paint.color = Color.lerp(_dark, _light, lit)!;
      canvas.drawPath(
        Path()
          ..moveTo(corners[next].dx, corners[next].dy)
          ..lineTo(ends[i].dx, ends[i].dy)
          ..arcToPoint(ends[next], radius: Radius.circular(rim))
          ..close(),
        paint,
      );
    }
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_BladesPainter oldDelegate) =>
      opening.progress != oldDelegate.opening.progress ||
      opening.origin != oldDelegate.opening.origin;
}

/// How far the farthest corner of [size] is [from] a place.
double farthestCorner(Size size, Offset from) => Offset(
  math.max(from.dx.abs(), (size.width - from.dx).abs()),
  math.max(from.dy.abs(), (size.height - from.dy).abs()),
).distance;

/// The page comes into focus while the one under it blurs away.
class FocusTransition extends MotionTransition {
  const FocusTransition({
    super.key,
    required super.progress,
    required super.child,
  });

  static const _blur = 12.0;

  static Widget _blurred(double amount, double scale, Widget child) =>
      Transform.scale(
        scale: scale,
        child: ImageFiltered(
          enabled: amount > .01,
          imageFilter: ImageFilter.blur(
            sigmaX: _blur * amount,
            sigmaY: _blur * amount,
            tileMode: TileMode.clamp,
          ),
          child: child,
        ),
      );

  static Widget below(BuildContext context, double progress, Widget child) =>
      ClipRect(child: _blurred(progress, 1 + .08 * progress, child));

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: progress.clamp(0, 1),
    child: _blurred((1 - progress).clamp(0, 1), .94 + .06 * progress, child),
  );
}

/// The two pages are neighbouring faces of a cube that turns.
class CubeTransition extends MotionTransition {
  const CubeTransition({
    super.key,
    required super.progress,
    required super.child,
  });

  static Widget below(BuildContext context, double progress, Widget child) =>
      ColoredBox(
        color: const Color(0xFF000000),
        child: _Turned(angle: progress * _sign(context), child: child),
      );

  @override
  Widget build(BuildContext context) =>
      _Turned(angle: (progress - 1) * _sign(context), child: child);
}

/// The page swings in like a door, hinged at the start edge.
class SwingTransition extends MotionTransition {
  const SwingTransition({
    super.key,
    required super.progress,
    required super.child,
  });

  static Widget below(BuildContext context, double progress, Widget child) =>
      DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          color: Color.fromRGBO(0, 0, 0, (.45 * progress).clamp(0, 1)),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) => _Turned(
    angle: (progress - 1) * _sign(context),
    hinge: _sign(context),
    child: child,
  );
}

double _sign(BuildContext context) =>
    Directionality.of(context) == TextDirection.ltr ? 1 : -1;

/// [child] turned in depth: around the axis of a cube behind it, or around
/// its left ([hinge] 1) or right (-1) edge. An [angle] of 1 is a quarter turn.
class _Turned extends StatelessWidget {
  const _Turned({required this.angle, this.hinge = 0, required this.child});
  final double angle;
  final double hinge;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      // Flow knows the size when it paints, without a layout of its own.
      Flow(delegate: _TurnDelegate(angle, hinge), children: [child]);
}

class _TurnDelegate extends FlowDelegate {
  const _TurnDelegate(this.angle, this.hinge);
  final double angle;
  final double hinge;

  @override
  void paintChildren(FlowPaintingContext context) {
    if (angle == 0) return context.paintChild(0);
    // Seen from the side: nothing to paint.
    if (angle.abs() >= 1) return;
    final Size(:width, :height) = context.size;
    // The axis, from the middle of the page.
    final x = -hinge * width / 2, z = hinge == 0 ? width / 2 : 0.0;
    final turn = Matrix4.translationValues(width / 2, height / 2, 0)
      ..multiply(Matrix4.identity()..setEntry(3, 2, .4 / width))
      ..multiply(Matrix4.translationValues(x, 0, z))
      ..rotateY(angle * math.pi / 2)
      ..multiply(Matrix4.translationValues(-x, 0, -z))
      ..multiply(Matrix4.translationValues(-width / 2, -height / 2, 0));
    context.paintChild(0, transform: turn);
  }

  @override
  bool shouldRepaint(_TurnDelegate oldDelegate) =>
      angle != oldDelegate.angle || hinge != oldDelegate.hinge;
}
