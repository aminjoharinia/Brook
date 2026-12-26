import 'package:material_ui/material_ui.dart';

import 'package:brook_core/brook_core.dart';
import 'package:brook_state/brook_state.dart';
import 'package:brook_nav/brook_nav.dart';

import '../app/brook_root.dart';

/// It replaces the Flutter Navigator, but needs no context.
/// You can to use navigator.push(YourRoute()) rather
/// Navigator.push(context, YourRoute());
NavigatorState? get navigator => BrookNavigationExt(Brook).navigator;

extension BrookNavigationExt on BrookInterface {
  /// **Navigation.push()** shortcut.<br><br>
  ///
  /// Pushes a new `page` to the stack
  ///
  /// It has the advantage of not needing context,
  /// so you can call from your business logic
  ///
  /// You can set a custom [transition], and a transition [duration].
  ///
  /// You can send any type of value to the other route in the [arguments].
  ///
  /// Just like native routing in Flutter, you can push a route
  /// as a [fullscreenDialog],
  ///
  /// [id] is for when you are using nested navigation,
  /// as explained in documentation
  ///
  /// If you want the same behavior of ios that pops a route when the user drag,
  /// you can set [popGesture] to true
  ///
  /// If you're using the [Binding] api, you must define it here
  ///
  /// By default, Brook will prevent you from push a route that you already in,
  /// if you want to push anyway, set [preventDuplicates] to false
  Future<T?>? to<T extends Object?>(
    Widget Function() page, {
    bool? opaque,
    Transition? transition,
    CustomTransition? customTransition,
    Curve? curve,
    Duration? duration,
    String? id,
    String? routeName,
    bool fullscreenDialog = false,
    dynamic arguments,
    List<Binding> bindings = const [],
    bool preventDuplicates = true,
    bool? popGesture,
    bool showCupertinoParallax = true,
    double Function(BuildContext context)? gestureWidth,
    PreventDuplicateHandlingMode preventDuplicateHandlingMode =
        PreventDuplicateHandlingMode.reorderRoutes,
  }) {
    return searchDelegate(id).to(
      page,
      opaque: opaque,
      transition: transition,
      customTransition: customTransition,
      curve: curve,
      duration: duration,
      id: id,
      routeName: routeName,
      fullscreenDialog: fullscreenDialog,
      arguments: arguments,
      bindings: bindings,
      preventDuplicates: preventDuplicates,
      popGesture: popGesture,
      showCupertinoParallax: showCupertinoParallax,
      gestureWidth: gestureWidth,
      preventDuplicateHandlingMode: preventDuplicateHandlingMode,
    );
  }

  /// **Navigation.pushNamed()** shortcut.<br><br>
  ///
  /// Pushes a new named `page` to the stack.
  ///
  /// It has the advantage of not needing context, so you can call
  /// from your business logic.
  ///
  /// You can send any type of value to the other route in the [arguments].
  ///
  /// [id] is for when you are using nested navigation,
  /// as explained in documentation
  ///
  /// By default, Brook will prevent you from push a route that you already in,
  /// if you want to push anyway, set [preventDuplicates] to false
  ///
  /// Note: Always put a slash on the route ('/page1'), to avoid unexpected errors
  Future<T?>? toNamed<T>(
    String page, {
    dynamic arguments,
    dynamic id,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
  }) {
    return searchDelegate(id).toNamed(
      page,
      arguments: arguments,
      id: id,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
    );
  }

  /// **Navigation.pushReplacementNamed()** shortcut.<br><br>
  ///
  /// Pop the current named `page` in the stack and push a new one in its place
  ///
  /// It has the advantage of not needing context, so you can call
  /// from your business logic.
  ///
  /// You can send any type of value to the other route in the [arguments].
  ///
  /// [id] is for when you are using nested navigation,
  /// as explained in documentation
  ///
  /// By default, Brook will prevent you from push a route that you already in,
  /// if you want to push anyway, set [preventDuplicates] to false
  ///
  /// Note: Always put a slash on the route ('/page1'), to avoid unexpected errors
  Future<T?>? offNamed<T>(
    String page, {
    dynamic arguments,
    String? id,
    Map<String, String>? parameters,
  }) {
    return searchDelegate(id)
        .offNamed(page, arguments: arguments, id: id, parameters: parameters);
  }

