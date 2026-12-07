import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brook_utils/brook_utils.dart';

void main() {
  test('BrookPlatform follows defaultTargetPlatform', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final checks = {
      TargetPlatform.android: () => BrookPlatform.isAndroid,
      TargetPlatform.iOS: () => BrookPlatform.isIOS,
      TargetPlatform.fuchsia: () => BrookPlatform.isFuchsia,
      TargetPlatform.linux: () => BrookPlatform.isLinux,
      TargetPlatform.macOS: () => BrookPlatform.isMacOS,
      TargetPlatform.windows: () => BrookPlatform.isWindows,
    };
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      for (final entry in checks.entries) {
        expect(entry.value(), entry.key == platform, reason: '$platform');
      }
      expect(
        BrookPlatform.isMobile,
        platform == TargetPlatform.android || platform == TargetPlatform.iOS,
      );
      expect(
        BrookPlatform.isDesktop,
        {
          TargetPlatform.linux,
          TargetPlatform.macOS,
          TargetPlatform.windows,
        }.contains(platform),
      );
    }
    expect(BrookPlatform.isWeb, kIsWeb);
  });
}
