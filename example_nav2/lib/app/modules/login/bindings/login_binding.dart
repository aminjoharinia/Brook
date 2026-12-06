import 'package:fluxy/fluxy.dart';

import '../controllers/login_controller.dart';

class LoginBinding extends Binding {
  @override
  void dependencies() => loginController.register();
}