  /// **Navigation.popUntil()** shortcut.<br><br>
  ///
  /// Calls pop several times in the stack until [predicate] returns true
  ///
  /// [id] is for when you are using nested navigation,
  /// as explained in documentation
  ///
  /// [predicate] can be used like this:
  /// `Brook.until((route) => Brook.currentRoute == '/home')`so when you get to home page,
  ///
  /// or also like this:
  /// `Brook.until((route) => !Brook.isDialogOpen())`, to make sure the
  /// dialog is closed
  void until(bool Function(BrookPage<dynamic>) predicate, {String? id}) {
    return searchDelegate(id).backUntil(predicate);
  }

  /// Closes every open dialog and bottom sheet, then goes back to the first
  /// page of the stack (sign-out, "back to home").
  ///
  /// The Brook form of GetX's `Get.until((route) => route.isFirst)`, which
  /// pages cannot express (a [BrookPage] has no `isFirst`). Snackbars stay.
  /// [id] picks a nested navigator. Does nothing when already on the first
  /// page with no dialog open.
  void backToFirst({String? id}) {
    closeAllDialogsAndBottomSheets(id);
    // The stack always keeps its bottom page, so popping until nothing
    // matches stops there.
    searchDelegate(id).backUntil((_) => false);
  }

  /// **Navigation.pushNamedAndRemoveUntil()** shortcut.<br><br>
  ///
  /// Push the given named `page`, and then pop several pages in the stack
  /// until [predicate] returns true
  ///
  /// You can send any type of value to the other route in the [arguments].
  ///
  /// [id] is for when you are using nested navigation,
  /// as explained in documentation
  ///
  /// [predicate] can be used like this:
  /// `Brook.offNamedUntil(page, ModalRoute.withName('/home'))`
  /// to pop routes in stack until home,
  /// or like this:
  /// `Brook.offNamedUntil((route) => !Brook.isDialogOpen())`,
  /// to make sure the dialog is closed
  ///
  /// Note: Always put a slash on the route name ('/page1'), to avoid unexpected errors
  Future<T?>? offNamedUntil<T>(
    String page,
    bool Function(BrookPage<dynamic>)? predicate, {
    String? id,
    dynamic arguments,
    Map<String, String>? parameters,
  }) {
    return searchDelegate(id).offNamedUntil<T>(
      page,
      predicate: predicate,
      id: id,
      arguments: arguments,
      parameters: parameters,
    );
  }

  /// **Navigation.popAndPushNamed()** shortcut.<br><br>
  ///
  /// Pop the current named page and pushes a new `page` to the stack
  /// in its place
  ///
  /// You can send any type of value to the other route in the [arguments].
  /// It is very similar to `offNamed()` but use a different approach
  ///
  /// The `offNamed()` pop a page, and goes to the next. The
  /// `offAndToNamed()` goes to the next page, and removes the previous one.
  /// The route transition animation is different.
  Future<T?>? offAndToNamed<T>(
    String page, {
    dynamic arguments,
    String? id,
    dynamic result,
    Map<String, String>? parameters,
  }) {
    return searchDelegate(id).backAndtoNamed(
      page,
      arguments: arguments,
      result: result,
      parameters: parameters,
    );
  }

  /// **Navigation.removeRoute()** shortcut.<br><br>
  ///
  /// Remove a specific [route] from the stack
  ///
  /// [id] is for when you are using nested navigation,
  /// as explained in documentation
  void removeRoute(String name, {String? id}) {
    return searchDelegate(id).removeRoute(name);
  }

