import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart';

import 'package:brook_state/brook_state.dart';
import 'package:brook_nav/brook_nav.dart';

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
