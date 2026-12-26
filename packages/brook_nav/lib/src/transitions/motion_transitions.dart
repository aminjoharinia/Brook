import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'circular_reveal_clipper.dart';
import 'fun_transitions.dart';
import 'transition.dart';

/// Where the screen was last touched, until a page takes it: the place
/// [Transition.tapReveal] and [Transition.liquid] start from.
abstract final class TapOrigin {
  static Offset? _last;

  /// Hears every pointer of the app; [BrookRoot] registers it.
  static void handle(PointerEvent event) {
    if (event is PointerDownEvent) _last = event.position;
  }

  /// The last touch as a place in [navigator], for the page opening in it.
  /// Null without a touch since the page before, or before the first layout.
  ///
  /// Each touch is used once: a page opened later by code (a timer, a link)
  /// has nothing to do with it.
  static Alignment? take(NavigatorState navigator) {
    final last = _last;
    _last = null;
    final box = navigator.context.findRenderObject();
    if (last == null || box is! RenderBox || !box.hasSize || box.size.isEmpty) {
      return null;
    }
    final place = box.globalToLocal(last);
    return Alignment(
      place.dx / box.size.width * 2 - 1,
      place.dy / box.size.height * 2 - 1,
    );
  }

  static void clear() => _last = null;
}

/// How long these transitions take when nothing else says so. The others take
/// 300 ms, too short to see a wave. Null for the others.
Duration? motionDuration(Transition? transition) => switch (transition) {
  Transition.tapReveal => const Duration(milliseconds: 450),
  Transition.liquid => const Duration(milliseconds: 700),
  Transition.depth => const Duration(milliseconds: 450),
  Transition.focus => const Duration(milliseconds: 500),
  Transition.cube => const Duration(milliseconds: 600),
  Transition.swing => const Duration(milliseconds: 550),
  Transition.shutters => const Duration(milliseconds: 600),
  Transition.mosaic => const Duration(milliseconds: 700),
  Transition.bubbles => const Duration(milliseconds: 800),
  Transition.drip => const Duration(milliseconds: 800),
  Transition.star => const Duration(milliseconds: 600),
  Transition.diaphragm => const Duration(milliseconds: 600),
  _ => null,
};

/// [child], [progress] of the way in.
abstract class MotionTransition extends StatelessWidget {
  const MotionTransition({
    super.key,
    required this.progress,
    required this.child,
  });

  /// From 0 (not there yet) to 1 (the whole page).
  final double progress;
  final Widget child;
}

/// [child] coming in with [transition], which starts from [origin] where it
/// starts from a place.
Widget motionPage(
  Transition? transition,
  double progress,
  Alignment origin,
  Widget child,
) {
  ShapeTransition shape(
    ShapeClipper Function(double progress, TextDirection direction) shape,
  ) => ShapeTransition(progress: progress, shape: shape, child: child);

  return switch (transition) {
    Transition.tapReveal => TapRevealTransition(
      progress: progress,
      origin: origin,
      child: child,
    ),
    Transition.liquid => LiquidTransition(
      progress: progress,
      origin: origin,
      child: child,
    ),
    Transition.depth => DepthTransition(progress: progress, child: child),
    Transition.focus => FocusTransition(progress: progress, child: child),
    Transition.cube => CubeTransition(progress: progress, child: child),
    Transition.swing => SwingTransition(progress: progress, child: child),
    Transition.shutters => shape(
      (p, direction) =>
          ShuttersClipper(p, fromRight: direction == TextDirection.rtl),
    ),
    Transition.mosaic => shape((p, _) => MosaicClipper(p, origin)),
    Transition.bubbles => shape((p, _) => BubblesClipper(p)),
    Transition.drip => shape((p, _) => DripClipper(p)),
    Transition.star => shape((p, _) => StarClipper(p, origin)),
    Transition.diaphragm => DiaphragmTransition(
      progress: progress,
      origin: origin,
      child: child,
    ),
    _ => child,
  };
}

/// How the page under one with [transition] moves. Null when the transition
/// leaves that to the page itself.
Widget Function(BuildContext context, double progress, Widget child)?
motionBelow(Transition? transition) => switch (transition) {
  Transition.liquid => LiquidTransition.below,
  Transition.depth => DepthTransition.below,
  Transition.focus => FocusTransition.below,
  Transition.cube => CubeTransition.below,
  Transition.swing => SwingTransition.below,
  Transition.tapReveal ||
  Transition.shutters ||
  Transition.mosaic ||
  Transition.bubbles ||
  Transition.drip ||
  Transition.star ||
  Transition.diaphragm => TapRevealTransition.below,
  _ => null,
};

