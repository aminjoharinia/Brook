// FluxyRoute<A>: typed arguments for named routes.
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxy_core/fluxy_core.dart';
import 'package:fluxy_nav/fluxy_nav.dart';
import 'package:material_ui/material_ui.dart';

class Product {
  const Product(this.id, this.title);
  final String id;
  final String title;
}

const productRoute = FluxyRoute<Product>('/product/:id');
const searchRoute = FluxyRoute<String?>('/search');
const settingsRoute = FluxyRoute<int>('/settings');

class ProductView extends StatelessWidget {
  const ProductView({super.key});

  @override
  Widget build(BuildContext context) {
    final product = productRoute.of(context);
    return Scaffold(body: Text('${product.title} ${Fluxy.parameters['id']}'));
  }
}

Widget app() => FluxyApp(
  getPages: [
    FluxyPage(name: '/', page: () => const Scaffold(body: Text('home'))),
    FluxyPage(name: productRoute.name, page: () => const ProductView()),
    FluxyPage(
      name: searchRoute.name,
      page: () => Builder(
        builder: (c) => Text('q=${searchRoute.of(c) ?? '-'}'),
      ),
    ),
    FluxyPage(name: settingsRoute.name, page: () => const Text('settings')),
  ],
);

void main() {
  tearDown(Fluxy.reset);

  group('location', () {
    test('fills :param segments, encoded', () {
      expect(productRoute.location({'id': 'a b'}), '/product/a%20b');
      expect(searchRoute.location(), '/search');
    });

    test('a missing :param throws', () {
      expect(() => productRoute.location(), throwsArgumentError);
    });
  });

  testWidgets('to sends the arguments; of and current read them typed', (
    t,
  ) async {
    await t.pumpWidget(app());
    productRoute.to(const Product('7', 'Lamp'), path: {'id': '7'});
    await t.pumpAndSettle();

    expect(find.text('Lamp 7'), findsOneWidget);
    expect(Fluxy.currentRoute, '/product/7');
    final Product current = productRoute.current;
    expect(current.title, 'Lamp');
  });

  testWidgets('nullable arguments; off to the same address shows the new ones', (t) async {
    await t.pumpWidget(app());
    searchRoute.to(null);
    await t.pumpAndSettle();
    expect(find.text('q=-'), findsOneWidget);

    searchRoute.off('shoes');
    await t.pumpAndSettle();
    expect(find.text('q=shoes'), findsOneWidget);
  });

  testWidgets('a page already on the stack, reordered, shows the new '
      'arguments', (t) async {
    await t.pumpWidget(app());
    searchRoute.to('a');
    await t.pumpAndSettle();
    Fluxy.toNamed('/');
    await t.pumpAndSettle();
    searchRoute.to('b');
    await t.pumpAndSettle();
    expect(find.text('q=b'), findsOneWidget);
    expect(Fluxy.rootController.rootDelegate.stack.length, 2);
  });

  testWidgets('arguments of another type throw a RouteArgumentError', (
    t,
  ) async {
    await t.pumpWidget(app());
    Fluxy.toNamed(settingsRoute.name, arguments: 'not an int');
    await t.pumpAndSettle();

    expect(
      () => settingsRoute.current,
      throwsA(
        isA<RouteArgumentError>().having(
          (e) => e.toString(),
          'message',
          contains('/settings expects arguments of type int, '
              'and the page has a String'),
        ),
      ),
    );
    final context = t.element(find.text('settings'));
    expect(settingsRoute.maybeOf(context), isNull);
  });

  testWidgets('offAll leaves only the typed page', (t) async {
    await t.pumpWidget(app());
    settingsRoute.offAll(3);
    await t.pumpAndSettle();
    expect(Fluxy.rootController.rootDelegate.stack.length, 1);
    expect(settingsRoute.current, 3);
  });

  testWidgets('to returns the result the page gives back', (t) async {
    await t.pumpWidget(app());
    final result = settingsRoute.to<String>(1);
    await t.pumpAndSettle();
    Fluxy.back(result: 'done');
    await t.pumpAndSettle();
    expect(await result, 'done');
  });
}
