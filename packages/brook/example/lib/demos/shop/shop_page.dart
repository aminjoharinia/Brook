import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import 'cart.dart';
import 'shop_api.dart';

/// The catalog loads once per visit; `RxFuture` turns the load into a
/// status an `Obx` can show.
class ShopPage extends StatefulWidget {
  const ShopPage({super.key});

  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  late final catalog = RxFuture(() => shopApi().catalog());

  @override
  void dispose() {
    catalog.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('demo_shop'.tr),
        actions: const [CartButton()],
      ),
      body: Obx(
        () => catalog.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e) => Center(child: Text('$e')),
          success: (products) => ListView(
            children: [
              for (final p in products)
                ListTile(
                  leading: Text(p.emoji, style: const TextStyle(fontSize: 28)),
                  title: Text(p.name),
                  subtitle: Text(price(p.price)),
                  trailing: const Icon(Icons.chevron_right),
                  // Typed: only a Product compiles here.
                  onTap: () => productRoute.to(p, path: {'id': p.id}),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String price(double value) => '\$${value.toStringAsFixed(2)}'.localDigits();

class CartButton extends StatelessWidget {
  const CartButton({super.key});

  @override
  Widget build(BuildContext context) {
    final c = cart.of(context);
    return IconButton(
      tooltip: 'cart'.tr,
      onPressed: () => Brook.toNamed(Routes.cart),
      icon: Obx(
        () => Badge(
          isLabelVisible: c.count.value > 0,
          label: Text('${c.count.value}'.localDigits()),
          child: const Icon(Icons.shopping_bag_outlined),
        ),
      ),
    );
  }
}
