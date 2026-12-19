// Regressions found in the v1.2.0 review.
import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:material_ui/material_ui.dart';

class Detail extends StatelessWidget {
  const Detail(this.id, {super.key});
  final int id;
  @override
  Widget build(BuildContext context) => Scaffold(body: Text('detail $id'));
}

class Box<T> extends StatelessWidget {
  const Box({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox();
}

Widget app() => BrookApp(
  getPages: [
    BrookPage(
      name: '/',
      page: () => const Scaffold(body: Text('root')),
    ),
    BrookPage(
      name: '/item/:id',
      page: () => const Scaffold(body: Text('item')),
    ),
  ],
);

List<String> locations() => [
  for (final e in Brook.rootController.rootDelegate.stack.entries) e.location,
];

void main() {
  tearDown(() => Brook.reset());

  group('parameters with a query in the address', () {
    testWidgets('toNamed merges them into the query', (t) async {
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      Brook.toNamed('/item/1?a=1', parameters: {'q': 'x'});
      await t.pumpAndSettle();
      expect(locations(), ['/', '/item/1?a=1&q=x']);
      expect(Brook.parameters, {'a': '1', 'q': 'x', 'id': '1'});
    });

    testWidgets('a parameter replaces a query value of the same name', (
      t,
    ) async {
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      Brook.offAllNamed('/item/2?q=old', parameters: {'q': 'new'});
      await t.pumpAndSettle();
      expect(locations(), ['/item/2?q=new']);
    });

    testWidgets('offNamed and offAndToNamed too', (t) async {
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      Brook.toNamed('/item/1');
      await t.pumpAndSettle();
      Brook.offNamed('/item/2?a=1', parameters: {'b': '2'});
      await t.pumpAndSettle();
      expect(locations(), ['/', '/item/2?a=1&b=2']);
      Brook.offAndToNamed('/item/3?a=1', parameters: {'c': '3'});
      await t.pumpAndSettle();
      expect(locations(), ['/', '/item/3?a=1&c=3']);
    });
  });

  testWidgets('Brook.to of the same widget type shows the new one', (t) async {
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    final first = Brook.to(() => const Detail(1));
    await t.pumpAndSettle();
    Brook.to(() => const Detail(2));
    await t.pumpAndSettle();
    expect(find.text('detail 2'), findsOneWidget);
    expect(find.text('detail 1'), findsNothing);
    expect(locations(), ['/', '/Detail']);
    expect(await first, isNull);
    Brook.back();
    await t.pumpAndSettle();
    expect(find.text('root'), findsOneWidget);
  });

  testWidgets('back(times:) counts an open dialog as one step', (t) async {
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    Brook.toNamed('/item/1');
    await t.pumpAndSettle();
    Brook.toNamed('/item/2');
    await t.pumpAndSettle();
    Brook.dialog(const Text('dlg'));
    await t.pumpAndSettle();
    Brook.back(times: 2);
    await t.pumpAndSettle();
    expect(Brook.isDialogOpen, isFalse);
    expect(find.text('dlg'), findsNothing);
    expect(locations(), ['/', '/item/1']);
  });

  testWidgets('back(times:) with only dialogs open leaves the pages', (
    t,
  ) async {
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    Brook.toNamed('/item/1');
    await t.pumpAndSettle();
    Brook.dialog(const Text('one'));
    await t.pumpAndSettle();
    Brook.dialog(const Text('two'));
    await t.pumpAndSettle();
    Brook.back(times: 2);
    await t.pumpAndSettle();
    expect(Brook.isDialogOpen, isFalse);
    expect(locations(), ['/', '/item/1']);
  });

  group('improvements', () {
    testWidgets('an unknown address keeps its address', (t) async {
      await t.pumpWidget(
        BrookApp(
          unknownRoute: BrookPage(
            name: '/404',
            page: () => const Scaffold(body: Text('nf')),
          ),
          getPages: [
            BrookPage(
              name: '/',
              page: () => const Scaffold(body: Text('root')),
            ),
          ],
        ),
      );
      await t.pumpAndSettle();
      Brook.toNamed('/typo?from=mail');
      await t.pumpAndSettle();
      expect(find.text('nf'), findsOneWidget);
      expect(locations(), ['/', '/typo?from=mail']);
      expect(Brook.currentRoute, '/typo');
      expect(Brook.parameters['from'], 'mail');
      expect(
        Brook.rootController.rootDelegate.currentConfiguration.toString(),
        '/typo?from=mail',
      );
    });

    testWidgets('an empty redirect address is reported and cancels', (t) async {
      await t.pumpWidget(
        BrookApp(
          getPages: [
            BrookPage(
              name: '/',
              page: () => const Scaffold(body: Text('root')),
            ),
            BrookPage(
              name: '/a',
              page: () => const Scaffold(body: Text('a')),
              redirect: (_) => '',
            ),
          ],
        ),
      );
      await t.pumpAndSettle();
      final f = Brook.toNamed('/a');
      await t.pumpAndSettle();
      expect(t.takeException(), isArgumentError);
      expect(await f, isNull);
      expect(locations(), ['/']);
    });

    test('directRouteName', () {
      expect(BrookDelegate.directRouteName(() => const Detail(1)), '/Detail');
      expect(
        BrookDelegate.directRouteName(() => const SizedBox()),
        '/SizedBox',
      );
      expect(BrookDelegate.directRouteName(() => const Box<int>()), '/Box');
    });

    testWidgets('the home page is /', (t) async {
      await t.pumpWidget(const BrookApp(home: Scaffold(body: Text('home'))));
      await t.pumpAndSettle();
      expect(Brook.currentRoute, '/');
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('topRoute follows pages and dialogs', (t) async {
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      final delegate = Brook.rootController.rootDelegate;
      expect(delegate.topRoute, isA<PageRoute>());
      Brook.dialog(const Text('dlg'));
      await t.pumpAndSettle();
      expect(delegate.topRoute, isA<PopupRoute>());
      expect(Brook.rawRoute, same(delegate.topRoute));
      Brook.back(result: 1);
      await t.pumpAndSettle();
      expect(delegate.topRoute, isA<PageRoute>());
      Brook.toNamed('/item/1');
      await t.pumpAndSettle();
      expect(delegate.topRoute?.settings.name, isNot('/'));
      Brook.back();
      await t.pumpAndSettle();
      expect(delegate.topRoute, isA<PageRoute>());
    });

    testWidgets('back(result:) still hands a dialog its result', (t) async {
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      final f = Brook.dialog<int>(const Text('dlg'));
      await t.pumpAndSettle();
      Brook.back(result: 7);
      await t.pumpAndSettle();
      expect(await f, 7);
    });

    testWidgets('an unknown navigator id is a FlutterError', (t) async {
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      expect(() => Brook.toNamed('/item/1', id: 'nope'), throwsFlutterError);
    });

    testWidgets('offAll keeps the routeName it was given', (t) async {
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      Brook.offAll(() => const Detail(1), routeName: '/detail-one');
      await t.pumpAndSettle();
      expect(locations(), ['/detail-one']);
    });

    testWidgets('off replaces a page of the same type', (t) async {
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      Brook.to(() => const Detail(1));
      await t.pumpAndSettle();
      Brook.off(() => const Detail(2));
      await t.pumpAndSettle();
      expect(find.text('detail 2'), findsOneWidget);
      expect(locations(), ['/', '/Detail']);
    });
  });
  group('deferred items', () {
    testWidgets('an address on the stack is gone back to (browser back)', (
      t,
    ) async {
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      final one = Brook.toNamed('/item/1');
      await t.pumpAndSettle();
      final two = Brook.toNamed('/item/2');
      await t.pumpAndSettle();
      final delegate = Brook.rootController.rootDelegate;
      final kept = delegate.stack.entries[1].key;
      await delegate.setNewRoutePath(Uri.parse('/item/1'));
      await t.pumpAndSettle();
      expect(locations(), ['/', '/item/1']);
      expect(delegate.stack.top!.key, kept);
      expect(await two, isNull);
      // Forward: a new address is pushed.
      await delegate.setNewRoutePath(Uri.parse('/item/2'));
      await t.pumpAndSettle();
      expect(locations(), ['/', '/item/1', '/item/2']);
      one?.ignore();
    });

    testWidgets('system back closes a dialog on an outlet navigator first', (
      t,
    ) async {
      await t.pumpWidget(
        BrookApp(
          getPages: [
            BrookPage(
              name: '/',
              page: () => const Scaffold(body: Text('root')),
            ),
            BrookPage(
              name: '/shell',
              participatesInRootNavigator: true,
              page: () =>
                  const Scaffold(body: BrookRouterOutlet(parent: '/shell')),
              children: [
                BrookPage(
                  name: '/tab',
                  participatesInRootNavigator: false,
                  page: () => Scaffold(
                    body: Builder(
                      builder: (context) => TextButton(
                        onPressed: () => showDialog<void>(
                          context: context,
                          useRootNavigator: false,
                          builder: (_) => const Text('inner dialog'),
                        ),
                        child: const Text('open'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
      await t.pumpAndSettle();
      Brook.toNamed('/shell/tab');
      await t.pumpAndSettle();
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('inner dialog'), findsOneWidget);
      final delegate = Brook.rootController.rootDelegate;
      expect(await delegate.popRoute(), isTrue);
      await t.pumpAndSettle();
      expect(find.text('inner dialog'), findsNothing);
      expect(locations(), ['/', '/shell/tab']);
      // Brook.back too.
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      Brook.back();
      await t.pumpAndSettle();
      expect(find.text('inner dialog'), findsNothing);
      expect(locations(), ['/', '/shell/tab']);
    });

    testWidgets('a dialog that refuses to close keeps the page under it', (
      t,
    ) async {
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      Brook.toNamed('/item/1');
      await t.pumpAndSettle();
      Brook.dialog(const PopScope(canPop: false, child: Text('stay')));
      await t.pumpAndSettle();
      expect(await Brook.rootController.rootDelegate.popRoute(), isTrue);
      await t.pumpAndSettle();
      expect(find.text('stay'), findsOneWidget);
      expect(locations(), ['/', '/item/1']);
    });
  });
}
