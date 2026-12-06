import 'package:fluxy_core/fluxy_core.dart';

import 'scope.dart';

/// Test helpers on `Fluxy`. Dependencies themselves are `Dep` handles.
extension ResetInstance on FluxyInterface {
  /// Closes every instance (page and widget scopes first, newest first;
  /// permanent ones and services too), empties the root scope and drops
  /// the overrides. For the end of a test.
  bool resetInstance() {
    FluxyScope.resetAll();
    return true;
  }

  /// Drops the overrides set with `Dep.overrideWith`.
  void clearOverrides() => FluxyScope.clearOverrides();
}
