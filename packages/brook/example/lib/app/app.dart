import 'package:brook/brook.dart';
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
import '../demos/transitions/transitions_page.dart';
import '../demos/weather/weather_page.dart';
import 'home_page.dart';
import 'routes.dart';
import 'translations.dart';

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = settings();
    return BrookApp.router(
      title: 'Brook examples',
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: s.themeMode.peek,
      // Every Brook.snackbar of the app looks like this.
      snackbarStyle: const SnackbarStyle(
        backgroundColor: Color(0xFF1B3A57),
        textColor: Colors.white,
        position: SnackPosition.bottom,
        margin: EdgeInsets.fromLTRB(16, 0, 16, 88),
        borderRadius: 12,
      ),
      translations: AppTranslations(),
      locale: s.locale.peek,
      fallbackLocale: const Locale('en', 'US'),
      supportedLocales: AppTranslations.locales,
      // Material's own texts (tooltips, date pickers) in every language.
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // The language never sets the direction by itself; this app chooses
      // right-to-left for Persian.
      directionFor: (locale) =>
          locale.languageCode == 'fa' ? TextDirection.rtl : TextDirection.ltr,
      getPages: [
        BrookPage(name: Routes.home, page: () => const HomePage()),
        BrookPage(
          name: Routes.counter,
          page: () => const CounterPage(),
          binding: CounterBinding(),
        ),
        BrookPage(
          name: Routes.todos,
          page: () => const TodosPage(),
          binding: TodosBinding(),
        ),
        BrookPage(name: Routes.shop, page: () => const ShopPage()),
        BrookPage(
          name: productRoute.name,
          page: () => const ProductPage(),
          binding: ProductBinding(),
        ),
        BrookPage(name: Routes.cart, page: () => const CartPage()),
        BrookPage(
          name: Routes.weather,
          page: () => const WeatherPage(),
          binding: WeatherBinding(),
        ),
        BrookPage(
          name: Routes.account,
          page: () => const AccountPage(),
          redirect: requireSignIn,
        ),
        BrookPage(name: Routes.login, page: () => const LoginPage()),
        BrookPage(name: Routes.settings, page: () => const SettingsPage()),
        BrookPage(
          name: Routes.transitions,
          page: () => const TransitionsPage(),
          binding: TransitionsBinding(),
        ),
        for (final MapEntry(key: name, value: (transition, color))
            in outlines.entries)
          BrookPage(
            name: Routes.outline(name),
            page: () => TransitionPreviewPage(name: name, color: color),
            customTransition: transition,
            popGesture: true,
          ),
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
