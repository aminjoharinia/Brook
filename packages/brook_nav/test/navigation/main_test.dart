import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

import 'utils/wrapper.dart';

void main() {
  testWidgets("Brook.to navigates to provided route", (tester) async {
    await tester.pumpWidget(Wrapper(child: Container()));

    Brook.to(() => const FirstScreen());

    await tester.pumpAndSettle();

    expect(find.byType(FirstScreen), findsOneWidget);
  });

  testWidgets("Brook.toNamed navigates to provided named route", (
    tester,
  ) async {
    await tester.pumpWidget(
      BrookApp(
        initialRoute: '/first',
        getPages: [
          BrookPage(page: () => const FirstScreen(), name: '/first'),
          BrookPage(page: () => const SecondScreen(), name: '/second'),
          BrookPage(page: () => const ThirdScreen(), name: '/third'),
        ],
      ),
    );

    Brook.toNamed('/second');

    await tester.pumpAndSettle();

    expect(find.byType(SecondScreen), findsOneWidget);
  });

  testWidgets("unknowroute", (tester) async {
    await tester.pumpWidget(
      BrookApp(
        initialRoute: '/first',
        unknownRoute: BrookPage(name: '/404', page: () => const Scaffold()),
        getPages: [
          BrookPage(page: () => const FirstScreen(), name: '/first'),
          BrookPage(page: () => const SecondScreen(), name: '/second'),
          BrookPage(page: () => const ThirdScreen(), name: '/third'),
        ],
      ),
    );

    Brook.toNamed('/secondd');

    await tester.pumpAndSettle();

    // The not-found page keeps the address that was asked for.
    expect(
      Brook.rootController.rootDelegate.currentConfiguration?.path,
      '/secondd',
    );
    expect(Brook.currentRoute, '/secondd');
  });

  testWidgets("Brook.off navigates to provided route", (tester) async {
    await tester.pumpWidget(const Wrapper(child: FirstScreen()));
    // await tester.pump();

    Brook.off(() => const SecondScreen());

    await tester.pumpAndSettle();

    expect(find.byType(SecondScreen), findsOneWidget);
  });

  testWidgets("Brook.off removes current route", (tester) async {
    await tester.pumpWidget(const Wrapper(child: FirstScreen()));
    await tester.pump();

    Brook.off(() => const SecondScreen());
    Brook.back();

    await tester.pumpAndSettle();

    expect(find.byType(FirstScreen), findsNothing);
  });

  testWidgets("Brook.offNamed navigates to provided named route", (
    tester,
  ) async {
    await tester.pumpWidget(
      BrookApp(
        initialRoute: '/first',
        getPages: [
          BrookPage(name: '/first', page: () => const FirstScreen()),
          BrookPage(name: '/second', page: () => const SecondScreen()),
          BrookPage(name: '/third', page: () => const ThirdScreen()),
        ],
      ),
    );

    await tester.pump();

    Brook.offNamed('/second');

    await tester.pumpAndSettle();

    expect(find.byType(SecondScreen), findsOneWidget);
  });

  testWidgets("Brook.offNamed removes current route", (tester) async {
    await tester.pumpWidget(
      BrookApp(
        initialRoute: '/first',
        getPages: [
          BrookPage(name: '/first', page: () => const FirstScreen()),
          BrookPage(name: '/second', page: () => const SecondScreen()),
          BrookPage(name: '/third', page: () => const ThirdScreen()),
        ],
      ),
    );

    await tester.pump();

    Brook.offNamed('/second');
    await tester.pumpAndSettle();
    Brook.back();

    await tester.pumpAndSettle();

    expect(find.byType(FirstScreen), findsNothing);
  });

  testWidgets("Brook.offNamed removes only current route", (tester) async {
    await tester.pumpWidget(
      BrookApp(
        initialRoute: '/first',
        getPages: [
          BrookPage(name: '/first', page: () => const FirstScreen()),
          BrookPage(name: '/second', page: () => const SecondScreen()),
          BrookPage(name: '/third', page: () => const ThirdScreen()),
        ],
      ),
    );

    // await tester.pump();

    Brook.toNamed('/second');
    await tester.pumpAndSettle();
    Brook.offNamed('/third');
    await tester.pumpAndSettle();
    Brook.back();
    await tester.pumpAndSettle();

    expect(find.byType(FirstScreen), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets("Brook.offAll navigates to provided route", (tester) async {
    await tester.pumpWidget(const Wrapper(child: FirstScreen()));
    await tester.pump();

    Brook.offAll(() => const SecondScreen());

    await tester.pumpAndSettle();

    expect(find.byType(SecondScreen), findsOneWidget);
  });

  testWidgets("Brook.offAll removes all previous routes", (tester) async {
    await tester.pumpWidget(const Wrapper(child: FirstScreen()));
    await tester.pump();

    Brook.to(() => const SecondScreen());
    await tester.pumpAndSettle();
    Brook.offAll(() => const ThirdScreen());
    await tester.pumpAndSettle();
    Brook.back();
    await tester.pumpAndSettle();

    expect(find.byType(SecondScreen), findsNothing);

    Brook.back();

    await tester.pumpAndSettle();

    expect(find.byType(FirstScreen), findsNothing);
  });

  testWidgets("Brook.offAllNamed navigates to provided named route", (
    tester,
  ) async {
    await tester.pumpWidget(
      WrapperNamed(
        initialRoute: '/first',
        namedRoutes: [
          BrookPage(page: () => const FirstScreen(), name: '/first'),
          BrookPage(page: () => const SecondScreen(), name: '/second'),
          BrookPage(page: () => const ThirdScreen(), name: '/third'),
        ],
      ),
    );

    await tester.pump();

    Brook.toNamed('/second');

    await tester.pumpAndSettle();

    expect(find.byType(SecondScreen), findsOneWidget);
  });

  testWidgets("Brook.offAllNamed removes all previous routes", (tester) async {
    await tester.pumpWidget(
      WrapperNamed(
        initialRoute: '/first',
        namedRoutes: [
          BrookPage(page: () => const FirstScreen(), name: '/first'),
          BrookPage(page: () => const SecondScreen(), name: '/second'),
          BrookPage(page: () => const ThirdScreen(), name: '/third'),
        ],
      ),
    );

    await tester.pump();

    Brook.toNamed('/second');
    await tester.pumpAndSettle();
    Brook.offAllNamed('/third');
    await tester.pumpAndSettle();
    Brook.back();
    await tester.pumpAndSettle();

    expect(find.byType(SecondScreen), findsNothing);

    Brook.back();

    await tester.pumpAndSettle();

    expect(find.byType(FirstScreen), findsNothing);
  });

  testWidgets("Brook.offAndToNamed navigates to provided route", (
    tester,
  ) async {
    await tester.pumpWidget(
      WrapperNamed(
        initialRoute: '/first',
        namedRoutes: [
          BrookPage(page: () => const FirstScreen(), name: '/first'),
          BrookPage(page: () => const SecondScreen(), name: '/second'),
          BrookPage(page: () => const ThirdScreen(), name: '/third'),
        ],
      ),
    );

    Brook.offAndToNamed('/second');

    await tester.pumpAndSettle();

    expect(find.byType(SecondScreen), findsOneWidget);
  });

  testWidgets("Brook.offAndToNamed removes previous route", (tester) async {
    await tester.pumpWidget(
      WrapperNamed(
        initialRoute: '/first',
        namedRoutes: [
          BrookPage(page: () => const FirstScreen(), name: '/first'),
          BrookPage(page: () => const SecondScreen(), name: '/second'),
          BrookPage(page: () => const ThirdScreen(), name: '/third'),
        ],
      ),
    );

    Brook.offAndToNamed('/second');

    await tester.pumpAndSettle();
    Brook.back();

    await tester.pumpAndSettle();

    expect(find.byType(FirstScreen), findsNothing);
  });

  testWidgets("Brook.offUntil navigates to provided route", (tester) async {
    await tester.pumpWidget(Wrapper(child: Container()));

    Brook.to(() => const FirstScreen());

    await tester.pumpAndSettle();

    Brook.offUntil(
      () => const ThirdScreen(),
      (route) => route.name == '/FirstScreen',
    );

    await tester.pumpAndSettle();

    expect(find.byType(ThirdScreen), findsOneWidget);
  });

  testWidgets("Brook.until removes each route that meet the predicate", (
    tester,
  ) async {
    await tester.pumpWidget(
      WrapperNamed(
        initialRoute: '/first',
        namedRoutes: [
          BrookPage(page: () => const FirstScreen(), name: '/first'),
          BrookPage(page: () => const SecondScreen(), name: '/second'),
          BrookPage(page: () => const ThirdScreen(), name: '/third'),
        ],
      ),
    );

    Brook.toNamed('/second');
    await tester.pumpAndSettle();

    Brook.toNamed('/third');
    await tester.pumpAndSettle();

    Brook.until((route) => route.name == '/first');

    await tester.pumpAndSettle();

    expect(find.byType(FirstScreen), findsOneWidget);
    expect(find.byType(SecondScreen), findsNothing);
    expect(find.byType(ThirdScreen), findsNothing);
  });

  testWidgets(
    "Get.offUntil removes previous routes if they don't match predicate",
    (tester) async {
      await tester.pumpWidget(Wrapper(child: Container()));

      Brook.to(() => const FirstScreen());
      await tester.pumpAndSettle();
      Brook.to(() => const SecondScreen());
      await tester.pumpAndSettle();
      Brook.offUntil(
        () => const ThirdScreen(),
        (route) => route.name == '/FirstScreen',
      );
      await tester.pumpAndSettle();
      Brook.back();

      await tester.pumpAndSettle();

      expect(find.byType(SecondScreen), findsNothing);
    },
  );

  testWidgets(
    "Brook.offUntil leaves previous routes that match provided predicate",
    (tester) async {
      await tester.pumpWidget(Wrapper(child: Container()));

      Brook.to(() => const FirstScreen());
      await tester.pumpAndSettle();
      Brook.to(() => const SecondScreen());
      await tester.pumpAndSettle();
      Brook.offUntil(
        () => const ThirdScreen(),
        (route) => route.name == '/FirstScreen',
      );
      await tester.pumpAndSettle();
      Brook.back();

      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
    },
  );

  group('Brook.offNamedUntil Tests', () {
    testWidgets("Navigates to provided route", (tester) async {
      await tester.pumpWidget(
        WrapperNamed(
          initialRoute: '/first',
          namedRoutes: [
            BrookPage(page: () => const FirstScreen(), name: '/first'),
            BrookPage(page: () => const SecondScreen(), name: '/second'),
            BrookPage(page: () => const ThirdScreen(), name: '/third'),
          ],
        ),
      );

      Brook.offNamedUntil('/second', (route) => route.name == '/first');
      await tester.pumpAndSettle();

      expect(find.byType(SecondScreen), findsOneWidget);
      expect(Brook.currentRoute, '/second');
    });

    testWidgets("Removes routes that don't match predicate", (tester) async {
      await tester.pumpWidget(
        WrapperNamed(
          initialRoute: '/first',
          namedRoutes: [
            BrookPage(page: () => const FirstScreen(), name: '/first'),
            BrookPage(page: () => const SecondScreen(), name: '/second'),
            BrookPage(page: () => const ThirdScreen(), name: '/third'),
          ],
        ),
      );

      Brook.toNamed('/second');
      await tester.pumpAndSettle();
      Brook.offNamedUntil('/third', (route) => route.name == '/first');
      await tester.pumpAndSettle();

      expect(find.byType(ThirdScreen), findsOneWidget);
      expect(Brook.currentRoute, '/third');
      expect(Brook.previousRoute, '/first');
    });

    testWidgets("Keeps routes that match predicate", (tester) async {
      await tester.pumpWidget(
        WrapperNamed(
          initialRoute: '/first',
          namedRoutes: [
            BrookPage(page: () => const FirstScreen(), name: '/first'),
            BrookPage(page: () => const SecondScreen(), name: '/second'),
            BrookPage(page: () => const ThirdScreen(), name: '/third'),
          ],
        ),
      );

      Brook.toNamed('/second');
      await tester.pumpAndSettle();
      Brook.offNamedUntil('/third', (route) => route.name == '/first');
      await tester.pumpAndSettle();
      Brook.back();
      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
      expect(Brook.currentRoute, '/first');
    });

    testWidgets("Handles predicate that never returns true", (tester) async {
      await tester.pumpWidget(
        WrapperNamed(
          initialRoute: '/first',
          namedRoutes: [
            BrookPage(page: () => const FirstScreen(), name: '/first'),
            BrookPage(page: () => const SecondScreen(), name: '/second'),
            BrookPage(page: () => const ThirdScreen(), name: '/third'),
            BrookPage(page: () => const FourthScreen(), name: '/fourth'),
          ],
        ),
      );

      Brook.toNamed('/second');
      await tester.pumpAndSettle();

      Brook.toNamed('/third');
      await tester.pumpAndSettle();

      Brook.offNamedUntil('/fourth', (route) => false);
      await tester.pumpAndSettle();

      expect(find.byType(FourthScreen), findsOneWidget);
      expect(Brook.currentRoute, '/fourth');
      expect(Brook.previousRoute, '/first');
    });

    testWidgets("Handles complex navigation scenario", (tester) async {
      await tester.pumpWidget(
        WrapperNamed(
          initialRoute: '/first',
          namedRoutes: [
            BrookPage(page: () => const FirstScreen(), name: '/first'),
            BrookPage(page: () => const SecondScreen(), name: '/second'),
            BrookPage(page: () => const ThirdScreen(), name: '/third'),
            BrookPage(page: () => const FourthScreen(), name: '/fourth'),
          ],
        ),
      );

      Brook.toNamed('/second');
      await tester.pumpAndSettle();
      Brook.toNamed('/third');
      await tester.pumpAndSettle();
      Brook.offNamedUntil('/fourth', (route) => route.name == '/first');
      await tester.pumpAndSettle();

      expect(find.byType(FourthScreen), findsOneWidget);
      expect(Brook.currentRoute, '/fourth');
      expect(Brook.previousRoute, '/first');

      Brook.back();
      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
      expect(Brook.currentRoute, '/first');
    });
  });

  testWidgets("Brook.offNamedUntil navigates to provided route", (
    tester,
  ) async {
    await tester.pumpWidget(
      WrapperNamed(
        initialRoute: '/first',
        namedRoutes: [
          BrookPage(page: () => const FirstScreen(), name: '/first'),
          BrookPage(page: () => const SecondScreen(), name: '/second'),
          BrookPage(page: () => const ThirdScreen(), name: '/third'),
        ],
      ),
    );

    Brook.offNamedUntil('/second', (route) => route.name == '/first');

    await tester.pumpAndSettle();

    expect(find.byType(SecondScreen), findsOneWidget);
  });

  testWidgets(
    "Get.offNamedUntil removes previous routes if they don't match predicate",
    (tester) async {
      await tester.pumpWidget(
        WrapperNamed(
          initialRoute: '/first',
          namedRoutes: [
            BrookPage(page: () => const FirstScreen(), name: '/first'),
            BrookPage(page: () => const SecondScreen(), name: '/second'),
            BrookPage(page: () => const ThirdScreen(), name: '/third'),
          ],
        ),
      );

      Brook.toNamed('/second');
      await tester.pumpAndSettle();
      Brook.offNamedUntil('/third', (route) => route.name == '/first');

      await tester.pumpAndSettle();

      expect(find.byType(SecondScreen), findsNothing);
    },
  );

  testWidgets(
    "Brook.offNamedUntil leaves previous routes that match provided predicate",
    (tester) async {
      await tester.pumpWidget(
        WrapperNamed(
          initialRoute: '/first',
          namedRoutes: [
            BrookPage(page: () => const FirstScreen(), name: '/first'),
            BrookPage(page: () => const SecondScreen(), name: '/second'),
            BrookPage(page: () => const ThirdScreen(), name: '/third'),
          ],
        ),
      );

      Brook.toNamed('/second');
      await tester.pumpAndSettle();
      Brook.offNamedUntil('/third', (route) => route.name == '/first');
      await tester.pumpAndSettle();
      Brook.back();

      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
    },
  );

  testWidgets("Brook.back navigates back", (tester) async {
    await tester.pumpWidget(
      Wrapper(defaultTransition: Transition.circularReveal, child: Container()),
    );

    // await tester.pump();

    Brook.to(() => const FirstScreen());
    await tester.pumpAndSettle();

    Brook.to(() => const SecondScreen());
    await tester.pumpAndSettle();
    Brook.back();

    await tester.pumpAndSettle();

    expect(find.byType(FirstScreen), findsOneWidget);
  });

  testWidgets(
    "closeAllOverlays then back pops both snackbar and current route",
    (tester) async {
      await tester.pumpWidget(
        Wrapper(
          defaultTransition: Transition.circularReveal,
          child: Container(),
        ),
      );

      // await tester.pump();

      Brook.to(() => const FirstScreen());
      await tester.pumpAndSettle();
      Brook.to(() => const SecondScreen());
      await tester.pumpAndSettle();
      Brook.snackbar('title', "message");
      await tester.pumpAndSettle();
      Brook.closeAllOverlays();
      await tester.pumpAndSettle();
      Brook.back();

      await tester.pumpAndSettle();

      expect(Brook.isSnackbarOpen, false);

      expect(find.byType(FirstScreen), findsOneWidget);
    },
  );

  testWidgets("Brook.until", (tester) async {
    await tester.pumpWidget(
      WrapperNamed(
        initialRoute: '/first',
        namedRoutes: [
          BrookPage(page: () => const FirstScreen(), name: '/first'),
          BrookPage(page: () => const SecondScreen(), name: '/second'),
          BrookPage(page: () => const ThirdScreen(), name: '/third'),
        ],
      ),
    );

    await tester.pump();

    Brook.toNamed('/second');
    await tester.pumpAndSettle();
    Brook.toNamed('/third');
    await tester.pumpAndSettle();
    Brook.until((route) => route.name == '/first');
    await tester.pumpAndSettle();

    expect(find.byType(FirstScreen), findsOneWidget);
  });

  group("Brook.defaultTransition smoke test", () {
    testWidgets("fadeIn", (tester) async {
      await tester.pumpWidget(
        Wrapper(defaultTransition: Transition.fadeIn, child: Container()),
      );

      Brook.to(() => const FirstScreen());

      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
    });

    testWidgets("downToUp", (tester) async {
      await tester.pumpWidget(
        Wrapper(defaultTransition: Transition.downToUp, child: Container()),
      );

      Brook.to(() => const FirstScreen());

      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
    });

    testWidgets("fade", (tester) async {
      await tester.pumpWidget(
        Wrapper(defaultTransition: Transition.fade, child: Container()),
      );

      Brook.to(() => const FirstScreen());

      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
    });

    testWidgets("leftToRight", (tester) async {
      await tester.pumpWidget(
        Wrapper(defaultTransition: Transition.leftToRight, child: Container()),
      );

      Brook.to(() => const FirstScreen());

      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
    });

    testWidgets("leftToRightWithFade", (tester) async {
      await tester.pumpWidget(
        Wrapper(
          defaultTransition: Transition.leftToRightWithFade,
          child: Container(),
        ),
      );

      Brook.to(() => const FirstScreen());

      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
    });

    testWidgets("leftToRightWithFade", (tester) async {
      await tester.pumpWidget(
        Wrapper(defaultTransition: Transition.rightToLeft, child: Container()),
      );

      Brook.to(() => const FirstScreen());

      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
    });

    testWidgets("defaultTransition", (tester) async {
      await tester.pumpWidget(
        Wrapper(defaultTransition: Transition.rightToLeft, child: Container()),
      );

      Brook.to(() => const FirstScreen());

      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
    });

    testWidgets("rightToLeftWithFade", (tester) async {
      await tester.pumpWidget(
        Wrapper(
          defaultTransition: Transition.rightToLeftWithFade,
          child: Container(),
        ),
      );

      Brook.to(() => const FirstScreen());

      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
    });

    testWidgets("cupertino", (tester) async {
      await tester.pumpWidget(
        Wrapper(defaultTransition: Transition.cupertino, child: Container()),
      );

      Brook.to(() => const FirstScreen());

      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
    });

    testWidgets("size", (tester) async {
      await tester.pumpWidget(
        Wrapper(defaultTransition: Transition.size, child: Container()),
      );

      Brook.to(() => const FirstScreen());

      await tester.pumpAndSettle();

      expect(find.byType(FirstScreen), findsOneWidget);
    });
  });
}

class Home extends StatelessWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context) {
    // ignore: avoid_unnecessary_containers
    return Container(child: const Text('Home'));
  }
}

class FirstScreen extends StatelessWidget {
  const FirstScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // ignore: avoid_unnecessary_containers
    return Container(child: const Text('FirstScreen'));
  }
}

class SecondScreen extends StatelessWidget {
  const SecondScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Container();
  }
}

class ThirdScreen extends StatelessWidget {
  const ThirdScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Container();
  }
}

class FourthScreen extends StatelessWidget {
  const FourthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Container();
  }
}
