// Two pages of the same type on the stack (/product then /product again):
// each page must keep reading its own controller, also while the other one
// is on top.
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxy_core/fluxy_core.dart';
import 'package:fluxy_nav/fluxy_nav.dart';
import 'package:fluxy_state/fluxy_state.dart';
import 'package:material_ui/material_ui.dart';

class ProductCtrl extends FluxyController {
  ProductCtrl(this.id);
  final int id;
  final count = 0.obs;
}

final made = <ProductCtrl>[];

/// Page-owned: each product page registers its own.
final product = Dep<ProductCtrl>(() {
  final c = ProductCtrl(made.length + 1);
  made.add(c);
  return c;
});

class ProductBinding extends Binding {
  @override
  void dependencies() => product.register();
}

/// Reads the controller in build and inside an Obx (a nested build that
/// runs again later, while the other page may be on top).
class ProductView extends StatelessWidget {
  const ProductView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = product.of(context);
    return Scaffold(
      body: Column(
        children: [
          Text('build ${c.id}'),
          Obx(() => Text('obx ${c.id}:${c.count.value}')),
          Builder(
            builder: (context) => Obx(() {
              final p = product.of(context);
              return Text('nested ${p.id}:${p.count.value}');
            }),
          ),
        ],
      ),
    );
  }
}

final shared = Dep<ProductCtrl>(() => ProductCtrl(99));

class SharedBinding extends Binding {
  @override
  void dependencies() => shared.put(ProductCtrl(1));
}

class SharedView extends StatelessWidget {
  const SharedView({super.key});
  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Text('shared ${shared.of(context).id}'));
}

Widget app() => FluxyApp(
  initialRoute: '/',
  getPages: [
    FluxyPage(
      name: '/',
      page: () => const Scaffold(body: Text('home')),
    ),
    FluxyPage(
      name: '/product',
      binding: ProductBinding(),
      page: () => const ProductView(),
    ),
    FluxyPage(
      name: '/shared-owner',
      binding: SharedBinding(),
      page: () => const SharedView(),
    ),
    FluxyPage(name: '/shared-reader', page: () => const SharedView()),
  ],
);

Finder anyText(String s) => find.text(s, skipOffstage: false);

void main() {
  tearDown(() {
    made.clear();
    Fluxy.reset();
  });

  testWidgets('each page keeps its own controller while the other is on top', (
    t,
  ) async {
    await t.pumpWidget(app());
    Fluxy.toNamed('/product');
    await t.pumpAndSettle();
    Fluxy.toNamed('/product', preventDuplicates: false);
    await t.pumpAndSettle();
    expect(made.map((c) => c.id), [1, 2]);
    expect(anyText('build 1'), findsOneWidget);
    expect(anyText('build 2'), findsOneWidget);

    // The page underneath rebuilds while page 2 is on top.
    made[0].count.value = 5;
    await t.pump();
    expect(anyText('obx 1:5'), findsOneWidget);
    expect(anyText('obx 2:0'), findsOneWidget);
    expect(anyText('nested 1:5'), findsOneWidget);
    expect(anyText('nested 2:0'), findsOneWidget);

    made[1].count.value = 7;
    await t.pump();
    expect(anyText('obx 2:7'), findsOneWidget);
    expect(anyText('obx 1:5'), findsOneWidget);

    Fluxy.back();
    await t.pumpAndSettle();
    expect(made[1].isClosed, isTrue);
    expect(made[0].isClosed, isFalse);
    made[0].count.value = 6;
    await t.pump();
    expect(find.text('obx 1:6'), findsOneWidget);
  });

  testWidgets('of(context) never reads another page\'s registration', (
    t,
  ) async {
    await t.pumpWidget(app());
    Fluxy.toNamed('/shared-owner');
    await t.pumpAndSettle();
    Fluxy.toNamed('/shared-reader');
    await t.pumpAndSettle();
    // The reader has no registration above it: it gets the root one, not
    // the one of the page underneath.
    expect(find.text('shared 99'), findsOneWidget);
    expect(anyText('shared 1'), findsOneWidget);
  });
}
