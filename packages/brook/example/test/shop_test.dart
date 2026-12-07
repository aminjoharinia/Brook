import 'package:flutter_test/flutter_test.dart';
import 'package:brook/brook.dart';
import 'package:brook_example/demos/shop/cart.dart';
import 'package:brook_example/demos/shop/shop_api.dart';
import 'package:brook_example/demos/shop/shop_models.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

class FailingShopApi extends FakeShopApi {
  FailingShopApi() : super(delay: fast);

  @override
  Future<List<Product>> catalog() async => throw StateError('offline');
}

void main() {
  testWidgets('pick a product, add two, check out', (t) async {
    await pumpApp(t);
    await open(t, 'Shop');
    expect(find.text('Desk lamp'), findsOneWidget);

    await open(t, 'Desk lamp');
    expect(Brook.currentRoute, '/shop/product/lamp');
    await t.tap(find.byIcon(Icons.add));
    await t.pump();
    await t.tap(find.text('Add to cart'));
    await t.pumpAndSettle();
    expect(cart().count.value, 2);

    await t.tap(find.byTooltip('Cart'));
    await t.pumpAndSettle();
    expect(find.text('Total: \$48.00'), findsOneWidget);

    await t.tap(find.text('Check out'));
    await t.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('Order A-1001 placed. Thank you!'), findsOneWidget);
    expect(cart().count.value, 0);
  });

  testWidgets('a failing catalog shows the error', (t) async {
    await pumpApp(t);
    shopApi.overrideWith(FailingShopApi());
    await open(t, 'Shop');
    expect(find.textContaining('offline'), findsOneWidget);
  });
}
