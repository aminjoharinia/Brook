// Page transitions once they are over, and what a page route knows about
// the one under it.
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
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

  group("the theme's own page transition", () {
    ThemeData theme(PageTransitionsBuilder builder) => ThemeData(
      platform: TargetPlatform.iOS,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {TargetPlatform.iOS: builder},
      ),
    );
    const fade = FadeUpwardsPageTransitionsBuilder();
    const cupertino = CupertinoPageTransitionsBuilder();
    const home = Scaffold(body: Text('home'));

    testWidgets('is the default one on iOS', (t) async {
      await t.pumpWidget(BrookApp(theme: theme(fade), home: home));
      expect(Brook.defaultTransition, Transition.fade);
      Brook.changeTheme(theme(cupertino));
      expect(Brook.defaultTransition, Transition.cupertino);
      await t.pumpAndSettle();
    });

    testWidgets('is used as it is when Brook has no such one', (t) async {
      await t.pumpWidget(BrookApp(theme: theme(const _Marked()), home: home));
      await t.pumpAndSettle();
      expect(Brook.defaultTransition, isNull);
      Brook.to(() => const Scaffold(body: Text('a')));
      await t.pumpAndSettle();
      expect(
        find.ancestor(of: find.text('a'), matching: find.byKey(_Marked.key)),
        findsOneWidget,
      );
    });

    testWidgets('comes from the dark theme in dark mode', (t) async {
      await t.pumpWidget(
        BrookApp(
          theme: theme(cupertino),
          darkTheme: theme(fade),
          themeMode: ThemeMode.dark,
          home: home,
        ),
      );
      expect(Brook.defaultTransition, Transition.fade);
      Brook.changeThemeMode(ThemeMode.light);
      expect(Brook.defaultTransition, Transition.cupertino);
      await t.pumpAndSettle();
    });

    testWidgets("gives way to the app's defaultTransition", (t) async {
      await t.pumpWidget(
        BrookApp(
          theme: theme(fade),
          defaultTransition: Transition.zoom,
          home: home,
        ),
      );
      expect(Brook.defaultTransition, Transition.zoom);
      await t.pumpAndSettle();
    });
  });
}

class _Marked extends PageTransitionsBuilder {
  const _Marked();

  static const key = Key('marked');

  @override
  Widget buildTransitions<T>(
    PageRoute<T>? route,
    BuildContext? context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => KeyedSubtree(key: key, child: child);
}
