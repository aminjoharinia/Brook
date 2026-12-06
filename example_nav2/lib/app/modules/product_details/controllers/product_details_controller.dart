import 'package:fluxy/fluxy.dart';

class ProductDetailsController extends FluxyController {
  final String productId;

  ProductDetailsController(this.productId);
  @override
  void onInit() {
    super.onInit();
    Fluxy.log('ProductDetailsController created with id: $productId');
  }

  @override
  void onClose() {
    Fluxy.log('ProductDetailsController close with id: $productId');

    super.onClose();
  }
}

/// One controller per product page: the binding registers it in the page's
/// scope, so /products/1 and /products/2 on the stack each have their own.
final productDetails = Dep(
  () => ProductDetailsController(Fluxy.parameters['productId'] ?? ''),
  name: 'productDetails',
);
