import 'package:flutter/foundation.dart';

/// Which platform the app runs on, from Flutter's own [kIsWeb] and
/// [defaultTargetPlatform]: on the web the OS is the browser's, and tests
/// can set it with `debugDefaultTargetPlatformOverride`.
abstract final class BrookPlatform {
  static bool get isWeb => kIsWeb;

  static bool get isMacOS => defaultTargetPlatform == TargetPlatform.macOS;

  static bool get isWindows => defaultTargetPlatform == TargetPlatform.windows;

  static bool get isLinux => defaultTargetPlatform == TargetPlatform.linux;

  static bool get isAndroid => defaultTargetPlatform == TargetPlatform.android;

  static bool get isIOS => defaultTargetPlatform == TargetPlatform.iOS;

  static bool get isFuchsia => defaultTargetPlatform == TargetPlatform.fuchsia;

  static bool get isMobile => isIOS || isAndroid;

  static bool get isDesktop => isMacOS || isWindows || isLinux;
}
