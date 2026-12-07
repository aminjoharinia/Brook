/// Brook umbrella package: re-exports every Brook package, so
/// `import 'package:brook/brook.dart'` gives the whole API.
///
/// New projects can depend on only the packages they need:
/// brook_core, brook_state, brook_nav, brook_i18n, brook_utils, brook_ui.
library;

export 'package:brook_core/brook_core.dart';
export 'package:brook_i18n/brook_i18n.dart';
export 'package:brook_nav/brook_nav.dart';
export 'package:brook_state/brook_state.dart';
export 'package:brook_ui/brook_ui.dart';
export 'package:brook_utils/brook_utils.dart';

