// The code of GETTING-STARTED.md, run as a test so the guide stays true.
// Keep the two in step: a change here belongs in the guide too.
import 'package:flutter_test/flutter_test.dart';
import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';

// --- 2. Routes -------------------------------------------------------------

class Product {
  const Product(this.id, this.title, this.price);
  final String id;
  final String title;
  final double price;
}

const homeRoute = '/';
const productRoute = BrookRoute<Product>('/product/:id');

// --- 3. State and dependencies --------------------------------------------

class CartController extends BrookController {
  final items = <Product>[].obs;
  late final total = Computed(
    () => items.fold<double>(0, (sum, p) => sum + p.price),
  );

  void add(Product p) => items.add(p);
}

class ProductController extends BrookController {
  ProductController(this.product);
  final Product product;
  final quantity = 1.obs;

  void more() => quantity.value++;
}

// App-wide: built on first use, kept.
final cart = Dep(() => CartController());

// Page-owned: registered by the page's Binding, closed with the page.
final productController = Dep(() => ProductController(productRoute.current));

class ProductBinding extends Binding {
  @override
  void dependencies() => productController.register();
}

// --- 4. Screens ------------------------------------------------------------

const catalog = [Product('1', 'Lamp', 20), Product('2', 'Desk', 120)];

class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = cart.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Obx(() => Text('cart_count'.trCount(c.items.length))),
      ),
      body: ListView(
        children: [
          for (final p in catalog)
            ListTile(
              title: Text(p.title),
              onTap: () => productRoute.to(p, path: {'id': p.id}),
            ),
        ],
      ),
    );
  }
}

class ProductView extends StatelessWidget {
  const ProductView({super.key});

  @override
  Widget build(BuildContext context) {
    final page = productController.of(context);
    final c = cart.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(page.product.title)),
      body: Column(
        children: [
          Obx(() => Text('${'quantity'.tr}: ${page.quantity}')),
          TextButton(onPressed: page.more, child: const Text('+')),
          TextButton(
            onPressed: () {
              for (var i = 0; i < page.quantity.value; i++) {
                c.add(page.product);
              }
              Brook.back();
            },
            child: Text('add_to_cart'.tr),
          ),
        ],
      ),
    );
  }
}

// --- 5. Translations -------------------------------------------------------

class AppTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
    'en_US': {
      'cart_count.zero': 'Cart is empty',
      'cart_count.one': '@count item',
      'cart_count.other': '@count items',
      'quantity': 'Quantity',
      'add_to_cart': 'Add to cart',
    },
    'fa_IR': {
      'cart_count.zero': 'سبد خالی است',
      'cart_count.other': '@count کالا',
      'quantity': 'تعداد',
      'add_to_cart': 'افزودن به سبد',
    },
  };
}

// --- 1. The app ------------------------------------------------------------

class ShopApp extends StatelessWidget {
  const ShopApp({super.key});

  @override
  Widget build(BuildContext context) => BrookApp.router(
    getPages: [
      BrookPage(name: homeRoute, page: () => const HomeView()),
      BrookPage(
        name: productRoute.name,
        page: () => const ProductView(),
        binding: ProductBinding(),
      ),
    ],
    translations: AppTranslations(),
    locale: const Locale('en', 'US'),
    fallbackLocale: const Locale('en', 'US'),
  );
}

// --- 6. Tests --------------------------------------------------------------

void main() {
  tearDown(Brook.reset);

  testWidgets('add a product to the cart', (tester) async {
    await tester.pumpWidget(const ShopApp());
    await tester.pumpAndSettle();
    expect(find.text('Cart is empty'), findsOneWidget);

    await tester.tap(find.text('Lamp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+'));
    await tester.pump();
    expect(find.text('Quantity: 2'), findsOneWidget);

    await tester.tap(find.text('Add to cart'));
    await tester.pumpAndSettle();
    expect(find.text('2 items'), findsOneWidget);
    expect(cart().total.value, 40);
    expect(
      productController.isRegistered,
      isFalse,
      reason: 'closed with its page',
    );
  });

  testWidgets('a fake cart through overrideWith', (tester) async {
    final fake = CartController()..add(catalog[1]);
    cart.overrideWith(fake);
    await tester.pumpWidget(const ShopApp());
    await tester.pumpAndSettle();
    expect(find.text('1 item'), findsOneWidget);
  });

  testWidgets('switching the language', (tester) async {
    await tester.pumpWidget(const ShopApp());
    await tester.pumpAndSettle();
    // Completes after the next frame; in a test, pump instead of awaiting.
    Brook.updateLocale(const Locale('fa', 'IR'));
    await tester.pumpAndSettle();
    expect(find.text('سبد خالی است'), findsOneWidget);
  });
}
