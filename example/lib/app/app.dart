import 'package:fluxy/fluxy.dart';
import 'package:material_ui/material_ui.dart';

import '../demos/account/account_page.dart';
import '../demos/account/auth.dart';
import '../demos/account/login_page.dart';
import '../demos/counter/counter_page.dart';
import '../demos/settings/settings.dart';
import '../demos/settings/settings_page.dart';
import '../demos/shop/cart_page.dart';
import '../demos/shop/product_page.dart';
import '../demos/shop/shop_page.dart';
import '../demos/todos/todos_page.dart';
import '../demos/weather/weather_page.dart';
import 'home_page.dart';
import 'routes.dart';
import 'translations.dart';

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = settings();
    return FluxyApp.router(
      title: 'Fluxy examples',
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: s.themeMode.peek,
      translations: AppTranslations(),
      locale: s.locale.peek,
      fallbackLocale: const Locale('en', 'US'),
      supportedLocales: AppTranslations.locales,
      // Material's own texts (tooltips, date pickers) in every language.
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // The language never sets the direction by itself; this app chooses
      // right-to-left for Persian.
      directionFor: (locale) => locale.languageCode == 'fa'
          ? TextDirection.rtl
          : TextDirection.ltr,
      getPages: [
        FluxyPage(name: Routes.home, page: () => const HomePage()),
        FluxyPage(
          name: Routes.counter,
          page: () => const CounterPage(),
          binding: CounterBinding(),
        ),
        FluxyPage(
          name: Routes.todos,
          page: () => const TodosPage(),
          binding: TodosBinding(),
        ),
        FluxyPage(name: Routes.shop, page: () => const ShopPage()),
        FluxyPage(
          name: productRoute.name,
          page: () => const ProductPage(),
          binding: ProductBinding(),
        ),
        FluxyPage(name: Routes.cart, page: () => const CartPage()),
        FluxyPage(
          name: Routes.weather,
          page: () => const WeatherPage(),
          binding: WeatherBinding(),
        ),
        FluxyPage(
          name: Routes.account,
          page: () => const AccountPage(),
          redirect: requireSignIn,
        ),
        FluxyPage(name: Routes.login, page: () => const LoginPage()),
        FluxyPage(name: Routes.settings, page: () => const SettingsPage()),
      ],
    );
  }
}

ThemeData _theme(Brightness brightness) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF257DE0),
    brightness: brightness,
  ),
  useMaterial3: true,
);
