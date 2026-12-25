import 'package:flutter/widgets.dart';

/// Kinds of overlay routes [BrookOverlays] counts.
enum OverlayKind { dialog, bottomSheet }

/// Knows the open dialogs and bottom sheets, on any navigator.
///
/// `Brook.isDialogOpen` / `Brook.isBottomSheetOpen` read these counts, so
/// they work with any router delegate, without a navigator observer.
abstract final class BrookOverlays {
  /// The open ones, oldest first.
  static final _open = <CountedOverlay<dynamic>>[];

  /// Notifies when an overlay opens or closes.
  static final Listenable changes = _changes;
  static final _changes = _Changes();

  static int get dialogs => _count(OverlayKind.dialog);
  static int get bottomSheets => _count(OverlayKind.bottomSheet);

  static int _count(OverlayKind kind) =>
      _open.where((route) => route.overlayKind == kind).length;

  /// The open overlays of these [kinds], newest first, on [navigator] or (when
  /// null) on any. Those under a page opened later are left out: closing
  /// overlays from that page does not reach them.
  static List<CountedOverlay<dynamic>> open(
    Set<OverlayKind> kinds, {
    NavigatorState? navigator,
  }) => [
    for (final route in _open.reversed)
      if (kinds.contains(route.overlayKind) &&
          route.isActive &&
          (navigator == null || identical(route.navigator, navigator)) &&
          !route._isUnderPage)
        route,
  ];

  /// Forgets every overlay (the app was torn down).
  static void reset() => _open.clear();
}

class _Changes extends ChangeNotifier {
  void notify() => notifyListeners();
}

/// Counts a route in [BrookOverlays] from the moment it's pushed until it's
/// popped or removed.
mixin CountedOverlay<T> on Route<T> {
  OverlayKind get overlayKind;

  bool _counted = false;

  /// The route above this one, as the navigator tells it.
  Route<dynamic>? _above;

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    _above = nextRoute;
    super.didChangeNext(nextRoute);
  }

  // Called instead of didChangeNext when the one above goes and none is left.
  @override
  void didPopNext(Route<dynamic> nextRoute) {
    _above = null;
    super.didPopNext(nextRoute);
  }

  bool get _isUnderPage {
    var above = _above;
    while (above is CountedOverlay) {
      above = above._above;
    }
    return above != null && above is! PopupRoute;
  }

  @override
  void install() {
    super.install();
    if (!_counted) {
      _counted = true;
      BrookOverlays._open.add(this);
      BrookOverlays._changes.notify();
    }
  }

  void _uncount() {
    if (!_counted) return;
    _counted = false;
    BrookOverlays._open.remove(this);
    BrookOverlays._changes.notify();
  }

  @override
  void didComplete(T? result) {
    _uncount();
    super.didComplete(result);
  }

  @override
  void dispose() {
    _uncount();
    super.dispose();
  }
}
