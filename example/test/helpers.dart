import 'package:flutter_test/flutter_test.dart';
import 'package:brook/brook.dart';
import 'package:brook_example/app/app.dart';
import 'package:brook_example/demos/shop/shop_api.dart';
import 'package:brook_example/demos/weather/weather_api.dart';
import 'package:material_ui/material_ui.dart';

const fast = Duration(milliseconds: 10);

/// The app with fast fake backends, on a phone-sized window, reset after the
/// test.
Future<void> pumpApp(WidgetTester t, {Size size = const Size(400, 800)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  addTearDown(Brook.reset);
  shopApi.overrideWith(FakeShopApi(delay: fast));
  weatherApi.overrideWith(FakeWeatherApi(delay: fast));
  await t.pumpWidget(const ExampleApp());
  await t.pumpAndSettle();
}

Future<void> open(WidgetTester t, String title) async {
  await t.tap(find.text(title));
  await t.pumpAndSettle();
}
