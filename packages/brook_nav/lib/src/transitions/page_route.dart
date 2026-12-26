import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'package:brook_state/brook_state.dart';
import 'package:brook_nav/brook_nav.dart';

import '../app/brook_root.dart';
import 'motion_transitions.dart';

class BrookPageRoute<T> extends PageRoute<T>
    with BrookPageRouteTransitionMixin<T> {
  /// Creates a page route for use in an iOS designed app.
  ///
  /// The [builder], [maintainState], and [fullscreenDialog] arguments must not
  /// be null.
  BrookPageRoute({
    super.settings,
    this.transitionDuration = const Duration(milliseconds: 300),
    this.reverseTransitionDuration = const Duration(milliseconds: 300),
    this.opaque = true,
    this.parameter,
    this.gestureWidth,
    this.curve,
    this.alignment,
    this.transition,
    this.popGesture,
    this.customTransition,
    this.barrierDismissible = false,
    this.barrierColor,
    Binding? binding,
    List<Binding> bindings = const [],
    this.routeName,
    this.page,
    this.title,
    this.showCupertinoParallax = true,
    this.barrierLabel,
    this.maintainState = true,
    super.fullscreenDialog,
  }) : bindings = (binding == null) ? bindings : [...bindings, binding];

  @override
  final Duration transitionDuration;
  @override
  final Duration reverseTransitionDuration;

  final BrookPageBuilder? page;
  final String? routeName;
  final CustomTransition? customTransition;
  final List<Binding> bindings;
  final Map<String, String>? parameter;

  @override
  final bool showCupertinoParallax;

  @override
  final bool opaque;
  final bool? popGesture;

  @override
  final bool barrierDismissible;
  final Transition? transition;
  final Curve? curve;
  final Alignment? alignment;

  @override
  final Color? barrierColor;

  @override
  final String? barrierLabel;

  @override
  final bool maintainState;

  @override
  void dispose() {
    super.dispose();
    _child = null;
    _scope?.close();
    _scope = null;
  }

  /// Where [Transition.tapReveal] and [Transition.liquid] start from.
  Alignment? _tapped;

  @override
  void install() {
    super.install();
    // Not the bare name: that is Brook's own `navigator`, the root one.
    _tapped = TapOrigin.take(this.navigator!);
  }

  /// The transition this page moves with; null for a custom one.
  Transition? get _moving {
    if (customTransition != null) return null;
    if (transition != null || fullscreenDialog) return transition;
    return BrookRootState.maybeController?.defaultTransition;
  }

  /// [value] of the animation, with the curve. A finger moves the page
  /// evenly; a page that names no curve (they are linear) gets a softer one.
  @internal
  double motionProgress(double value, {Curve soft = Curves.easeInOutCubic}) {
    if (popGestureInProgress) return value;
    final own = curve;
    final used = own == null || own == Curves.linear ? soft : own;
    return used.transform(value.clamp(0, 1));
  }

  /// This page [value] of the way in, for the transitions of
  /// `motion_transitions.dart`.
  @internal
  Widget buildMotion(double value, Widget child) {
    return motionPage(_moving, motionProgress(value), motionOrigin, child);
  }

  /// Where a transition that starts from a place does so.
  @internal
  Alignment get motionOrigin => alignment ?? _tapped ?? Alignment.center;

  /// Whether this page opens through an [OutlineTransition], its own or the
  /// app's.
  bool get _hasOutline {
    if (customTransition != null) return customTransition is OutlineTransition;
    if (_moving != null || fullscreenDialog) return false;
    return BrookRootState.maybeController?.config.customTransition
        is OutlineTransition;
  }

  /// The page above this one, also while it leaves.
  BrookPageRoute<dynamic>? _pageAbove;

  void _setAbove(Route<dynamic>? next) {
    _pageAbove = next is BrookPageRoute && canTransitionTo(next) ? next : null;
  }

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    _setAbove(nextRoute);
    super.didChangeNext(nextRoute);
  }

  @override
  void didPopNext(Route<dynamic> nextRoute) {
    _setAbove(nextRoute);
    super.didPopNext(nextRoute);
  }

  /// A page opening above with one of the `motion_transitions.dart` decides
  /// how this one moves, whatever transition this one has: it stays in place
  /// under a circle, drifts from a wave, sinks under a sheet.
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final above = _pageAbove;
    final below = above != null && above._hasOutline
        ? TapRevealTransition.below
        : motionBelow(above?._moving);
    if (below == null || secondaryAnimation.isDismissed) {
      return super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    return below(
      context,
      above!.motionProgress(secondaryAnimation.value),
      super.buildTransitions(
        context,
        animation,
        kAlwaysDismissedAnimation,
        child,
      ),
    );
  }

  bool _handledPopInternally = false;

  /// Tells the system when a drawer (or anything else with a
  /// [LocalHistoryEntry]) opens or closes in this page, as Flutter does for
  /// a `PopScope`: Android closes the app on back without asking it, unless
  /// it was told that the app wants the press.
  @override
  void changedInternalState() {
    super.changedInternalState();
    if (willHandlePopInternally == _handledPopInternally) return;
    _handledPopInternally = willHandlePopInternally;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _notifyCanPop());
    } else {
      _notifyCanPop();
    }
  }

  void _notifyCanPop() {
    if (!isCurrent) return;
    final context = subtreeContext;
    if (context == null || !context.mounted) return;
    NavigationNotification(
      canHandlePop:
          willHandlePopInternally ||
          popDisposition == RoutePopDisposition.doNotPop,
    ).dispatch(context);
  }

  Widget? _child;

  /// The page's scope, when it has bindings: they register in it, and it
  /// closes (with everything in it) when the route is disposed.
  BrookScope? _scope;

  /// The page's own scope, if it has one.
  BrookScope? get scope => _scope;

  Widget _getChild(BuildContext context) {
    if (_child != null) return _child!;
    final pageToBuild = page!;
    if (bindings.isEmpty) return _child = pageToBuild();

    final scope = _scope = BrookScope(
      name: routeName ?? settings.name,
      parent: DependencyScope.maybeOf(context),
    );
    final built = scope.run(() {
      for (final binding in bindings) {
        binding.dependencies();
      }
      return pageToBuild();
    });
    return _child = ScopeProvider(scope: scope, child: built);
  }

  @override
  Widget buildContent(BuildContext context) {
    return _getChild(context);
  }

  @override
  final String? title;

  @override
  String get debugLabel => '${super.debugLabel}(${settings.name})';

  @override
  final double Function(BuildContext context)? gestureWidth;
}
