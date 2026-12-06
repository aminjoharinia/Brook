import 'package:fluxy/fluxy.dart';

import '../controllers/root_controller.dart';

class RootBinding extends Binding {
  @override
  void dependencies() => rootController.register();
}
