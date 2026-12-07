import 'package:fluxy/fluxy.dart';

import 'shop_api.dart';
import 'shop_models.dart';

/// App-wide: the cart outlives every shop page.
class CartController extends FluxyController {
  final lines = <CartLine>[].obs;

  late final Computed<int> count;
  late final Computed<double> total;

  /// Checkout as a command: a second tap while it runs is dropped
  /// (`CommandMode.droppable`), and its status drives the button.
  late final checkout = RxCommand(() async {
    final order = await shopApi().checkout(lines.peek);
    lines.clear();
    return order;
  });

  @override
  void onInit() {
    super.onInit();
    count = Computed(() => lines.fold(0, (n, l) => n + l.quantity));
    total = Computed(() => lines.fold(0.0, (sum, l) => sum + l.total));
  }

  void add(Product product, [int quantity = 1]) {
    final i = lines.indexWhere((l) => l.product.id == product.id);
    if (i < 0) {
      lines.add(CartLine(product, quantity));
    } else {
      lines[i] = CartLine(product, lines[i].quantity + quantity);
    }
  }

  void remove(Product product) =>
      lines.removeWhere((l) => l.product.id == product.id);

  @override
  void onClose() {
    checkout.close();
    super.onClose();
  }
}

final cart = Dep(() => CartController());
