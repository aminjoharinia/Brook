import 'package:fluxy/fluxy.dart';

import '../controllers/home_controller.dart';

class HomeBinding extends Binding {
  @override
  void dependencies() => homeController.register();
}
