import 'package:fluxy/fluxy.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import 'cart.dart';
import 'shop_models.dart';
import 'shop_page.dart';

/// Page-owned and built from the page's typed arguments. Two product pages
/// on the stack each keep their own controller.
class ProductController extends FluxyController {
  ProductController(this.product);
  final Product product;
  final quantity = 1.obs;

  void more() => quantity.value++;
  void less() {
    if (quantity.value > 1) quantity.value--;
  }
}

final productController = Dep(() => ProductController(productRoute.current));

class ProductBinding extends Binding {
  @override
  void dependencies() => productController.register();
}

class ProductPage extends StatelessWidget {
  const ProductPage({super.key});

  @override
  Widget build(BuildContext context) {
    final page = productController.of(context);
    final p = page.product;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(p.name), actions: const [CartButton()]),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(p.emoji, style: const TextStyle(fontSize: 96)),
            Text(p.name, style: text.headlineMedium),
            Text(price(p.price), style: text.titleLarge),
            const SizedBox(height: 24),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton.outlined(
                  onPressed: page.less,
                  icon: const Icon(Icons.remove),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Obx(
                    () => Text(
                      '${page.quantity.value}'.localDigits(),
                      style: text.headlineSmall,
                    ),
                  ),
                ),
                IconButton.outlined(
                  onPressed: page.more,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () {
                cart().add(p, page.quantity.value);
                Fluxy.back();
              },
              icon: const Icon(Icons.add_shopping_cart),
              label: Text('add_to_cart'.tr),
            ),
          ],
        ),
      ),
    );
  }
}
