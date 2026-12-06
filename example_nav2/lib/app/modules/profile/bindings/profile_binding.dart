import 'package:fluxy/fluxy.dart';

import '../controllers/profile_controller.dart';

class ProfileBinding extends Binding {
  @override
  void dependencies() => profileController.register();
}
