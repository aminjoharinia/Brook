import 'package:brook/brook.dart';

import 'shop_models.dart';

/// The shop's backend. Tests swap it with `shopApi.overrideWith(...)`.
abstract class ShopApi {
  Future<List<Product>> catalog();
  Future<String> checkout(List<CartLine> lines);
}

class FakeShopApi implements ShopApi {
  FakeShopApi({this.delay = const Duration(milliseconds: 600)});
  final Duration delay;
  var _orders = 0;

  static const products = [
    Product('lamp', 'Desk lamp', 24, '💡'),
    Product('chair', 'Chair', 89, '🪑'),
    Product('plant', 'Plant', 15, '🪴'),
    Product('mug', 'Mug', 9, '☕'),
  ];

  @override
  Future<List<Product>> catalog() async {
    await Future<void>.delayed(delay);
    return products;
  }

  @override
  Future<String> checkout(List<CartLine> lines) async {
    await Future<void>.delayed(delay);
    return 'A-${1000 + ++_orders}';
  }
}

final shopApi = Dep<ShopApi>(() => FakeShopApi());
