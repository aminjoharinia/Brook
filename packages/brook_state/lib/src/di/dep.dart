import 'package:flutter/widgets.dart';

import 'scope.dart';
import 'widgets.dart';

/// A typed handle to a dependency: the handle is its own key, so there are
/// no string tags and no two registrations of one type can collide.
///
/// ```dart
/// final places = Dep(() => PlacesController());
///
/// places.of(context);         // in widgets: from the context's scope outwards
/// places().select(id);        // elsewhere; built on first use, kept for the app
/// ```
///
/// The first [call] registers the builder in the root scope (lazily, for
/// the app's lifetime) unless the handle is registered already. [register]
/// inside a page's bindings (or a [DependencyScope]) gives that page its own
/// instance, closed with it; lookups from there find it first.
class Dep<T> {
  Dep(this.builder, {this.name, this.permanent = false});

  /// Builds the instance.
  final T Function() builder;

  /// For logs and errors.
  final String? name;

  /// Kept by `delete` unless forced.
  final bool permanent;

  /// The instance, registering the handle in the root scope first if it
  /// isn't registered anywhere.
  ///
  /// Without a context this can't know which page asks: it takes the
  /// newest open scope that has the handle, then the root. Fine for
  /// app-wide handles and code outside widgets; in a widget, read a
  /// page-owned handle with [of].
  T call() {
    final entry =
        BrookScope.lookup(this) ??
        (BrookScope.root..lazyPutAt<T>(this, builder, permanent: permanent))
            .local(this)!;
    return entry.resolve() as T;
  }

  /// The instance, looked up from [context]'s scope outwards: the page's
  /// scope (its bindings), the enclosing [DependencyScope]s, the root. If
  /// none of them has it, the builder is registered in the root. Scopes of
  /// other pages are never searched, so two pages of the same type on the
  /// stack each get their own. Use this in widgets.
  T of(BuildContext context) {
    final entry =
        DependencyScope.of(context).entryOf(this) ??
        (BrookScope.root..lazyPutAt<T>(this, builder, permanent: permanent))
            .local(this)!;
    return entry.resolve() as T;
  }

  /// Registers the builder in [BrookScope.current] (a page's scope while its
  /// bindings run). Ignored if it's already registered there.
  void register() =>
      BrookScope.current.lazyPutAt<T>(this, builder, permanent: permanent);

  /// Registers [instance] in [BrookScope.current], replacing (and closing)
  /// one registered there.
  T put(T instance) =>
      BrookScope.current.putAt<T>(this, instance, permanent: permanent);

  /// Whether the handle is registered in any open scope.
  bool get isRegistered => BrookScope.lookup(this) != null;

  /// Closes the instance; the builder stays registered (the next call
  /// builds a new one) unless [force].
  bool delete({bool force = false}) =>
      BrookScope.lookup(this)?.delete(force: force) ?? false;

  /// Makes this handle return [instance] until `Brook.reset()` (or
  /// [BrookScope.clearOverrides]). For tests.
  T overrideWith(T instance) => BrookScope.overrideAt<T>(this, instance);

  @override
  String toString() => 'Dep<$T>(${name ?? identityHashCode(this)})';
}
