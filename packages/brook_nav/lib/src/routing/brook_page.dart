// ignore_for_file: overridden_fields

import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:brook_state/brook_state.dart';
import 'package:brook_nav/brook_nav.dart';

import '../app/brook_root.dart';

class BrookPage<T> extends Page<T> {
  final BrookPageBuilder page;
  final bool? popGesture;
  final Map<String, String>? parameters;
  final String? title;
  final Transition? transition;
  final Curve curve;
  final bool? participatesInRootNavigator;
  final Alignment? alignment;
  final bool maintainState;
  final bool opaque;
  final double Function(BuildContext context)? gestureWidth;
  final Binding? binding;
  final List<Binding> bindings;
  final CustomTransition? customTransition;
  final Duration? transitionDuration;
  final Duration? reverseTransitionDuration;
  final bool fullscreenDialog;
  final bool preventDuplicates;
  final Completer<T?>? completer;

  /// Saves this page's arguments when the app is restored after the system
  /// closed it (`restorationScopeId:` of the app), if they are more than a
  /// text, a number or a boolean. Without it such a page is not restored.
  final RestorableArguments<dynamic>? restorableArguments;

  @override
  final Object? arguments;

  @override
  final String name;

  final bool inheritParentPath;

  final List<BrookPage> children;

  /// Runs before a navigation to this page or to one of its [children]
  /// (outer pages first); see [BrookRedirect].
  final BrookRedirect? redirect;

  /// Called when an entry for this page goes on the stack.
  final BrookPageCallback? onEnter;

  /// Called when an entry for this page leaves the stack.
  final BrookPageCallback? onLeave;
  final bool showCupertinoParallax;

  final PreventDuplicateHandlingMode preventDuplicateHandlingMode;

  static void _defaultPopInvokedHandler(bool didPop, Object? result) {}

  BrookPage({
    required this.name,
    required this.page,
    this.title,
    this.participatesInRootNavigator,
    this.gestureWidth,
    this.maintainState = true,
    this.curve = Curves.linear,
    this.alignment,
    this.parameters,
    this.opaque = true,
    this.transitionDuration,
    this.reverseTransitionDuration,
    this.popGesture,
    this.binding,
    this.bindings = const [],
    this.transition,
    this.customTransition,
    this.fullscreenDialog = false,
    this.children = const <BrookPage>[],
    this.redirect,
    this.onEnter,
    this.onLeave,
    this.arguments,
    this.showCupertinoParallax = true,
    this.preventDuplicates = true,
    this.preventDuplicateHandlingMode =
        PreventDuplicateHandlingMode.reorderRoutes,
    this.completer,
    this.restorableArguments,
    this.inheritParentPath = true,
    LocalKey? key,
    super.canPop,
    super.onPopInvoked = _defaultPopInvokedHandler,
    super.restorationId,
  }) : assert(
         name.startsWith('/'),
         'It is necessary to start route name [$name] with a slash: /$name',
       ),
       super(key: key ?? ValueKey(name), name: name);