  /// **Navigation.pushNamedAndRemoveUntil()** shortcut.<br><br>
  ///
  /// Push a named `page` and pop several pages in the stack
  /// until [predicate] returns true. [predicate] is optional
  ///
  /// It has the advantage of not needing context, so you can
  /// call from your business logic.
  ///
  /// You can send any type of value to the other route in the [arguments].
  ///
  /// [predicate] can be used like this:
  /// `Brook.until((route) => Brook.currentRoute == '/home')`so when you get to home page,
  /// or also like
  /// `Brook.until((route) => !Brook.isDialogOpen())`, to make sure the dialog
  /// is closed
  ///
  /// [id] is for when you are using nested navigation,
  /// as explained in documentation
  ///
  /// Note: Always put a slash on the route ('/page1'), to avoid unexpected errors
  Future<T?>? offAllNamed<T>(
    String newRouteName, {
    dynamic arguments,
    String? id,
    Map<String, String>? parameters,
  }) {
    return searchDelegate(id).offAllNamed<T>(
      newRouteName,
      arguments: arguments,
      id: id,
      parameters: parameters,
    );
  }

  /// **Navigation.popUntil()** shortcut.<br><br>
  ///
  /// Pop the current page, snackbar, dialog or bottomsheet in the stack
  ///
  /// if your set [closeOverlays] to true, Brook.back() will close the
  /// currently open snackbar/dialog/bottomsheet AND the current page
  ///
  /// [id] is for when you are using nested navigation,
  /// as explained in documentation
  ///
  /// It has the advantage of not needing context, so you can call
  /// from your business logic.
  void back<T>({T? result, int times = 1, String? id}) {
    if (times < 1) times = 1;

    // Snackbars, dialogs and bottom sheets close before pages. A snackbar
    // is an overlay, not a route; dialogs and sheets are popup routes on
    // the navigator.
    if (times == 1 && isSnackbarOpen) {
      closeCurrentSnackbar();
      return;
    }

    final delegate = searchDelegate(id);
    final nav = delegate.navigatorKey.currentState;
    if (times == 1) {
      final popup = delegate.popupNavigator;
      if (popup != null) return popup.pop<T>(result);
      if (delegate.canBack) return delegate.back<T>(result);
      // A route pushed on the navigator directly (Navigator.push).
      if (nav?.canPop() == true) return nav!.pop<T>(result);
      return;
    }

    // Each open dialog or sheet counts as one step, then pages.
    var popups = 0;
    nav?.popUntil((route) {
      if (route is PopupRoute && popups < times) {
        popups++;
        return false;
      }
      return true;
    });
    final pages = times - popups;
    if (pages < 1) return;
    var count = 0;
    delegate.backUntil((route) => count++ == pages);
  }

  /// **Navigation.pushReplacement()** shortcut .<br><br>
  ///
  /// Pop the current page and pushes a new `page` to the stack
  ///
  /// It has the advantage of not needing context,
  /// so you can call from your business logic
  ///
  /// You can set a custom [transition], define a Tween [curve],
  /// and a transition [duration].
  ///
  /// You can send any type of value to the other route in the [arguments].
  ///
  /// Just like native routing in Flutter, you can push a route
  /// as a [fullscreenDialog],
  ///
  /// [id] is for when you are using nested navigation,
  /// as explained in documentation
  ///
  /// If you want the same behavior of ios that pops a route when the user drag,
  /// you can set [popGesture] to true
  ///
  /// If you're using the [Binding] api, you must define it here
  ///
  /// By default, Brook will prevent you from push a route that you already in,
  /// if you want to push anyway, set [preventDuplicates] to false
  Future<T?>? off<T>(
    Widget Function() page, {
    bool? opaque,
    Transition? transition,
    CustomTransition? customTransition,
    Curve? curve,
    bool? popGesture,
    String? id,
    String? routeName,
    dynamic arguments,
    List<Binding> bindings = const [],
    bool fullscreenDialog = false,
    bool preventDuplicates = true,
    Duration? duration,
    double Function(BuildContext context)? gestureWidth,
  }) {
    return searchDelegate(id).off(
      page,
      opaque: opaque ?? true,
      transition: transition,
      customTransition: customTransition,
      curve: curve,
      popGesture: popGesture,
      id: id,
      routeName: routeName,
      arguments: arguments,
      bindings: bindings,
      fullscreenDialog: fullscreenDialog,
      preventDuplicates: preventDuplicates,
      duration: duration,
      gestureWidth: gestureWidth,
    );
  }

