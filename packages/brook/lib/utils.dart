/// Platform checks, validators and extensions. Same as package:brook_utils.
///
/// Kept for apps moving from GetX: these are the entry points GetX had, and
/// `lib/fix_data.yaml` lists them so `dart fix` renames GetX names imported
/// through them. New code imports `package:brook/brook.dart` or one package.
library;

export 'package:brook_core/brook_core.dart';
export 'package:brook_utils/brook_utils.dart';
