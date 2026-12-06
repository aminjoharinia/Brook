import 'package:fluxy/fluxy.dart';

import '../deps.dart';

class DetailsBinding extends Binding {
  @override
  void dependencies() => detailsController.register();
}
