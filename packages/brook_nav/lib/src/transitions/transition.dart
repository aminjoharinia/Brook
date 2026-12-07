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
}

typedef BrookPageBuilder = Widget Function();
typedef BrookRouteAwarePageBuilder<T> = Widget Function([
  BrookPageRoute<T>? route,
]);
