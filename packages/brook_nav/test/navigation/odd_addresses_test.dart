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
  BrookRedirect? redirect,
}) async {
  await t.pumpWidget(
    BrookApp.router(
      initialRoute: initialRoute,
      redirect: redirect,
      unknownRoute: BrookPage(name: '/404', page: () => text('not found')),
      getPages: [
        BrookPage(name: '/', page: () => text('root')),
        ...pages,
      ],
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  tearDown(Brook.reset);

  group('an address that cannot be decoded opens the unknown page', () {
    List<BrookPage> pages() => [
      BrookPage(name: '/p', page: () => text('p')),
      BrookPage(name: '/p/:id', page: () => text('p id')),
    ];

    for (final bad in ['/p?x=%FF', '/p/%FF', '/%C3', 'http://[bad']) {
      testWidgets(bad, (t) async {
        await pump(t, pages());
        Brook.toNamed(bad);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(find.text('not found'), findsOneWidget);
        Brook.back();
        await t.pumpAndSettle();
        expect(stackNames(), ['/']);
      });
    }

    testWidgets('from the platform, and as the first address', (t) async {
      await pump(t, pages(), initialRoute: '/p?x=%FF');
      expect(t.takeException(), isNull);
      expect(find.text('not found'), findsOneWidget);
      await Brook.rootController.rootDelegate.setNewRoutePath(
        Uri.parse('/p/%FF'),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('not found'), findsOneWidget);
    });

    testWidgets('with parameters added', (t) async {
      await pump(t, pages());
      Brook.toNamed('/p?x=%FF', parameters: {'q': '1'});
      await t.pumpAndSettle();
      expect(find.text('not found'), findsOneWidget);
    });

    testWidgets('unless a redirect sends it elsewhere', (t) async {
      await pump(t, pages(), redirect: (r) => r.isUnknown ? '/p' : null);
      Brook.toNamed('/p?x=%FF');
      await t.pumpAndSettle();
      expect(find.text('p'), findsOneWidget);
    });

    testWidgets('a well-formed one still decodes', (t) async {
      await pump(t, pages());
      Brook.toNamed('/p/caf%C3%A9?x=50%25');
      await t.pumpAndSettle();
      expect(find.text('p id'), findsOneWidget);
      expect(Brook.parameters, {'id': 'café', 'x': '50%'});
    });
  });

  group('going up a level keeps the parameters:', () {
    for (final id in ['a?b', 'x/y', '50%', 'a#b', '%41', 'سلام دنیا']) {
      final address = '/user/${Uri.encodeComponent(id)}';

      testWidgets('PopMode.page with "$id"', (t) async {
        await pump(t, [
          BrookPage(
            name: '/user/:id',
            page: () => text('user'),
            children: [BrookPage(name: '/edit', page: () => text('edit'))],
          ),
        ]);
        final delegate = Brook.rootController.rootDelegate;
        Brook.offAllNamed('$address/edit');
        await t.pumpAndSettle();
        await delegate.popRoute(popMode: PopMode.page);
        await t.pumpAndSettle();
        expect(find.text('user'), findsOneWidget);
        expect(Brook.parameters, {'id': id});

        // The parent already below is gone back to, not opened again.
        Brook.offAllNamed('/');
        Brook.toNamed(address);
        Brook.toNamed('$address/edit');
        await t.pumpAndSettle();
        await delegate.popRoute(popMode: PopMode.page);
        await t.pumpAndSettle();
        expect(delegate.stack.length, 2);
        expect(Brook.parameters, {'id': id});
      });

      testWidgets('a pop inside an outlet with "$id"', (t) async {
        await pump(t, [
          BrookPage(
            name: '/user/:id',
            participatesInRootNavigator: true,
            page: () => const BrookRouterOutlet(parent: '/user/:id'),
            children: [
              BrookPage(
                name: '/posts',
                page: () => text('posts'),
                children: [BrookPage(name: '/new', page: () => text('new'))],
              ),
            ],
          ),
        ]);
        Brook.offAllNamed('$address/posts/new');
        await t.pumpAndSettle();
        Navigator.pop(t.element(find.text('new')));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(find.text('posts'), findsOneWidget);
        expect(Brook.parameters, {'id': id});
      });
    }

    testWidgets('a shell keeps its state', (t) async {
      var built = 0;
      await pump(t, [
        BrookPage(
          name: '/user/:id',
          participatesInRootNavigator: true,
          page: () => _Shell(onInit: () => built++),
          children: [BrookPage(name: '/edit', page: () => text('edit'))],
        ),
      ]);
      Brook.offAllNamed('/user/a%20b/edit');
      await t.pumpAndSettle();
      await Brook.rootController.rootDelegate.popRoute(popMode: PopMode.page);
      await t.pumpAndSettle();
      expect(find.text('edit'), findsNothing);
      expect(built, 1);
    });
  });
}

class _Shell extends StatefulWidget {
  const _Shell({required this.onInit});
  final VoidCallback onInit;

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: BrookRouterOutlet(parent: '/user/:id'));
}
