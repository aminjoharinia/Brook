import 'package:fluxy/fluxy.dart';

import '../demos/shop/shop_models.dart';

/// Every address of the app in one place. Routes that carry arguments are
/// typed: `productRoute.to(product, ...)` only accepts a [Product], and the
/// product page reads one back with `productRoute.of(context)`.
abstract final class Routes {
  static const home = '/';
  static const counter = '/counter';
  static const todos = '/todos';
  static const shop = '/shop';
  static const cart = '/shop/cart';
  static const weather = '/weather';
  static const account = '/account';
  static const login = '/login';
  static const settings = '/settings';
}

const productRoute = FluxyRoute<Product>('/shop/product/:id');
