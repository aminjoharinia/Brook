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
}

typedef BrookPageBuilder = Widget Function();
typedef BrookRouteAwarePageBuilder<T> = Widget Function([
  BrookPageRoute<T>? route,
]);
