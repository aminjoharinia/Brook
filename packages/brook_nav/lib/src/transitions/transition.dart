import 'package:flutter/widgets.dart';

import 'page_route.dart';

enum Transition {
  fade,
  fadeIn,
  rightToLeft,
  leftToRight,
  upToDown,
  downToUp,
  rightToLeftWithFade,
  leftToRightWithFade,
  zoom,
  topLevel,
  noTransition,
  cupertino,
  cupertinoDialog,
  size,
  circularReveal,
  native,

  /// The page opens as a circle from the place that was tapped, or from the
  /// `alignment` of the page. From the center when neither is known.
  tapReveal,

  /// The page flows in from the side in a wave, highest where the tap was (or
  /// at the `alignment` of the page), while the page under it drifts away.
  liquid,

  /// The page rises as a sheet, while the page under it sinks back.
  depth,

  /// The page comes into focus while the one under it blurs away. Blurring a
  /// heavy page can be slow on old phones.
  focus,

  /// The two pages are neighbouring faces of a cube that turns.
  cube,

  /// The page swings in like a door.
  swing,

  /// The page shows through strips that open one after another.
  shutters,

  /// Tiles pop up in a ripple around the place that was tapped (or the
  /// `alignment` of the page).
  mosaic,

  /// Bubbles rise from the bottom and grow into the page.
  bubbles,

  /// The page runs down from the top like paint.
  drip,

  /// A star spins open from the place that was tapped (or the `alignment` of
  /// the page).
  star,

  /// The blades of a camera's diaphragm turn open around the place that was
  /// tapped (or the `alignment` of the page).
  diaphragm;

  /// Every transition with a motion of its own, for `randomTransitions` of the
  /// app: without [noTransition], [native] and [cupertinoDialog].
  static const all = [
    fade,
    fadeIn,
    rightToLeft,
    leftToRight,
    upToDown,
    downToUp,
    rightToLeftWithFade,
    leftToRightWithFade,
    zoom,
    topLevel,
    cupertino,
    size,
    circularReveal,
    tapReveal,
    liquid,
    depth,
    focus,
    cube,
    swing,
    shutters,
    mosaic,
    bubbles,
    drip,
    star,
    diaphragm,
  ];
}

typedef BrookPageBuilder = Widget Function();
typedef BrookRouteAwarePageBuilder<T> = Widget Function([
  BrookPageRoute<T>? route,
]);
