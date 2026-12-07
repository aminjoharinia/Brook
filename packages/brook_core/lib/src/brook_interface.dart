import 'package:flutter/foundation.dart';

import 'log.dart';

/// BrookInterface allows any auxiliary package to be merged into the [Brook]
/// class through extensions
abstract class BrookInterface {
  bool isLogEnable = kDebugMode;
  LogWriterCallback log = defaultLogWriterCallback;
}