  Future<T?> offUntil<T>(
    Widget Function() page,
    bool Function(BrookPage) predicate, [
    Object? arguments,
    String? id,
  ]) {
    return searchDelegate(id).offUntil(page, predicate, arguments);
  }

  ///
  /// Push a `page` and pop several pages in the stack
  /// until [predicate] returns true. [predicate] is optional
  ///
  /// It has the advantage of not needing context,
  /// so you can call from your business logic
  ///
  /// You can set a custom [transition], a [curve] and a transition [duration].
  ///
  /// You can send any type of value to the other route in the [arguments].
  ///
  /// Just like native routing in Flutter, you can push a route
  /// as a [fullscreenDialog],
  ///
  /// [predicate] can be used like this:
  /// `Brook.until((route) => Brook.currentRoute == '/home')`so when you get to home page,
  /// or also like
  /// `Brook.until((route) => !Brook.isDialogOpen())`, to make sure the dialog
  /// is closed
  ///
  /// [id] is for when you are using nested navigation,
  /// as explained in documentation
  ///
  /// If you want the same behavior of ios that pops a route when the user drag,
  /// you can set [popGesture] to true
  ///
  /// If you're using the [Binding] api, you must define it here
  ///
  /// By default, Brook will prevent you from push a route that you already in,
  /// if you want to push anyway, set [preventDuplicates] to false
  Future<T?>? offAll<T>(
    Widget Function() page, {
    bool Function(BrookPage<dynamic>)? predicate,
    bool? opaque,
    bool? popGesture,
    String? id,
    String? routeName,
    dynamic arguments,
    List<Binding> bindings = const [],
    bool fullscreenDialog = false,
    Transition? transition,
    CustomTransition? customTransition,
    Curve? curve,
    Duration? duration,
    double Function(BuildContext context)? gestureWidth,
  }) {
    return searchDelegate(id).offAll<T>(
      page,
      predicate: predicate,
      opaque: opaque ?? true,
      popGesture: popGesture,
      id: id,
      routeName: routeName,
      arguments: arguments,
      bindings: bindings,
      fullscreenDialog: fullscreenDialog,
      transition: transition,
      customTransition: customTransition,
      curve: curve,
      duration: duration,
      gestureWidth: gestureWidth,
    );
  }

  GlobalKey<NavigatorState>? addKey(GlobalKey<NavigatorState> newKey) {
    return rootController.addKey(newKey);
  }

  BrookDelegate? nestedKey(String? key) {
    return rootController.nestedKey(key);
  }

  /// The root delegate, or the one registered under [k] with
  /// [nestedKey] (an independent navigator).
  BrookDelegate searchDelegate(String? k) {
    if (k == null) return Brook.rootController.rootDelegate;
    final delegate = keys[k];
    if (delegate == null) {
      throw FlutterError(
        'No navigator with id "$k".\n'
        'Register one with Brook.nestedKey("$k") and give it to a Router '
        'before navigating with id: "$k".',
      );
    }
    return delegate;
  }

  /// give name from current route
  String get currentRoute => routing.current;

  /// give name from previous route
  String get previousRoute => routing.previous;

  /// check a raw current route
  Route<dynamic>? get rawRoute => routing.route;

  /// check if default opaque route is enable
  bool get isOpaqueRouteDefault => defaultOpaqueRoute;

  /// The root navigator's key. Throws when no [BrookApp] is mounted; use
  /// [navigator] where that can happen.
  GlobalKey<NavigatorState> get key => rootController.key;

