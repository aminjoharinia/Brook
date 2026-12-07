# Getting started

A small shop app, from an empty Flutter project to a tested app with two screens, a page-owned controller, an app-wide cart, typed route arguments and two languages. This code also runs as a test in [packages/brook/test/getting_started_test.dart](packages/brook/test/getting_started_test.dart).

## 0. Install

```yaml
# pubspec.yaml
dependencies:
  brook:
    git:
      url: https://github.com/aminjoharinia/Brook.git
      ref: v3.0.0
  material_ui: ^1.8.0
```

Every file imports `package:brook/brook.dart`. If you only need some pieces, depend on single packages instead (`packages/brook_state`, `packages/brook_nav`…; see the [README](README.md#install)).

## 1. The app

`BrookApp.router` replaces `MaterialApp.router`. It takes the pages, the dictionaries and the starting language:

```dart
void main() => runApp(const ShopApp());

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
```

## 2. Routes

A `BrookRoute<A>` is a route name plus the type of its arguments. The page that sends arguments and the page that reads them then agree at compile time:

```dart
class Product {
  const Product(this.id, this.title, this.price);
  final String id;
  final String title;
  final double price;
}

const homeRoute = '/';
const productRoute = BrookRoute<Product>('/product/:id');
```

- `productRoute.to(product, path: {'id': product.id})` goes to `/product/7` with the product as arguments. `off` replaces the current page and `offAll` clears the stack. Each one returns the page's result (`Brook.back(result: ...)`).
- `productRoute.of(context)` reads the arguments in a widget, and `productRoute.current` reads them in a controller. Both return a `Product`. Arguments of another type throw a `RouteArgumentError` that names the route and both types.
- If arguments are optional, use a nullable type: `BrookRoute<String?>('/search')`.

Plain `Brook.toNamed('/address', arguments: x)` still works, without type checks.

## 3. State and dependencies

A controller holds `.obs` values. A `Computed` derives a value from them and recomputes only when something it reads changes:

```dart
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
```

Every dependency is a top-level `Dep`:

```dart
// App-wide: built on first use, kept.
final cart = Dep(() => CartController());

// Page-owned: registered by the page's Binding, closed with the page.
final productController = Dep(
  () => ProductController(productRoute.current),
);

class ProductBinding extends Binding {
  @override
  void dependencies() => productController.register();
}
```

- `cart()` reads a dependency anywhere, and `cart.of(context)` reads it in a widget.
- Lookups follow the widget tree, so two product pages on the stack each keep their own `ProductController`.
- When a page is popped, the controllers its binding registered are closed (`onClose`). This includes their workers, `Computed`s and effects.

## 4. Screens

Screens are plain `StatelessWidget`s. An `Obx` rebuilds when an Rx value it read changes:

```dart
const catalog = [
  Product('1', 'Lamp', 20),
  Product('2', 'Desk', 120),
];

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
```

Never create `.obs` values or workers inside `build`. `brook_lints` reports it (see the [README](README.md)).

## 5. Translations

Dictionaries are keyed by locale. `trCount` picks the plural form from the language's CLDR rules (`.zero` is used for 0 in any language):

```dart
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
```

`Brook.updateLocale(const Locale('fa', 'IR'))` switches the language. Text direction stays left-to-right unless you pass `BrookApp(textDirection:)` or `directionFor:`, because the language never sets it on its own.

## 6. Tests

Use plain `flutter_test`. Call `Brook.reset()` between tests, and swap any dependency with `overrideWith`:

```dart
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
    expect(productController.isRegistered, isFalse); // closed with its page
  });

  testWidgets('a fake cart through overrideWith', (tester) async {
    cart.overrideWith(CartController()..add(catalog[1]));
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
```

## Next

- [packages/brook_state](packages/brook_state/README.md): `Computed`, `effect`, workers, `RxFuture`, `RxCommand`, copy-on-write edits (`patch`, `setIn`).
- [packages/brook_nav](packages/brook_nav/README.md): `redirect`, nested outlets, dialogs, sheets, snackbars, web URLs.
- [packages/brook_i18n](packages/brook_i18n/README.md): lookup order, `trParams`, native digits, the missing-key check.
- [packages/brook_ui](packages/brook_ui/README.md): `context.responsive(...)` and `ScreenTypeBuilder`.
- [MIGRATING.md](MIGRATING.md): moving an app from GetX or from Brook before v2.1.0.
