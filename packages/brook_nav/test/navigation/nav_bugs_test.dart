// The bugs B1-B7 in the old router, confirmed on v1.0.0. Each test is skipped
// until the phase that fixes it.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:material_ui/material_ui.dart';

import 'utils/stack.dart';

Widget text(String s) => Scaffold(body: Text(s));

class Detail extends StatelessWidget {
  const Detail({super.key});
  @override
  Widget build(BuildContext context) => text('detail');
}

void main() {
  tearDown(Brook.reset);

  testWidgets('B1: a static route wins over an earlier /:id', (t) async {
    await t.pumpWidget(
      BrookApp.router(
        getPages: [
          BrookPage(name: '/', page: () => text('root')),
          BrookPage(name: '/:id', page: () => text('item')),
          BrookPage(name: '/settings', page: () => text('settings')),
        ],
      ),
    );
    await t.pumpAndSettle();
    Brook.toNamed('/settings');
    await t.pumpAndSettle();
    expect(find.text('settings'), findsOneWidget);
    expect(Brook.parameters['id'], isNull);
  });

  testWidgets('B2: navigations apply in call order', (t) async {
    final gate = Completer<void>();
    await t.pumpWidget(
      BrookApp.router(
        getPages: [
          BrookPage(name: '/', page: () => text('root')),
          BrookPage(
            name: '/a',
            page: () => text('a'),
            redirect: (_) async {
              await gate.future;
              return null;
            },
          ),
          BrookPage(name: '/b', page: () => text('b')),
        ],
      ),
    );
    await t.pumpAndSettle();
    Brook.toNamed('/a');
    Brook.toNamed('/b');
    await t.pump();
    gate.complete();
    await t.pumpAndSettle();
    expect(stackNames(), ['/', '/a', '/b']);
    expect(find.text('b'), findsOneWidget);
  });

  testWidgets('B3: currentRoute is the address inside nested pages', (t) async {
    await t.pumpWidget(
      BrookApp.router(
        initialRoute: '/shell/x',
        getPages: [
          BrookPage(
            name: '/shell',
            participatesInRootNavigator: true,
            page: () => Scaffold(body: BrookRouterOutlet(parent: '/shell')),
            children: [BrookPage(name: '/x', page: () => const Text('x'))],
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('x'), findsOneWidget);
    expect(Brook.currentRoute, '/shell/x');
  });

  testWidgets('B4: Brook.to does not change the route table', (t) async {
    await t.pumpWidget(
      BrookApp.router(
        getPages: [BrookPage(name: '/', page: () => text('root'))],
      ),
    );
    await t.pumpAndSettle();
    final delegate = Brook.rootController.rootDelegate;
    final before = delegate.registeredRoutes.length;
    Brook.to(() => const Detail());
    await t.pumpAndSettle();
    expect(delegate.registeredRoutes.length, before);
  });

  testWidgets('B5: a pop inside an outlet updates the stack and the URL', (
    t,
  ) async {
    await t.pumpWidget(
      BrookApp.router(
        initialRoute: '/shell',
        getPages: [
          BrookPage(
            name: '/shell',
            participatesInRootNavigator: true,
            page: () => Scaffold(
              body: BrookRouterOutlet(
                parent: '/shell',
                initialRoute: '/shell/a',
              ),
            ),
            children: [
              BrookPage(name: '/a', page: () => const Text('a')),
              BrookPage(
                name: '/b',
                page: () => const Text('b'),
                children: [BrookPage(name: '/c', page: () => const Text('c'))],
              ),
            ],
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
    Brook.toNamed('/shell/b/c');
    await t.pumpAndSettle();
    expect(find.text('c'), findsOneWidget);
    Navigator.of(t.element(find.text('c'))).pop();
    await t.pumpAndSettle();
    expect(find.text('b'), findsOneWidget);
    expect(Brook.currentRoute, '/shell/b');
  });

  testWidgets('B6: an outlet two levels down shows its own pages', (t) async {
    await t.pumpWidget(
      BrookApp.router(
        initialRoute: '/a/b/c',
        getPages: [
          BrookPage(
            name: '/a',
            participatesInRootNavigator: true,
            page: () =>
                Scaffold(body: BrookRouterOutlet(parent: '/a', levels: 1)),
            children: [
              BrookPage(
                name: '/b',
                page: () => BrookRouterOutlet(parent: '/a/b'),
                children: [BrookPage(name: '/c', page: () => const Text('c'))],
              ),
            ],
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('c'), findsOneWidget);
  });

  testWidgets('B7: redirects run app first, then outer pages first, in order', (
    t,
  ) async {
    final log = <String>[];
    BrookRedirect r(String tag) => (_) {
      log.add(tag);
      return null;
    };
    await t.pumpWidget(
      BrookApp.router(
        redirect: r('app'),
        getPages: [
          BrookPage(name: '/', page: () => text('root')),
          BrookPage(
            name: '/a',
            page: () => text('a'),
            redirect: r('parent'),
            children: [
              BrookPage(
                name: '/b',
                page: () => text('b'),
                redirect: r('child'),
              ),
            ],
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
    log.clear();
    Brook.toNamed('/a/b');
    await t.pumpAndSettle();
    expect(log, ['app', 'parent', 'child']);
    expect(find.text('b'), findsOneWidget);
  });
}
