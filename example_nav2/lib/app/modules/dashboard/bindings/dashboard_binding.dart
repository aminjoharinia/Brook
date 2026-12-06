import 'package:fluxy/fluxy.dart';

import '../controllers/dashboard_controller.dart';

class DashboardBinding extends Binding {
  @override
  void dependencies() => dashboardController.register();
}
