import 'package:fluxy/fluxy.dart';

import '../controllers/product_details_controller.dart';

class ProductDetailsBinding extends Binding {
  @override
  void dependencies() => productDetails.register();
}
