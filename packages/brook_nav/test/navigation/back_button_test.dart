import 'dart:async';

import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'utils/stack.dart';

Widget text(String s) => Scaffold(body: Text(s));

Future<void> pump(
  WidgetTester t,
  List<BrookPage> pages, {
  String? initialRoute,
}) async {
  await t.pumpWidget(
    BrookApp.router(
      initialRoute: initialRoute,
      getPages: [
        BrookPage(name: '/', page: () => text('root')),
        ...pages,
      ],
    ),
  );
  await t.pumpAndSettle();
}

/// Android's back button.
Future<void> systemBack(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
}

/// A page whose [PopScope] refuses, noting what it was told in [log].
Widget guarded(String name, List<String> log, {Widget? child}) => PopScope(
  canPop: false,
  onPopInvokedWithResult: (didPop, _) => log.add('$name $didPop'),
  child: child ?? text(name),
);

/// [navigation] is over, without a page. Not awaited: one that still waits
/// would hang the test.
Future<void> expectCancelled(
  WidgetTester t,
  Future<Object?>? navigation,
) async {
  Object? result = 'waiting';
  navigation!.then((value) => result = value);
  await t.pump();
  expect(result, isNull);
}

void main() {
  tearDown(Brook.reset);

  group('the back button asks the PopScope', () {
    testWidgets('of the page it would close', (t) async {
      final log = <String>[];
      await pump(t, [
        BrookPage(name: '/form', page: () => guarded('form', log)),
      ]);
      Brook.toNamed('/form');
      await t.pumpAndSettle();
      await systemBack(t);
      expect(find.text('form'), findsOneWidget);
      expect(stackNames(), ['/', '/form']);
      expect(log, ['form false']);

      // The app may still close it ("Discard changes?" answered yes).
      Brook.back();
      await t.pumpAndSettle();
      expect(stackNames(), ['/']);
    });

    testWidgets('which may let it go', (t) async {
      await pump(t, [
        BrookPage(
          name: '/form',
          page: () => PopScope(child: text('form')),
        ),
      ]);
      Brook.toNamed('/form');
      await t.pumpAndSettle();
      await systemBack(t);
      expect(stackNames(), ['/']);
    });

    testWidgets('of the page on top only', (t) async {
      final log = <String>[];
      await pump(t, [
        BrookPage(name: '/form', page: () => guarded('form', log)),
        BrookPage(name: '/help', page: () => text('help')),
      ]);
      Brook.toNamed('/form');
      await t.pumpAndSettle();
      Brook.toNamed('/help');
      await t.pumpAndSettle();
      await systemBack(t);
      expect(stackNames(), ['/', '/form']);
      expect(log, isEmpty);
    });

    group('with nested pages:', () {
      List<BrookPage> shell(List<String> log, {bool guardInner = false}) => [
        BrookPage(
          name: '/home',
          participatesInRootNavigator: true,
          page: () => guarded(
            'shell',
            log,
            child: const Scaffold(body: BrookRouterOutlet(parent: '/home')),
          ),
          children: [
            BrookPage(name: '/feed', page: () => text('feed')),
            BrookPage(
              name: '/edit',
              page: () => guardInner ? guarded('edit', log) : text('edit'),
            ),
          ],
        ),
        BrookPage(name: '/over', page: () => text('over')),
      ];

      testWidgets('the nested page can refuse', (t) async {
        final log = <String>[];
        await pump(t, shell(log, guardInner: true), initialRoute: '/home/feed');
        Brook.toNamed('/home/edit');
        await t.pumpAndSettle();
        await systemBack(t);
        expect(stackNames(), ['/home/feed', '/home/edit']);
        expect(log, ['edit false']);
      });

      testWidgets('a shell that stays is not asked', (t) async {
        final log = <String>[];
        await pump(t, shell(log), initialRoute: '/home/feed');
        Brook.toNamed('/home/edit');
        await t.pumpAndSettle();
        await systemBack(t);
        expect(stackNames(), ['/home/feed']);
        expect(log, isEmpty);
        // On the last page the shell would go too.
        await systemBack(t);
        expect(stackNames(), ['/home/feed']);
        expect(log, ['shell false']);
      });

      testWidgets('nor is a nested page under another one', (t) async {
        final log = <String>[];
        await pump(t, shell(log, guardInner: true), initialRoute: '/home/edit');
        Brook.toNamed('/over');
        await t.pumpAndSettle();
        expect(find.text('over'), findsOneWidget);
        await systemBack(t);
        expect(stackNames(), ['/home/edit']);
        expect(log, isEmpty);
      });
    });
  });

  group('the back button closes an open drawer first', () {
    late GlobalKey<ScaffoldState> scaffold;
    setUp(() => scaffold = GlobalKey<ScaffoldState>());

    Widget withDrawer(Widget body) => Scaffold(
      key: scaffold,
      drawer: const Drawer(child: Text('drawer')),
      body: body,
    );

    Future<void> openDrawer(WidgetTester t) async {
      scaffold.currentState!.openDrawer();
      await t.pumpAndSettle();
      expect(find.text('drawer'), findsOneWidget);
    }

    testWidgets('then the page', (t) async {
      await pump(t, [
        BrookPage(name: '/a', page: () => withDrawer(const Text('a'))),
      ]);
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      await openDrawer(t);
      await systemBack(t);
      expect(find.text('drawer'), findsNothing);
      expect(stackNames(), ['/', '/a']);
      await systemBack(t);
      expect(stackNames(), ['/']);
    });

    testWidgets('before asking the PopScope', (t) async {
      final log = <String>[];
      await pump(t, [
        BrookPage(
          name: '/form',
          page: () => guarded('form', log, child: withDrawer(text('form'))),
        ),
      ]);
      Brook.toNamed('/form');
      await t.pumpAndSettle();
      await openDrawer(t);
      await systemBack(t);
      expect(find.text('drawer'), findsNothing);
      expect(log, isEmpty);
      await systemBack(t);
      expect(log, ['form false']);
      expect(stackNames(), ['/', '/form']);
    });

    testWidgets('of a shell, before the nested page', (t) async {
      await pump(t, [
        BrookPage(
          name: '/home',
          participatesInRootNavigator: true,
          page: () => withDrawer(const BrookRouterOutlet(parent: '/home')),
          children: [
            BrookPage(name: '/feed', page: () => text('feed')),
            BrookPage(name: '/edit', page: () => text('edit')),
          ],
        ),
      ], initialRoute: '/home/feed');
      Brook.toNamed('/home/edit');
      await t.pumpAndSettle();
      await openDrawer(t);
      await systemBack(t);
      expect(find.text('drawer'), findsNothing);
      expect(stackNames(), ['/home/feed', '/home/edit']);
      await systemBack(t);
      expect(stackNames(), ['/home/feed']);
    });

    testWidgets('of a nested page', (t) async {
      await pump(t, [
        BrookPage(
          name: '/home',
          participatesInRootNavigator: true,
          page: () => const BrookRouterOutlet(parent: '/home'),
          children: [
            BrookPage(name: '/feed', page: () => text('feed')),
            BrookPage(name: '/edit', page: () => withDrawer(text('edit'))),
          ],
        ),
      ], initialRoute: '/home/feed');
      Brook.toNamed('/home/edit');
      await t.pumpAndSettle();
      await openDrawer(t);
      await systemBack(t);
      expect(find.text('drawer'), findsNothing);
      expect(stackNames(), ['/home/feed', '/home/edit']);
    });
  });

  group('while a redirect is waiting', () {
    late Completer<String?> gate;
    // Called in the test: the gate must belong to its fake-async zone.
    List<BrookPage> slowPages() {
      gate = Completer<String?>();
      return [
        BrookPage(name: '/a', page: () => text('a')),
        BrookPage(name: '/b', page: () => text('b')),
        BrookPage(
          name: '/slow',
          page: () => text('slow'),
          redirect: (_) => gate.future,
        ),
      ];
    }

    testWidgets('back cancels that navigation, the next back pops', (t) async {
      await pump(t, slowPages());
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      final slow = Brook.toNamed('/slow');
      Brook.back();
      await expectCancelled(t, slow);
      expect(stackNames(), ['/', '/a']);
      Brook.back();
      expect(stackNames(), ['/']);

      // Its answer comes too late.
      gate.complete(null);
      await t.pumpAndSettle();
      expect(stackNames(), ['/']);
      expect(find.text('root'), findsOneWidget);
    });

    testWidgets('so does the back button, without asking the page', (t) async {
      final log = <String>[];
      await pump(t, [
        ...slowPages(),
        BrookPage(name: '/form', page: () => guarded('form', log)),
      ]);
      Brook.toNamed('/form');
      await t.pumpAndSettle();
      final slow = Brook.toNamed('/slow');
      await systemBack(t);
      await expectCancelled(t, slow);
      expect(stackNames(), ['/', '/form']);
      expect(log, isEmpty);
      await systemBack(t);
      expect(log, ['form false']);
    });

    testWidgets('back cancels the newest one; the others go on', (t) async {
      await pump(t, slowPages());
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      Brook.toNamed('/slow');
      final b = Brook.toNamed('/b');
      Brook.back();
      await expectCancelled(t, b);
      gate.complete(null);
      await t.pumpAndSettle();
      expect(stackNames(), ['/', '/a', '/slow']);
    });

    testWidgets('offAllNamed does not wait for it', (t) async {
      await pump(t, slowPages());
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      final slow = Brook.toNamed('/slow');
      final next = Brook.toNamed('/b');
      Brook.offAllNamed('/');
      await expectCancelled(t, slow);
      await expectCancelled(t, next);
      await t.pumpAndSettle();
      expect(stackNames(), ['/']);

      // Navigation works as usual, and a late failure is only reported.
      Brook.toNamed('/b');
      expect(stackNames(), ['/', '/b']);
      gate.completeError(StateError('offline'));
      await t.pumpAndSettle();
      expect(t.takeException(), isStateError);
      expect(stackNames(), ['/', '/b']);
    });

    testWidgets('a redirect may itself leave with offAllNamed', (t) async {
      await pump(t, [
        BrookPage(name: '/login', page: () => text('login')),
        BrookPage(
          name: '/private',
          page: () => text('private'),
          redirect: (_) {
            Brook.offAllNamed('/login');
            return null;
          },
        ),
      ]);
      final private = Brook.toNamed('/private');
      await t.pumpAndSettle();
      await expectCancelled(t, private);
      expect(stackNames(), ['/login']);
    });
  });
}
