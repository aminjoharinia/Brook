import 'package:flutter/widgets.dart';

import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

import '../overlays/dialog_route.dart';

/// Extracts the name of a route based on it's instance type
/// or null if not possible.
String? _extractRouteName(Route? route) {
  if (route?.settings.name != null) {
    return route!.settings.name;
  }

  if (route is BrookPageRoute) {
    return route.routeName;
  }

  if (route is BrookDialogRoute) {
    return 'DIALOG ${route.hashCode}';
  }

  if (route is BrookModalBottomSheetRoute) {
    return 'BOTTOMSHEET ${route.hashCode}';
  }

  return null;
}

/// Logs page changes and overlays through [Brook.log]. [BrookDelegate]
/// always installs one, so apps don't add it.
///
/// It reports nothing else: where the app is comes from [Brook.routing]
/// (read from the router's stack) and changes from
/// `BrookApp(routingCallback:)`.
class BrookObserver extends NavigatorObserver {
  BrookObserver();

  @override
  void didPop(Route route, Route? previousRoute) {
    super.didPop(route, previousRoute);
    final closed = _RouteData.ofRoute(route);
    if (closed.isBottomSheet || closed.isDialog) {
      Brook.log("CLOSE ${closed.name}");
    } else if (closed.isPageRoute) {
      Brook.log("CLOSE TO ROUTE ${closed.name}");
    }
  }

  @override
  void didPush(Route route, Route? previousRoute) {
    super.didPush(route, previousRoute);
    final opened = _RouteData.ofRoute(route);
    if (opened.isBottomSheet || opened.isDialog) {
      Brook.log("OPEN ${opened.name}");
    } else if (opened.isPageRoute) {
      Brook.log("GOING TO ROUTE ${opened.name}");
    }
  }

  @override
  void didRemove(Route route, Route? previousRoute) {
    super.didRemove(route, previousRoute);
    Brook.log("REMOVING ROUTE ${_extractRouteName(route)}");
    Brook.log("PREVIOUS ROUTE ${_extractRouteName(previousRoute)}");
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    Brook.log("REPLACE ROUTE ${_extractRouteName(oldRoute)}");
    Brook.log("NEW ROUTE ${_extractRouteName(newRoute)}");
  }
}

/// Where the app is: a snapshot taken from the router's stack and the open
/// overlays ([Brook.routing], `BrookApp(routingCallback:)`). Immutable;
/// [copyWith] makes a changed copy.
@immutable
class Routing {
  /// Path of the top page (inside nested pages too).
  final String current;

  /// Path of the page under it.
  final String previous;

  /// The top page's arguments.
  final dynamic args;

  /// Path of the page the last change removed, if any.
  final String removed;

  /// The navigator's top route: a page, or a dialog or sheet over it.
  final Route<dynamic>? route;

  /// Whether the last change went back (a pop, a dialog or sheet closed).
  final bool? isBack;

  /// Whether a bottom sheet is open.
  final bool? isBottomSheet;

  /// Whether a dialog is open.
  final bool? isDialog;

  const Routing({
    this.current = '',
    this.previous = '',
    this.args,
    this.removed = '',
    this.route,
    this.isBack,
    this.isBottomSheet,
    this.isDialog,
  });

  Routing copyWith({
    String? current,
    String? previous,
    Object? args = _keep,
    String? removed,
    Object? route = _keep,
    bool? isBack,
    bool? isBottomSheet,
    bool? isDialog,
  }) => Routing(
    current: current ?? this.current,
    previous: previous ?? this.previous,
    args: identical(args, _keep) ? this.args : args,
    removed: removed ?? this.removed,
    route: identical(route, _keep) ? this.route : route as Route<dynamic>?,
    isBack: isBack ?? this.isBack,
    isBottomSheet: isBottomSheet ?? this.isBottomSheet,
    isDialog: isDialog ?? this.isDialog,
  );

  static const _keep = Object();

  /// Same place: equal paths and flags, the same route and arguments
  /// objects.
  @override
  bool operator ==(Object other) =>
      other is Routing &&
      other.current == current &&
      other.previous == previous &&
      other.removed == removed &&
      other.isBack == isBack &&
      other.isDialog == isDialog &&
      other.isBottomSheet == isBottomSheet &&
      identical(other.route, route) &&
      identical(other.args, args);

  @override
  int get hashCode => Object.hash(
    current,
    previous,
    removed,
    isBack,
    isDialog,
    isBottomSheet,
    identityHashCode(route),
    identityHashCode(args),
  );
}

/// This is basically a util for rules about 'what a route is'
class _RouteData {
  final bool isPageRoute;
  final bool isBottomSheet;
  final bool isDialog;
  final String? name;

  const _RouteData({
    required this.name,
    required this.isPageRoute,
    required this.isBottomSheet,
    required this.isDialog,
  });

  factory _RouteData.ofRoute(Route? route) {
    return _RouteData(
      name: _extractRouteName(route),
      isPageRoute: route is BrookPageRoute,
      isDialog: route is BrookDialogRoute,
      isBottomSheet: route is BrookModalBottomSheetRoute,
    );
  }
}
