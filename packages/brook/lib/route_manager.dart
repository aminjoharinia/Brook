/// Navigation, dialogs, bottom sheets and snackbars. Same as package:brook_nav.
///
/// Kept for apps moving from GetX: these are the entry points GetX had, and
/// `lib/fix_data.yaml` lists them so `dart fix` renames GetX names imported
/// through them. New code imports `package:brook/brook.dart` or one package.
library;

export 'package:brook_core/brook_core.dart';
export 'package:brook_nav/brook_nav.dart';
