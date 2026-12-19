import 'package:flutter/widgets.dart';

import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

/// A named route whose arguments have the type [A], so the page that sends
/// them and the page that reads them agree at compile time.
///
/// ```dart
/// const productRoute = BrookRoute<Product>('/product/:id');
///
/// BrookPage(name: productRoute.name, page: () => const ProductView());
///
/// productRoute.to(product, path: {'id': product.id}); // Product only
///
/// final product = productRoute.of(context); // a Product
/// ```
///
/// Use a nullable type (`BrookRoute<Product?>`) for optional arguments.
/// Reading arguments of another type throws a [RouteArgumentError] that
/// names the route and both types, instead of a cast error.
class BrookRoute<A> {
  const BrookRoute(this.name);

  /// The route's name as registered in [BrookPage.name], `:param` segments
  /// included.
  final String name;

  /// [name] with each `:param` segment replaced from [path]. A segment
  /// missing from [path] throws an [ArgumentError].
  String location([Map<String, String> path = const {}]) {
    if (!name.contains(':')) return name;
    return name
        .split('/')
        .map((segment) {
          if (!segment.startsWith(':')) return segment;
          final key = segment.substring(1);
          final value = path[key];
          if (value == null) {
            throw ArgumentError.value(
              path,
              'path',
              'no value for :$key in route $name',
            );
          }
          return Uri.encodeComponent(value);
        })
        .join('/');
  }

  /// `Brook.toNamed` to this route with [arguments]. [parameters] go in the
  /// query string.
  Future<R?>? to<R>(
    A arguments, {
    Map<String, String> path = const {},
    Map<String, String>? parameters,
    String? id,
    bool preventDuplicates = true,
  }) => Brook.toNamed<R>(
    location(path),
    arguments: arguments,
    parameters: parameters,
    id: id,
    preventDuplicates: preventDuplicates,
  );

  /// `Brook.offNamed`: replaces the current page with this route.
  Future<R?>? off<R>(
    A arguments, {
    Map<String, String> path = const {},
    Map<String, String>? parameters,
    String? id,
  }) => Brook.offNamed<R>(
    location(path),
    arguments: arguments,
    parameters: parameters,
    id: id,
  );

  /// `Brook.offAllNamed`: this route becomes the only page.
  Future<R?>? offAll<R>(
    A arguments, {
    Map<String, String> path = const {},
    Map<String, String>? parameters,
    String? id,
  }) => Brook.offAllNamed<R>(
    location(path),
    arguments: arguments,
    parameters: parameters,
    id: id,
  );

  /// The arguments of the page [context] is in. Throws a
  /// [RouteArgumentError] when they are not an [A].
  A of(BuildContext context) => _check(context.arguments);

  /// The arguments of the page [context] is in, or null when they are not
  /// an [A] (or there are none).
  A? maybeOf(BuildContext context) {
    final value = context.arguments;
    return value is A ? value : null;
  }

  /// The arguments of the top page (`Brook.arguments`), for controllers that
  /// have no context. Throws a [RouteArgumentError] when they are not an
  /// [A].
  A get current => _check(Brook.arguments);

  A _check(Object? value) {
    if (value is A) return value;
    throw RouteArgumentError(name, A, value);
  }

  @override
  String toString() => 'BrookRoute<$A>($name)';
}

/// Thrown by [BrookRoute.of] and [BrookRoute.current] when a page's
/// arguments are not of the route's type (or missing).
class RouteArgumentError extends Error {
  RouteArgumentError(this.route, this.expected, this.actual);

  final String route;
  final Type expected;
  final Object? actual;

  @override
  String toString() => actual == null
      ? 'RouteArgumentError: $route expects arguments of type $expected, '
            'and the page has none.'
      : 'RouteArgumentError: $route expects arguments of type $expected, '
            'and the page has a ${actual.runtimeType}.';
}