  /// The root [NavigatorState], or `null` when no [BrookApp] is mounted (or it
  /// has not built its navigator yet).
  ///
  /// For code that may run without an app: widget tests that pump a page
  /// alone, toasts, sign-out. GetX code read `Get.key.currentState`, which was
  /// null there; `Brook.key` throws instead.
  NavigatorState? get navigator =>
      BrookRootState.maybeController?.key.currentState;

  Map<String, BrookDelegate> get keys => rootController.keys;

  BrookRootState get rootController => BrookRootState.controller;

  ConfigData get _getxController => BrookRootState.controller.config;

  bool? get defaultPopGesture => _getxController.defaultPopGesture;
  bool get defaultOpaqueRoute => _getxController.defaultOpaqueRoute;

  /// How pages that name no transition open: the app's `defaultTransition`, or
  /// what suits its theme.
  ///
  /// Set it to change that while the app runs, from a settings page for
  /// example; null goes back to the theme's. It ends [randomTransitions].
  /// Pages that are open already go back the way they came.
  Transition? get defaultTransition => rootController.defaultTransition;
  set defaultTransition(Transition? transition) => rootController
    ..appTransition = transition
    ..randomTransitions = null;

  /// The transitions pages open with in turn, picked at random; null for none.
  /// Can be set while the app runs, as [defaultTransition] can.
  List<Transition>? get randomTransitions => rootController.randomTransitions;
  set randomTransitions(List<Transition>? transitions) =>
      rootController.randomTransitions = transitions;

  /// Whether pages open with a quick fade, whatever transition they have (one
  /// with `Transition.noTransition` still has none).
  ///
  /// Follows the phone's "reduce motion" setting, unless the app's
  /// `reduceMotion` or this names a value; set it to null to follow it again.
  bool get reduceMotion => rootController.reducesMotion;
  set reduceMotion(bool? reduce) => rootController.reduceMotion = reduce;

  /// How fast pages open and close: 1.5 is one and a half times as fast, .5
  /// half as fast. It applies to every page, also those with a duration of
  /// their own, but not to the short fade of [reduceMotion].
  ///
  /// Set it to change that from now on, also for how the pages that are open
  /// close. Throws an [ArgumentError] when it is not above 0.
  double get transitionSpeed => rootController.transitionSpeed;
  set transitionSpeed(double speed) => rootController.transitionSpeed = speed;

  Duration get defaultTransitionDuration {
    return rootController.transitionDuration ??
        _getxController.defaultTransitionDuration;
  }

  Curve get defaultTransitionCurve => _getxController.defaultTransitionCurve;

  Curve get defaultDialogTransitionCurve {
    return _getxController.defaultDialogTransitionCurve;
  }

  Duration get defaultDialogTransitionDuration {
    return _getxController.defaultDialogTransitionDuration;
  }

  /// Where the app is: read from the root delegate's stack (`current` is
  /// the top page's path, nested pages included) and the open overlays.
  Routing get routing =>
      BrookRootState.maybeController?.rootDelegate.routing ?? Routing();

  bool get _shouldUseMock => BrookTestMode.active && !BrookRoot.treeInitialized;

  /// give current arguments
  dynamic get arguments {
    return args();
  }

  T args<T>() {
    if (_shouldUseMock) {
      return BrookTestMode.arguments as T;
    }
    return rootController.rootDelegate.arguments<T>();
  }

  set testMode(bool isTest) => BrookTestMode.active = isTest;

  bool get testMode => BrookTestMode.active;

  Map<String, String?> get parameters {
    if (_shouldUseMock) {
      return BrookTestMode.parameters;
    }

    return rootController.rootDelegate.parameters;
  }

  /// Casts the stored router delegate to a desired type
  TDelegate? delegate<TDelegate extends RouterDelegate<TPage>, TPage>() =>
      _getxController.routerDelegate as TDelegate?;
}