/// The page opens as a circle, growing from [origin].
class TapRevealTransition extends MotionTransition {
  const TapRevealTransition({
    super.key,
    required super.progress,
    required this.origin,
    required super.child,
  });

  final Alignment origin;

  /// The page under it stays as it is.
  static Widget below(BuildContext context, double progress, Widget child) =>
      child;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipBehavior: progress >= 1 ? Clip.none : Clip.antiAlias,
    clipper: CircularRevealClipper(
      fraction: progress.clamp(0, 1),
      centerAlignment: origin,
      minRadius: 0,
    ),
    child: child,
  );
}

/// The page flows in from the end edge, in a wave that is highest at the
/// height of [origin].
class LiquidTransition extends MotionTransition {
  const LiquidTransition({
    super.key,
    required super.progress,
    required this.origin,
    required super.child,
  });

  final Alignment origin;

  /// The page under it drifts away from the wave.
  static Widget below(BuildContext context, double progress, Widget child) {
    final toStart = Directionality.of(context) == TextDirection.ltr ? -1 : 1;
    return FractionalTranslation(
      translation: Offset(.14 * progress * toStart, 0),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) => ClipPath(
    clipBehavior: progress >= 1 ? Clip.none : Clip.antiAlias,
    clipper: LiquidClipper(
      progress: progress.clamp(0, 1),
      crest: ((origin.y + 1) / 2).clamp(0, 1),
      fromRight: Directionality.of(context) == TextDirection.ltr,
    ),
    child: child,
  );
}

/// The part of a page a wave has reached. See [LiquidTransition].
class LiquidClipper extends CustomClipper<Path> {
  const LiquidClipper({
    required this.progress,
    required this.crest,
    required this.fromRight,
  });

  final double progress;

  /// The height of the wave's tip, from 0 (top) to 1 (bottom).
  final double crest;
  final bool fromRight;

  static const _steps = 60;

  /// How far the tip is ahead of the rest. Below 1 / pi, the tip reaches the
  /// other side only with the whole page; above it, it stops there on the way.
  static const _height = .3;

  /// How much of the width the page covers at [y] (0 to 1).
  double coverAt(double y) {
    final distance = (y - crest) / .2;
    final wave = math.exp(-distance * distance);
    return (progress + _height * math.sin(math.pi * progress) * wave).clamp(
      0,
      1,
    );
  }

  @override
  Path getClip(Size size) {
    if (progress >= 1) return Path()..addRect(Offset.zero & size);
    if (progress <= 0) return Path();
    final edge = fromRight ? size.width : 0.0;
    Offset at(int i) {
      final cover = coverAt(i / _steps) * size.width;
      return Offset(
        fromRight ? size.width - cover : cover,
        i / _steps * size.height,
      );
    }

    // Curves from middle to middle: lines show their corners on a wide screen.
    var point = at(0);
    final path = Path()
      ..moveTo(edge, 0)
      ..lineTo(point.dx, point.dy);
    for (var i = 1; i <= _steps; i++) {
      final next = at(i);
      final middle = (point + next) / 2;
      path.quadraticBezierTo(point.dx, point.dy, middle.dx, middle.dy);
      point = next;
    }
    return path
      ..lineTo(point.dx, point.dy)
      ..lineTo(edge, size.height)
      ..close();
  }

  @override
  bool shouldReclip(LiquidClipper oldClipper) =>
      progress != oldClipper.progress ||
      crest != oldClipper.crest ||
      fromRight != oldClipper.fromRight;
}

/// The page rises as a sheet, and the one under it sinks back.
class DepthTransition extends MotionTransition {
  const DepthTransition({
    super.key,
    required super.progress,
    required super.child,
  });

  static const _radius = 28.0;

  /// The page under it: smaller, darker and with round corners.
  static Widget below(BuildContext context, double progress, Widget child) =>
      ColoredBox(
        color: const Color(0xFF000000),
        child: Transform.scale(
          scale: 1 - .1 * progress,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_radius * progress),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                color: Color.fromRGBO(0, 0, 0, (.35 * progress).clamp(0, 1)),
              ),
              child: child,
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => FractionalTranslation(
    translation: Offset(0, 1 - progress),
    child: ClipRRect(
      clipBehavior: progress >= 1 ? Clip.none : Clip.antiAlias,
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(_radius * (1 - progress).clamp(0, 1)),
      ),
      child: child,
    ),
  );
}
