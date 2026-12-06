import 'package:fluxy/fluxy.dart';

import '../deps.dart';

class HomeBinding extends Binding {
  @override
  void dependencies() => homeController.register();
}
