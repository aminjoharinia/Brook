// IndexedRouteBuilder: the index of the most specific route the address is in.
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(Brook.reset);

  const cases = [
    ('/settings', ['/', '/settings'], 1),
    ('/', ['/', '/settings'], 0),
    ('/other', ['/settings', '/'], 1),
    ('/homework', ['/home', '/x', '/homework'], 2),
    ('/homework', ['/x', '/home'], 0), // in none of them
    ('/home/a/b', ['/', '/home', '/home/a'], 2),
    ('/home?q=1', ['/', '/home/'], 1),
    ('/home?tab=b&q=1', ['/home?tab=a', '/home?tab=b'], 1),
  ];
  for (final (address, routes, index) in cases) {
    testWidgets('$address in $routes is $index', (t) async {
      int? got;
      await t.pumpWidget(
        BrookApp.router(
          initialRoute: address,
          getPages: [
            BrookPage(
              name: '/*',
              page: () => IndexedRouteBuilder(
                routes: routes,
                builder: (_, _, i) {
                  got = i;
                  return const SizedBox();
                },
              ),
            ),
            BrookPage(
              name: '/',
              page: () => IndexedRouteBuilder(
                routes: routes,
                builder: (_, _, i) {
                  got = i;
                  return const SizedBox();
                },
              ),
            ),
          ],
        ),
      );
      await t.pumpAndSettle();
      expect(got, index);
    });
  }
}
