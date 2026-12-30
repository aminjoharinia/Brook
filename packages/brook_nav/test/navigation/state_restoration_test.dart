// State restoration: the page history survives the system killing the app in
// the background, when BrookApp has a restorationScopeId.
import 'dart:convert';

import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class Product {
  const Product(this.id);
  final int id;
}

const productRoute = BrookRoute<Product>('/product/:id');
const noteRoute = BrookRoute<String>('/note');

List<BrookPage> pages() => [
  BrookPage(
    name: '/',
    page: () => const Scaffold(body: Text('home')),
  ),
  BrookPage(
    name: '/list',
    page: () => Scaffold(
      body: ListView.builder(
        restorationId: 'list',
        itemExtent: 100,
        itemCount: 100,
        itemBuilder: (_, i) => Text('row $i'),
      ),
    ),
  ),
  BrookPage(
    name: productRoute.name,
    page: () => Builder(
      builder: (context) =>
          Scaffold(body: Text('product ${productRoute.of(context).id}')),
    ),
    restorableArguments: RestorableArguments<Product>(
      save: (product) => {'id': product.id},
      restore: (saved) => Product(saved['id'] as int),
    ),
  ),
  BrookPage(
    name: noteRoute.name,
    page: () => Builder(
      builder: (context) =>
          Scaffold(body: Text('note ${noteRoute.of(context)}')),
    ),
  ),
  BrookPage(
    name: '/any',
    page: () => const Scaffold(body: Text('any')),
  ),
  BrookPage(
    name: '/bad-save',
    page: () => const Scaffold(body: Text('bad save')),
    restorableArguments: RestorableArguments<Product>(
      save: (_) => throw 'cannot save',
      restore: (_) => const Product(0),
    ),
  ),
  BrookPage(
    name: '/bad-restore',
    page: () => const Scaffold(body: Text('bad restore')),
    restorableArguments: RestorableArguments<Product>(
      save: (product) => product.id,
      restore: (_) => throw 'cannot restore',
    ),
  ),
  BrookPage(
    name: '/login',
    page: () => const Scaffold(body: Text('login')),
  ),
];

Widget app({
  String? scope = 'app',
  BrookRedirect? redirect,
  String? initialRoute,
  VoidCallback? onReady,
}) => BrookApp(
  restorationScopeId: scope,
  getPages: pages(),
  redirect: redirect,
  initialRoute: initialRoute,
  onReady: onReady,
);

List<String> locations() => [
  for (final e in Brook.rootController.rootDelegate.stack.entries) e.location,
];

