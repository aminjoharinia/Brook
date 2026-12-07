import 'package:brook_core/brook_core.dart';
import 'package:brook_state/locales.dart';
import 'package:brook_state/brook_state.dart';

import 'brook_root.dart';

extension BrookResetExt on BrookInterface {
  /// Closes every dependency, clears the translations, the locale and the
  /// fallback locale, and forgets theme choices kept for an app not mounted
  /// yet. For tests.
  void reset() {
    Brook.resetInstance();
    Brook.resetLocales();
    BrookRootState.clearPendingTheme();
  }
}
