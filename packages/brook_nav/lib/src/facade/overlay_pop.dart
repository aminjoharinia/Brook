import 'package:flutter/widgets.dart';

import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

Route<dynamic>? _topOf(NavigatorState navigator) {
  Route<dynamic>? top;
  navigator.popUntil((route) {
    top = route;
    return true;
  });
  return top;
}

/// Pops the top route when it's a popup (dialog, sheet, menu): of the
/// navigator for [id], or without one of the navigator back would close it
/// on (the root's, then an outlet's). Never pops a page.
void popTopOverlay<T>(String? id, [T? result]) {
  final delegate = Brook.searchDelegate(id);
  final navigator = id == null
      ? delegate.popupNavigator
      : delegate.navigatorKey.currentState;
  if (navigator == null || _topOf(navigator) is! PopupRoute) return;
  navigator.pop(result);
}

/// Closes the open overlays of these [kinds], and no other: [all] of them, or
/// the newest one of each kind. On the navigator for [id], or on any.
///
/// The newest one gets the [result].
void closeOverlaysOf(
  Set<OverlayKind> kinds, {
  required bool all,
  String? id,
  Object? result,
}) {
  NavigatorState? only;
  if (id != null) {
    only = Brook.searchDelegate(id).navigatorKey.currentState;
    if (only == null) return;
  }
  final closed = <OverlayKind>{};
  var value = result;
  for (final route in BrookOverlays.open(kinds, navigator: only)) {
    if (!closed.add(route.overlayKind) && !all) continue;
    // Closing the one before may have closed this one too.
    if (!route.isActive) continue;
    final navigator = route.navigator!;
    if (all) _popForeignPopups(navigator);
    if (route.isCurrent) {
      navigator.pop(value);
    } else {
      // Another overlay is above it, and stays.
      navigator.removeRoute(route, value);
    }
    value = null;
  }
}

/// Pops the menus and Flutter's own dialogs on top, opened from the overlays
/// about to close.
void _popForeignPopups(NavigatorState navigator) {
  while (true) {
    final top = _topOf(navigator);
    if (top is! PopupRoute || top is CountedOverlay) return;
    navigator.pop();
    if (top.isActive) return;
  }
}
