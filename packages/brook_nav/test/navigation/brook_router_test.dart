import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:material_ui/material_ui.dart';

List<BrookPage> _pages() => [
  BrookPage(name: '/', page: () => const Text('root')),
  BrookPage(name: '/Home', page: () => const Text('home')),
  BrookPage(name: '/Landing', page: () => const Text('landing')),
];

final _unknown = BrookPage(
  name: '/NotFound',
  page: () => const Text('unknown'),
);

void main() {
  tearDown(Brook.reset);

  group('route matching', () {
    test('only a route for the whole path matches', () {
      final d = BrookDelegate(
        pages: _pages(),
        notFoundRoute: _unknown,
      ).routeTable;
      expect(d.match('/Home').page?.name, '/Home');
      expect(d.match('/Home/').page?.name, '/Home');
      expect(d.match('/Home?tab=2').page?.name, '/Home');
      expect(d.match('/').page?.name, '/');
      expect(
        d.match('/nope').page,
        isNull,
        reason: 'used to match its parent "/"',
      );
      expect(
        d.match('/Home/x').page,
        isNull,
        reason: 'used to match its parent "/Home"',
      );
    });

    test('path parameters still match', () {
      final d = BrookDelegate(
        pages: [
          BrookPage(name: '/', page: () => const SizedBox()),
          BrookPage(name: '/item/:id', page: () => const SizedBox()),
        ],
      );
      final m = d.routeTable.match('/item/42');
      expect(m.page?.name, '/item/42');
      expect(m.page?.parameters?['id'], '42');
    });

    testWidgets('an unknown address opens the unknown route', (tester) async {
      await tester.pumpWidget(
        BrookApp.router(getPages: _pages(), unknownRoute: _unknown),
      );
      await tester.pumpAndSettle();
      Brook.toNamed('/nope');
      await tester.pumpAndSettle();
      expect(find.text('unknown'), findsOneWidget);
    });
  });

  group('initialRoute', () {
    testWidgets('an explicit initialRoute wins over a registered "/"', (
      tester,
    ) async {
      await tester.pumpWidget(
        BrookApp.router(getPages: _pages(), initialRoute: '/Landing'),
      );
      await tester.pumpAndSettle();
      expect(find.text('landing'), findsOneWidget);
    });

    testWidgets('without one, "/" opens its own page', (tester) async {
      await tester.pumpWidget(BrookApp.router(getPages: _pages()));
      await tester.pumpAndSettle();
      expect(find.text('root'), findsOneWidget);
    });

    test('parser: redirect only when asked or when "/" is no page', () {
      final redirect = BrookInformationParser(
        initialRoute: '/Landing',
        redirectRootToInitialRoute: true,
      );
      final plain = BrookInformationParser(initialRoute: '/Landing');
      expect(redirect.redirectRootToInitialRoute, isTrue);
      expect(plain.redirectRootToInitialRoute, isFalse);
    });
  });

  group('routing state', () {
    testWidgets('an app-provided delegate keeps Brook.routing current, with '
        'no observer', (tester) async {
      final delegate = BrookDelegate(pages: _pages());
      await tester.pumpWidget(
        BrookApp.router(getPages: _pages(), routerDelegate: delegate),
      );
      await tester.pumpAndSettle();

      Brook.dialog(const Text('dialog'));
      await tester.pumpAndSettle();
      expect(Brook.isDialogOpen, isTrue);
      expect(Brook.routing.isDialog, isTrue);
      Brook.back();
      await tester.pumpAndSettle();
      expect(Brook.isDialogOpen, isFalse);
      Brook.toNamed('/Home');
      await tester.pumpAndSettle();
      expect(Brook.currentRoute, '/Home');
      expect(Brook.routing.previous, '/');
    });

    testWidgets('routingCallback hears pages and overlays', (tester) async {
      final seen = <String>[];
      await tester.pumpWidget(
        BrookApp.router(
          getPages: _pages(),
          routingCallback: (r) =>
              seen.add('${r!.current}${r.isDialog == true ? '+dialog' : ''}'),
        ),
      );
      await tester.pumpAndSettle();
      Brook.toNamed('/Home');
      await tester.pumpAndSettle();
      Brook.dialog(const Text('d'));
      await tester.pumpAndSettle();
      expect(seen, containsAllInOrder(['/Home', '/Home+dialog']));
    });
  });

  group('navigation fixes', () {
    testWidgets('path parameters win over query parameters', (tester) async {
      await tester.pumpWidget(
        BrookApp.router(
          getPages: [
            ..._pages(),
            BrookPage(name: '/item/:id', page: () => const Text('item')),
          ],
        ),
      );
      await tester.pumpAndSettle();
      Brook.toNamed('/item/42?id=7&tab=2');
      await tester.pumpAndSettle();
      expect(find.text('item'), findsOneWidget);
      expect(Brook.parameters['id'], '42');
      expect(Brook.parameters['tab'], '2');
    });

    testWidgets(
      'showOverlay removes its overlay when the task throws an Error',
      (tester) async {
        await tester.pumpWidget(BrookApp.router(getPages: _pages()));
        await tester.pumpAndSettle();
        Object? caught;
        Brook.showOverlay<void>(
          asyncFunction: () async {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            throw StateError('boom');
          },
          loadingWidget: const Text('loading'),
        ).catchError((Object e) => caught = e);
        await tester.pump();
        expect(find.text('loading'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 20));
        await tester.pump();
        expect(caught, isA<StateError>());
        expect(find.text('loading'), findsNothing);
      },
    );

    testWidgets('page transitions still run (curve via CurveTween)', (
      tester,
    ) async {
      await tester.pumpWidget(
        BrookApp.router(
          getPages: [
            ..._pages(),
            BrookPage(
              name: '/zoom',
              page: () => const Text('zoom'),
              transition: Transition.zoom,
              curve: Curves.easeOut,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      Brook.toNamed('/zoom');
      await tester.pump(); // push (async)
      await tester.pump(); // first transition frame
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('zoom'), findsOneWidget, reason: 'mid-transition');
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      Brook.back();
      await tester.pumpAndSettle();
      expect(find.text('zoom'), findsNothing);
    });
  });
}
