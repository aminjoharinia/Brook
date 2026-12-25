// Page transitions once they are over, and what a page route knows about
// the one under it.
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(Brook.reset);

  testWidgets('circularReveal shows the whole page on a large window', (
    t,
  ) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var taps = 0;
    await t.pumpWidget(
      BrookApp.router(
        getPages: [
          BrookPage(
            name: '/',
            page: () => const Scaffold(body: Text('home')),
          ),
          BrookPage(
            name: '/a',
            transition: Transition.circularReveal,
            page: () => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const Scaffold(body: Text('a')),
            ),
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    for (final corner in const [
      Offset(0, 0),
      Offset(1919, 0),
      Offset(0, 1079),
      Offset(1919, 1079),
    ]) {
      await t.tapAt(corner);
    }
    expect(taps, 4);
  });

  testWidgets('previousTitle is the title of the page under it', (t) async {
    BrookPage page(String name, String title) => BrookPage(
      name: name,
      title: title,
      page: () => Scaffold(body: Text(title)),
    );
    await t.pumpWidget(
      BrookApp.router(
        getPages: [page('/', 'Home'), page('/a', 'A'), page('/b', 'B')],
      ),
    );
    await t.pumpAndSettle();
    BrookPageRoute<dynamic> routeOf(String title) =>
        ModalRoute.of(t.element(find.text(title)))! as BrookPageRoute;
    expect(routeOf('Home').previousTitle.value, isNull);
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    expect(routeOf('A').previousTitle.value, 'Home');
    Brook.toNamed('/b');
    await t.pumpAndSettle();
    expect(routeOf('B').previousTitle.value, 'A');
  });
}
