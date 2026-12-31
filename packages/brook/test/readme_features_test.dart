// The README's Features examples, run as tests so they stay true. Keep in step.
import 'dart:io';

import 'package:brook/brook.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class User {
  const User(this.name);
  final String name;
}

class Product {
  const Product(this.id);
  final String id;
}

class CartController extends BrookController {
  String get label => 'real';
}

class FakeCart extends CartController {
  @override
  String get label => 'fake';
}

class Api {
  Future<User> user(int id) async => User('User $id');
  Future<void> save(List<String> todos) async => throw StateError('refused');
}

final api = Api();
final cart = Dep(() => CartController());
const productRoute = BrookRoute<Product>('/product/:id');

Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  tearDown(() {
    Brook.clearOverrides();
    Brook.reset();
  });

  testWidgets('state that updates the screen', (tester) async {
    final count = 0.obs;
    await tester.pumpWidget(host(Obx(() => Text('${count.value}'))));
    count.value++;
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });

  test('values that follow other values', () {
    final price = 20.obs;
    final quantity = 3.obs;
    final total = Computed(() => price.value * quantity.value);
    expect(total.value, 60);
    quantity.value = 5;
    expect(total.value, 100);
  });

  test('undo and redo', () {
    final todos = ['Milk'].obs;
    final history = todos.withHistory();
    todos.add('Bread');
    expect(todos, ['Milk', 'Bread']);
    history.undo();
    expect(todos, ['Milk']);
    history.redo();
    expect(todos, ['Milk', 'Bread']);
  });

  testWidgets('the undo button enables itself', (tester) async {
    final todos = ['Milk'].obs;
    final history = todos.withHistory();
    await tester.pumpWidget(
      host(
        Obx(
          () => IconButton(
            icon: const Icon(Icons.undo),
            onPressed: history.canUndo ? history.undo : null,
          ),
        ),
      ),
    );
    bool enabled() =>
        tester.widget<IconButton>(find.byType(IconButton)).onPressed != null;
    expect(enabled(), isFalse);
    todos.add('Bread');
    await tester.pump();
    expect(enabled(), isTrue);
    await tester.tap(find.byType(IconButton));
    await tester.pump();
    expect(todos, ['Milk']);
    expect(enabled(), isFalse);
  });

  testWidgets('a form shares one history', (tester) async {
    final title = ''.obs;
    final tags = <String>[].obs;
    final form = RxHistory([title, tags], coalesce: [title]);
    title.value = 'T';
    await tester.pump(const Duration(milliseconds: 50));
    title.value = 'Trip';
    expect(form.undoCount, 1, reason: 'a typed word is one step');
    expect(form.isDirty, isTrue);
    form.markClean();
    expect(form.isDirty, isFalse);
    form.dispose();
  });

  test('a refused change undoes itself', () async {
    final todos = ['Milk'].obs;
    final history = todos.withHistory();
    final saving = history.group(() async {
      todos.add('Eggs');
      await api.save(todos);
    }, undoOnError: true);
    expect(todos, ['Milk', 'Eggs']);
    await expectLater(saving, throwsStateError);
    expect(todos, ['Milk']);
  });

  testWidgets('why did this rebuild', (tester) async {
    final log = <String>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => log.add(message!);
    try {
      Brook.traceRebuilds = .changes;
      Brook.traceRebuildsOnly = {CartController};
      final count = 0.obs.named('count');
      await tester.pumpWidget(host(Obx(() => Text('${count.value}'))));
      count.value++;
      await tester.pump();
      expect(log, isEmpty, reason: 'not a value of CartController');

      Brook.traceRebuildsOnly = {};
      count.value++;
      await tester.pump();
      expect(log.single, contains('    count: 1 → 2\n      written by '));
    } finally {
      Brook.traceRebuilds = .off;
      Brook.traceRebuildsOnly = {};
      debugPrint = print;
    }
  });

  testWidgets('data from a server', (tester) async {
    final userId = 1.obs;
    final user = AsyncComputed((ref) => api.user(userId.value));
    await tester.pumpWidget(
      host(
        Obx(
          () => user.when(
            loading: () => const CircularProgressIndicator(),
            success: (u) => Text(u.name),
            error: (e) => Text('$e'),
          ),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump();
    expect(find.text('User 1'), findsOneWidget);
    userId.value = 2;
    await tester.pump();
    await tester.pump();
    expect(find.text('User 2'), findsOneWidget);
  });

  testWidgets('dependencies', (tester) async {
    cart.overrideWith(FakeCart());
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) {
            final c = cart.of(context);
            return Text(c.label);
          },
        ),
      ),
    );
    expect(find.text('fake'), findsOneWidget);
  });

  testWidgets('snackbars when something changes', (tester) async {
    final error = RxnString();
    await tester.pumpWidget(
      BrookApp(
        snackbarStyle: const SnackbarStyle(
          backgroundColor: Colors.indigo,
          textColor: Colors.white,
        ),
        home: RxListener(
          error,
          listener: (context, error) {
            if (error != null) Brook.snackbar('Cart', error);
          },
          child: const Text('cart view'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    error.value = 'Sold out';
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('cart view'), findsOneWidget);
    expect(find.text('Sold out'), findsOneWidget);
    final bar = tester.widget<BrookSnackBar>(find.byType(BrookSnackBar));
    expect(bar.backgroundColor, Colors.indigo);
    Brook.closeAllSnackbars();
    await tester.pumpAndSettle();
  });

  testWidgets('pages that come back', (tester) async {
    await tester.pumpWidget(
      BrookApp(
        restorationScopeId: 'app',
        getPages: [
          BrookPage(name: '/', page: () => const Text('home')),
          BrookPage(
            name: productRoute.name,
            page: () => Builder(
              builder: (context) =>
                  Text('product ${productRoute.of(context).id}'),
            ),
            restorableArguments: RestorableArguments<Product>(
              save: (product) => product.id,
              restore: (id) => Product(id as String),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    productRoute.to(const Product('phone'), path: {'id': 'phone'});
    await tester.pumpAndSettle();
    await tester.restartAndRestore();
    await tester.pumpAndSettle();
    expect(find.text('product phone'), findsOneWidget);
    Brook.back();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('typed navigation', (tester) async {
    await tester.pumpWidget(
      BrookApp.router(
        getPages: [
          BrookPage(name: '/', page: () => const Text('home')),
          BrookPage(
            name: productRoute.name,
            page: () => Builder(
              builder: (context) {
                final product = productRoute.of(context);
                return Text('product ${product.id}');
              },
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    const phone = Product('7');
    productRoute.to(phone, path: {'id': phone.id});
    await tester.pumpAndSettle();
    expect(find.text('product 7'), findsOneWidget);
  });

  test('page transitions: every one is named', () {
    final readme = File('README.md').readAsStringSync();
    final section = readme
        .split('### Page transitions')[1]
        .split('### Your own logo')[0];
    final table = section
        .split('\n')
        .where((line) => line.startsWith('|'))
        .join();
    final names = [
      for (final match in RegExp('`(\\w+)`').allMatches(table)) match[1]!,
    ];
    expect(names..sort(), [for (final t in Transition.values) t.name]..sort());
    expect(section, contains('${Transition.values.length} to choose from'));
  });

  testWidgets('a logo as a transition, and a random one', (tester) async {
    final logoTransition = OutlineTransition.svg(
      'M50 0 L61 35 H98 L68 57 L79 91 L50 70 L21 91 L32 57 L2 35 H39 Z',
    );
    await tester.pumpWidget(
      BrookApp(
        randomTransitions: Transition.all,
        getPages: [
          BrookPage(name: '/', page: () => const Text('home')),
          BrookPage(
            name: '/a',
            page: () => const Text('a'),
            customTransition: logoTransition,
          ),
          BrookPage(name: '/b', page: () => const Text('b')),
        ],
      ),
    );
    await tester.pumpAndSettle();
    Brook.defaultTransition = Transition.cube;
    expect(Brook.defaultTransition, Transition.cube);
    for (final page in ['a', 'b']) {
      Brook.toNamed('/$page');
      await tester.pumpAndSettle();
      expect(find.text(page), findsOneWidget);
    }
    final path = OutlineTransition(
      logoTransition.outline,
      size: .6,
      duration: const Duration(milliseconds: 400),
    );
    expect(path.size, .6);
    final icon = OutlineTransition.icon(
      OutlineIcon.settings,
      color: Colors.blue,
      stroke: const BorderSide(color: Colors.white, width: 3),
      shadow: Colors.black54,
    );
    expect(icon.stroke!.width, 3);
    final names = File('README.md')
        .readAsStringSync()
        .split('\n')
        .singleWhere((line) => line.startsWith('Icons: '));
    for (final icon in OutlineIcon.values) {
      expect(names, contains('`${icon.name}`'));
    }
  });

  testWidgets('translations', (tester) async {
    await tester.pumpWidget(
      BrookApp.router(
        getPages: [
          BrookPage(name: '/', page: () => Obx(() => Text('items'.trCount(3)))),
        ],
        translationsKeys: const {
          'en_US': {'items.one': '1 item', 'items.other': '@count items'},
          'de_DE': {'items.one': '1 Artikel', 'items.other': '@count Artikel'},
        },
        locale: const Locale('en', 'US'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('3 items'), findsOneWidget);
    // Not awaited: it completes on the next pumped frame.
    Brook.updateLocale(const Locale('de', 'DE'));
    await tester.pumpAndSettle();
    expect(find.text('3 Artikel'), findsOneWidget);
  });

  test('the quick fix of the lint example', () {
    final rows = <Map<String, dynamic>>[
      {'name': 'Milk', 'done': false},
    ].obs;
    var notified = 0;
    rows.addListener(() => notified++);
    rows.patch(0, {'done': true});
    expect(rows[0]['done'], isTrue);
    expect(notified, 1);
  });
}