  BrookPage<T> copyWith({
    LocalKey? key,
    String? name,
    BrookPageBuilder? page,
    bool? popGesture,
    Map<String, String>? parameters,
    String? title,
    Transition? transition,
    Curve? curve,
    Alignment? alignment,
    bool? maintainState,
    bool? opaque,
    List<Binding>? bindings,
    Binding? binding,
    CustomTransition? customTransition,
    Duration? transitionDuration,
    Duration? reverseTransitionDuration,
    bool? fullscreenDialog,
    RouteSettings? settings,
    List<BrookPage<T>>? children,
    BrookRedirect? redirect,
    BrookPageCallback? onEnter,
    BrookPageCallback? onLeave,
    bool? preventDuplicates,
    PreventDuplicateHandlingMode? preventDuplicateHandlingMode,
    double Function(BuildContext context)? gestureWidth,
    bool? participatesInRootNavigator,
    Object? arguments,
    bool? showCupertinoParallax,
    Completer<T?>? completer,
    bool? inheritParentPath,
    bool? canPop,
    PopInvokedWithResultCallback<T>? onPopInvoked,
    String? restorationId,
    RestorableArguments<dynamic>? restorableArguments,
  }) {
    return BrookPage(
      key: key ?? this.key,
      participatesInRootNavigator:
          participatesInRootNavigator ?? this.participatesInRootNavigator,
      preventDuplicates: preventDuplicates ?? this.preventDuplicates,
      preventDuplicateHandlingMode:
          preventDuplicateHandlingMode ?? this.preventDuplicateHandlingMode,
      name: name ?? this.name,
      page: page ?? this.page,
      popGesture: popGesture ?? this.popGesture,
      parameters: parameters ?? this.parameters,
      title: title ?? this.title,
      transition: transition ?? this.transition,
      curve: curve ?? this.curve,
      alignment: alignment ?? this.alignment,
      maintainState: maintainState ?? this.maintainState,
      opaque: opaque ?? this.opaque,
      bindings: bindings ?? this.bindings,
      binding: binding ?? this.binding,
      customTransition: customTransition ?? this.customTransition,
      transitionDuration: transitionDuration ?? this.transitionDuration,
      reverseTransitionDuration:
          reverseTransitionDuration ?? this.reverseTransitionDuration,
      fullscreenDialog: fullscreenDialog ?? this.fullscreenDialog,
      children: children ?? this.children,
      redirect: redirect ?? this.redirect,
      onEnter: onEnter ?? this.onEnter,
      onLeave: onLeave ?? this.onLeave,
      gestureWidth: gestureWidth ?? this.gestureWidth,
      arguments: arguments ?? this.arguments,
      showCupertinoParallax:
          showCupertinoParallax ?? this.showCupertinoParallax,
      completer: completer ?? this.completer,
      inheritParentPath: inheritParentPath ?? this.inheritParentPath,
      canPop: canPop ?? this.canPop,
      onPopInvoked: onPopInvoked ?? this.onPopInvoked,
      restorationId: restorationId ?? this.restorationId,
      restorableArguments: restorableArguments ?? this.restorableArguments,
    );
  }

  @override
  Route<T> createRoute(BuildContext context) {
    final app = BrookRootState.controller;
    // Picked once, here: the page leaves the way it came.
    final transition =
        this.transition ??
        (customTransition == null && !fullscreenDialog
            ? app.pickRandomTransition()
            : null);
    final duration = app.transitionDurationFor(
      customTransition == null ? transition : null,
      customTransition: customTransition,
      isDefault: customTransition == null && !fullscreenDialog,
    );
    final page = BrookPageRoute<T>(
      page: this.page,
      parameter: parameters,
      alignment: alignment,
      title: title,
      maintainState: maintainState,
      routeName: name,
      settings: this,
      curve: curve,
      showCupertinoParallax: showCupertinoParallax,
      gestureWidth: gestureWidth,
      opaque: opaque,
      customTransition: customTransition,
      bindings: bindings,
      binding: binding,
      transitionDuration: transitionDuration ?? duration,
      reverseTransitionDuration: reverseTransitionDuration ?? duration,
      transition: transition,
      popGesture: popGesture,
      fullscreenDialog: fullscreenDialog,
    );

    // When the navigator pops the page itself (back gesture,
    // Navigator.pop), the page's future gets the value it was popped with.
    final completer = this.completer;
    if (completer != null) {
      page.popped.then((result) {
        if (!completer.isCompleted) completer.complete(result);
      });
    }
    return page;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BrookPage<T> && other.key == key;
  }

  @override
  String toString() =>
      '${objectRuntimeType(this, 'Page')}("$name", $key, $arguments)';

  @override
  int get hashCode {
    return key.hashCode;
  }
}
