import 'package:fluxy/fluxy.dart';

import '../controllers/products_controller.dart';

class ProductsBinding extends Binding {
  @override
  void dependencies() => productsController.register();
}
