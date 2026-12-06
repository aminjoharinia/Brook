import 'package:fluxy/fluxy.dart';

import '../controllers/settings_controller.dart';

class SettingsBinding extends Binding {
  @override
  void dependencies() => settingsController.register();
}
