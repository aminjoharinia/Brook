import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';

import 'cart.dart';
import 'shop_page.dart';

class CartPage extends StatelessWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = cart.of(context);
    // A failed checkout is an event, not something to build: a snackbar.
    return RxListener(
      c.checkout,
      when: (_, status) => status is ErrorStatus,
      listener: (_, _) => Brook.snackbar('checkout_failed'.tr, 'try_again'.tr),
      child: Scaffold(
        appBar: AppBar(title: Text('cart'.tr)),
        body: Column(
          children: [
            Expanded(
              child: Obx(() {
                final status = c.checkout.value;
                if (c.lines.isEmpty) {
                  return Center(
                    child: Text(
                      status is SuccessStatus<String>
                          ? 'order_placed'.trParams({'id': status.data})
                          : 'cart_empty'.tr,
                    ),
                  );
                }
                return ListView(
                  children: [
                    for (final line in c.lines)
                      ListTile(
                        leading: Text(
                          line.product.emoji,
                          style: const TextStyle(fontSize: 24),
                        ),
                        title: Text(line.product.name),
                        subtitle: Text(
                          '${line.quantity} × ${price(line.product.price)}'
                              .localDigits(),
                        ),
                        trailing: IconButton(
                          tooltip: 'remove'.tr,
                          onPressed: () => c.remove(line.product),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ),
                  ],
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Obx(
                () => Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${'total'.tr}: ${price(c.total.value)}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    FilledButton(
                      onPressed: c.lines.isEmpty || c.checkout.isRunning
                          ? null
                          : c.checkout.run,
                      child: c.checkout.isRunning
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text('checkout'.tr),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