void main() {
  tearDown(Brook.reset);

  Future<void> start(WidgetTester t, Widget app) async {
    await t.pumpWidget(app);
    await t.pumpAndSettle();
  }

  Future<void> killAndReturn(WidgetTester t) async {
    await t.restartAndRestore();
    await t.pumpAndSettle();
  }

  testWidgets('the whole history comes back, and back works', (t) async {
    await start(t, app());
    Brook.toNamed('/any?tab=2');
    productRoute.to(const Product(7), path: {'id': '7'});
    noteRoute.to('milk');
    await t.pumpAndSettle();

    await killAndReturn(t);
    expect(locations(), ['/', '/any?tab=2', '/product/7', '/note']);
    expect(find.text('note milk'), findsOneWidget);

    Brook.back();
    await t.pumpAndSettle();
    expect(find.text('product 7'), findsOneWidget);
    Brook.back();
    await t.pumpAndSettle();
    expect(find.text('any'), findsOneWidget);
    expect(Brook.parameters['tab'], '2');
    Brook.back();
    await t.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('it is there in the first frame', (t) async {
    await start(t, app());
    noteRoute.to('milk');
    await t.pumpAndSettle();
    await t.restartAndRestore();
    expect(find.text('note milk'), findsOneWidget);
  });

  testWidgets('it comes back a second time, after more pages', (t) async {
    await start(t, app());
    noteRoute.to('milk');
    await t.pumpAndSettle();
    await killAndReturn(t);
    Brook.toNamed('/list');
    await t.pumpAndSettle();
    await killAndReturn(t);
    expect(locations(), ['/', '/note', '/list']);
    Brook.back();
    Brook.back();
    await t.pumpAndSettle();
    await killAndReturn(t);
    expect(locations(), ['/']);
  });

  testWidgets('without a restorationScopeId nothing is saved', (t) async {
    await start(t, app(scope: null));
    noteRoute.to('milk');
    await t.pumpAndSettle();
    final delegate = Brook.rootController.rootDelegate;
    expect(delegate.savesHistory, isFalse);
    expect(
      delegate.historyStateFor(delegate.currentConfiguration!),
      isNot(contains('stack')),
    );
    expect(delegate.stack.top!.page.restorationId, isNull);
  });

  testWidgets('a page opened twice', (t) async {
    await start(t, app());
    noteRoute.to('a', preventDuplicates: false);
    noteRoute.to('b', preventDuplicates: false);
    await t.pumpAndSettle();
    await killAndReturn(t);
    expect(find.text('note b'), findsOneWidget);
    Brook.back();
    await t.pumpAndSettle();
    expect(find.text('note a'), findsOneWidget);
  });

  testWidgets('the scroll position of a page', (t) async {
    await start(t, app());
    Brook.toNamed('/list');
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView), const Offset(0, -2000));
    await t.pumpAndSettle();
    final offset = t
        .state<ScrollableState>(find.byType(Scrollable))
        .position
        .pixels;
    expect(offset, greaterThan(1000));

    await killAndReturn(t);
    expect(
      t.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
      offset,
    );
  });

  group('a page does not get what a page that was left out had kept', () {
    BrookPage list(String name) => BrookPage(
      name: name,
      page: () => Scaffold(
        body: ListView.builder(
          restorationId: 'list',
          itemExtent: 100,
          itemCount: 100,
          itemBuilder: (_, i) => Text('$name $i'),
        ),
      ),
    );

    double scrolled(WidgetTester t) =>
        t.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

    Future<void> scroll(WidgetTester t) async {
      await t.drag(find.byType(ListView), const Offset(0, -2000));
      await t.pumpAndSettle();
      expect(scrolled(t), greaterThan(1000));
    }

    testWidgets('the page a redirect opens instead', (t) async {
      var signedIn = true;
      await start(
        t,
        BrookApp(
          restorationScopeId: 'app',
          getPages: [...pages(), list('/secret'), list('/sign-in')],
          redirect: (r) => !signedIn && r.path == '/secret' ? '/sign-in' : null,
        ),
      );
      Brook.toNamed('/secret');
      await t.pumpAndSettle();
      await scroll(t);
      signedIn = false;
      await killAndReturn(t);
      expect(locations(), ['/', '/sign-in']);
      expect(scrolled(t), 0);
    });

    testWidgets('the next page that is opened', (t) async {
      await start(
        t,
        BrookApp(
          restorationScopeId: 'app',
          getPages: [...pages(), list('/a'), list('/b')],
        ),
      );
      // Nobody can save these arguments, so the page is not in the history.
      Brook.toNamed('/a', arguments: const Product(1));
      await t.pumpAndSettle();
      await scroll(t);
      await killAndReturn(t);
      expect(locations(), ['/']);
      Brook.toNamed('/b');
      await t.pumpAndSettle();
      expect(scrolled(t), 0);
    });
  });

  group('what cannot be built again is left out, with all above it', () {
    testWidgets('a page without a name', (t) async {
      await start(t, app());
      Brook.toNamed('/any');
      Brook.to(() => const Scaffold(body: Text('direct')));
      noteRoute.to('milk');
      await t.pumpAndSettle();
      await killAndReturn(t);
      expect(locations(), ['/', '/any']);
    });

    testWidgets('arguments that nobody can save', (t) async {
      await start(t, app());
      Brook.toNamed('/any', arguments: const Product(1));
      await t.pumpAndSettle();
      await killAndReturn(t);
      expect(locations(), ['/']);
    });

    testWidgets('arguments whose save throws, which is reported', (t) async {
      await start(t, app());
      Brook.toNamed('/any');
      Brook.toNamed('/bad-save', arguments: const Product(1));
      await t.pumpAndSettle();
      expect(t.takeException(), 'cannot save');
      await killAndReturn(t);
      expect(locations(), ['/', '/any']);
    });

    testWidgets('arguments whose restore throws, which is reported', (t) async {
      await start(t, app());
      Brook.toNamed('/bad-restore', arguments: const Product(1));
      Brook.toNamed('/any');
      await t.pumpAndSettle();
      await killAndReturn(t);
      expect(t.takeException(), 'cannot restore');
      expect(locations(), ['/']);
    });

    testWidgets('nothing left: the app starts at its initialRoute', (t) async {
      await start(t, app(initialRoute: '/any'));
      Brook.offAll(() => const Scaffold(body: Text('direct')));
      await t.pumpAndSettle();
      await killAndReturn(t);
      expect(locations(), ['/any']);
    });
  });

  group('redirects run again', () {
    testWidgets('signed out meanwhile', (t) async {
      var signedIn = true;
      await start(
        t,
        app(
          redirect: (r) => !signedIn && r.path != '/' && r.path != '/login'
              ? '/login'
              : null,
        ),
      );
      noteRoute.to('secret');
      Brook.toNamed('/any');
      await t.pumpAndSettle();
      signedIn = false;
      await killAndReturn(t);
      expect(locations(), ['/', '/login']);
    });

    testWidgets('a slow one', (t) async {
      await start(
        t,
        app(
          redirect: (r) =>
              Future.delayed(const Duration(milliseconds: 50), () => null),
        ),
      );
      noteRoute.to('milk');
      Brook.toNamed('/any');
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      expect(locations(), ['/', '/note', '/any']);
      await t.restartAndRestore();
      // No frame is scheduled while the redirects run.
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      await t.pumpAndSettle();
      expect(locations(), ['/', '/note', '/any']);
    });

    testWidgets('one that stops every page: the initialRoute', (t) async {
      var stop = false;
      await start(
        t,
        app(redirect: (r) => stop && r.path != '/' ? NavRequest.stop : null),
      );
      Brook.offAllNamed('/any');
      await t.pumpAndSettle();
      stop = true;
      await killAndReturn(t);
      expect(locations(), ['/']);
    });
  });

  testWidgets('onEnter runs for the pages, onReady after them', (t) async {
    List<String>? ready;
    await start(t, app(onReady: () => ready = locations()));
    expect(ready, ['/']);
    Brook.toNamed('/any');
    await t.pumpAndSettle();
    await killAndReturn(t);
    expect(ready, ['/', '/any']);
  });

  testWidgets('an unknown address stays that', (t) async {
    await start(t, app());
    Brook.toNamed('/nowhere');
    await t.pumpAndSettle();
    await killAndReturn(t);
    expect(locations(), ['/', '/nowhere']);
    expect(find.text('Route not found'), findsOneWidget);
  });

  testWidgets('restartApp still starts over', (t) async {
    await start(t, app());
    noteRoute.to('milk');
    await t.pumpAndSettle();
    Brook.rootController.restartApp();
    await t.pumpAndSettle();
    expect(locations(), ['/']);
    await killAndReturn(t);
    expect(locations(), ['/']);
  });

  testWidgets('pages in an outlet', (t) async {
    await start(
      t,
      BrookApp(
        restorationScopeId: 'app',
        getPages: [
          BrookPage(
            name: '/shop',
            participatesInRootNavigator: true,
            page: () => const Scaffold(
              body: Column(
                children: [
                  Text('shell'),
                  Expanded(
                    child: BrookRouterOutlet(
                      parent: '/shop',
                      restorationScopeId: 'shop',
                      emptyWidget: Text('empty'),
                    ),
                  ),
                ],
              ),
            ),
            children: [
              BrookPage(name: '/item/:id', page: () => const Text('item')),
            ],
          ),
        ],
      ),
    );
    Brook.toNamed('/shop/item/1');
    Brook.toNamed('/shop/item/2');
    await t.pumpAndSettle();
    await killAndReturn(t);
    expect(locations(), ['/shop', '/shop/item/1', '/shop/item/2']);
    expect(find.text('shell'), findsOneWidget);
    expect(find.text('item'), findsOneWidget);
    Brook.back();
    Brook.back();
    await t.pumpAndSettle();
    expect(find.text('empty'), findsOneWidget);
  });

  testWidgets('an app with only a home', (t) async {
    await start(
      t,
      const BrookApp(restorationScopeId: 'app', home: Text('only')),
    );
    Brook.to(() => const Text('direct'));
    await t.pumpAndSettle();
    await killAndReturn(t);
    expect(find.text('only'), findsOneWidget);
  });

  testWidgets('what the platform is told can be JSON', (t) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.navigation,
      (call) async {
        jsonEncode(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.navigation,
        null,
      ),
    );
    await start(t, app());
    productRoute.to(const Product(7), path: {'id': '7'});
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('BrookCupertinoApp too', (t) async {
    await start(
      t,
      BrookCupertinoApp(restorationScopeId: 'app', getPages: pages()),
    );
    noteRoute.to('milk');
    await t.pumpAndSettle();
    await killAndReturn(t);
    expect(locations(), ['/', '/note']);
  });
}
