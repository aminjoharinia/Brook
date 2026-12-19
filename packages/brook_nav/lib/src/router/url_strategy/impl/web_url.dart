import 'package:flutter/foundation.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';

void removeHash() {
  try {
    setUrlStrategy(PathUrlStrategy());
  } on AssertionError catch (_) {
    debugPrint(
      '[Brook] Path URLs must be set before runApp; '
      'keeping hash URLs. Call setUrlStrategy() / create the BrookDelegate '
      '(showHashOnUrl: false) before runApp.',
    );
  }
}
