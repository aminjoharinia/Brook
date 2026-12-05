import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxy_utils/fluxy_utils.dart';

void main() {
  test('FluxyPlatform follows defaultTargetPlatform', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final checks = {
      TargetPlatform.android: () => FluxyPlatform.isAndroid,
      TargetPlatform.iOS: () => FluxyPlatform.isIOS,
      TargetPlatform.fuchsia: () => FluxyPlatform.isFuchsia,
      TargetPlatform.linux: () => FluxyPlatform.isLinux,
      TargetPlatform.macOS: () => FluxyPlatform.isMacOS,
      TargetPlatform.windows: () => FluxyPlatform.isWindows,
    };
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      for (final entry in checks.entries) {
        expect(entry.value(), entry.key == platform, reason: '$platform');
      }
      expect(
        FluxyPlatform.isMobile,
        platform == TargetPlatform.android || platform == TargetPlatform.iOS,
      );
      expect(
        FluxyPlatform.isDesktop,
        {
          TargetPlatform.linux,
          TargetPlatform.macOS,
          TargetPlatform.windows,
        }.contains(platform),
      );
    }
    expect(FluxyPlatform.isWeb, kIsWeb);
  });
}
