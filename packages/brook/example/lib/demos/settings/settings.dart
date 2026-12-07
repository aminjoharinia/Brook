import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';

/// App-wide preferences. A real app would keep them in storage.
class SettingsController extends BrookController {
  final themeMode = ThemeMode.system.obs;
  final locale = const Locale('en', 'US').obs;

  void setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
    Brook.changeThemeMode(mode);
  }

  /// `updateLocale` rebuilds the app once, so text read with `.tr` outside
  /// an `Obx` follows too.
  Future<void> setLocale(Locale l) async {
    locale.value = l;
    await Brook.updateLocale(l);
  }
}

final settings = Dep(() => SettingsController(), permanent: true);
