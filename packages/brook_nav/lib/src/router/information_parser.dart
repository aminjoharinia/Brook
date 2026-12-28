import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'package:brook_core/brook_core.dart';

import 'brook_delegate.dart';

/// Turns the platform's route information (the URL on the web, the
/// initial route elsewhere) into the address the [BrookDelegate] opens.
class BrookInformationParser extends RouteInformationParser<Uri> {
  factory BrookInformationParser.createInformationParser({
    String initialRoute = '/',
    bool redirectRootToInitialRoute = false,
  }) {
    return BrookInformationParser(
      initialRoute: initialRoute,
      redirectRootToInitialRoute: redirectRootToInitialRoute,
    );
  }

  /// Where the app starts when it is opened with no address, and at `/`
  /// when [redirectRootToInitialRoute] is true.
  final String initialRoute;

  /// When true, `/` goes to [initialRoute]. `BrookApp` sets it when it was
  /// given an `initialRoute`, or when `/` is not a page.
  ///
  /// For anything that depends on the app's state (signed in or not),
  /// use `BrookApp(redirect: ...)`, which also sees the first address.
  final bool redirectRootToInitialRoute;

  /// The delegate whose history states this parser passes on (see
  /// [BrookDelegate.historyStateFor]). `BrookApp` sets it to its delegate.
  /// Without it, browser back / forward is matched by address only.
  BrookDelegate? delegate;

  BrookInformationParser({
    this.initialRoute = '/',
    this.redirectRootToInitialRoute = false,
    this.delegate,
  }) {
    Brook.log('BrookInformationParser is created !');
  }

  @override
  SynchronousFuture<Uri> parseRouteInformation(
    RouteInformation routeInformation,
  ) {
    delegate?.historyStateArrived(
      routeInformation.state,
      initialRoute: redirectRootToInitialRoute ? initialRoute : '/',
    );
    final uri = routeInformation.uri;
    var location = uri.toString();
    // Also with a scheme and host, as deep links have: `https://a.com/`.
    final isRoot =
        (uri.path.isEmpty || uri.path == '/') &&
        !uri.hasQuery &&
        !uri.hasFragment;
    if (location.isEmpty || (isRoot && redirectRootToInitialRoute)) {
      location = initialRoute;
    }
    Brook.log('BrookInformationParser: route location: $location');
    return SynchronousFuture(Uri.parse(location));
  }

  @override
  RouteInformation restoreRouteInformation(Uri configuration) {
    return RouteInformation(
      uri: configuration,
      state: delegate?.historyStateFor(configuration),
    );
  }
}
