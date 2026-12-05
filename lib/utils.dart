/// Platform checks, validators and extensions. Same as package:fluxy_utils.
///
/// Kept for apps moving from GetX: these are the entry points GetX had, and
/// `lib/fix_data.yaml` lists them so `dart fix` renames GetX names imported
/// through them. New code imports `package:fluxy/fluxy.dart` or one package.
library;

export 'package:fluxy_core/fluxy_core.dart';
export 'package:fluxy_utils/fluxy_utils.dart';
