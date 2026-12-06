import 'package:flutter/widgets.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluxy_core/fluxy_core.dart';
import 'package:fluxy_i18n/fluxy_i18n.dart';
import 'package:fluxy_state/fluxy_state.dart';
import 'package:fluxy_nav/fluxy_nav.dart';

import 'utils/wrapper.dart';

void main() {
  tearDown(Fluxy.reset);

  testWidgets('an app-wide handle first read in a build lives as long as the app', (
    tester,
  ) async {
    await tester.pumpWidget(Wrapper(child: Container()));
    Fluxy.to(() => const First());
    await tester.pumpAndSettle();
    Fluxy.to(() => const Second());
    await tester.pumpAndSettle();
    expect(c1.isRegistered, true);
    expect(c2Dep.isRegistered, true);

    Fluxy.back();
    await tester.pumpAndSettle();
    Fluxy.back();
    await tester.pumpAndSettle();
    expect(c1.isRegistered, true);
    expect(c2Dep.isRegistered, true);
  });

  testWidgets('dependencies in a page binding go with the page', (
    tester,
  ) async {
    await tester.pumpWidget(Wrapper(child: Container()));
    Fluxy.to(
      () => const Bound(),
      bindings: [_Binding(c1.register)],
    );
    await tester.pumpAndSettle();
    Fluxy.to(
      () => const Bound2(),
      bindings: [_Binding(() => c2Dep.put(Controller2()))],
    );
    await tester.pumpAndSettle();
    final c2 = c2Dep();
    expect(c1.isRegistered, true);

    Fluxy.back();
    await tester.pumpAndSettle();
    expect(c2.isClosed, true);
    expect(c2Dep.isRegistered, false);
    expect(c1.isRegistered, true);

    Fluxy.back();
    await tester.pumpAndSettle();
    expect(c1.isRegistered, false);
  });

  // Apps put controllers in main() before runApp; an app widget
  // unmounted and mounted again must find them open.
  group('disposing FluxyApp', () {
    testWidgets('keeps root dependencies and translations', (tester) async {
      final c = c1();
      c2Dep.register();
      Fluxy.addTranslations({
        'en_US': {'hi': 'Hello'},
      });
      await tester.pumpWidget(FluxyApp(home: const Text('app')));
      await tester.pumpWidget(const SizedBox()); // the app is unmounted
      expect(c.isClosed, false);
      expect(c1(), same(c));
      expect(c2Dep.isRegistered, true);
      expect(Fluxy.translations['en_US'], {'hi': 'Hello'});

      await tester.pumpWidget(FluxyApp(home: const Text('again')));
      expect(find.text('again'), findsOneWidget);
      expect(c1(), same(c));
    });

    testWidgets('closes the scopes of its pages', (tester) async {
      await tester.pumpWidget(FluxyApp(home: const Text('home')));
      Fluxy.to(
        () => const Bound2(),
        bindings: [_Binding(() => c2Dep.put(Controller2()))],
      );
      await tester.pumpAndSettle();
      final c2 = c2Dep();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(c2.isClosed, true);
      expect(c2Dep.isRegistered, false);
    });

    testWidgets('Fluxy.reset still clears everything', (tester) async {
      final c = c1();
      Fluxy.addTranslations({
        'en_US': {'hi': 'Hello'},
      });
      Fluxy.reset();
      expect(c.isClosed, true);
      expect(c1.isRegistered, false);
      expect(Fluxy.translations, isEmpty);
    });
  });
}

class _Binding extends Binding {
  _Binding(this.register);
  final void Function() register;
  @override
  void dependencies() => register();
}

class Controller extends FluxyController {}

class Controller2 extends FluxyController {}

final c1 = Dep(() => Controller());
final c2Dep = Dep(() => Controller2());

class First extends StatelessWidget {
  const First({super.key});

  @override
  Widget build(BuildContext context) {
    c1();
    return const Center(child: Text("first"));
  }
}

class Second extends StatelessWidget {
  const Second({super.key});

  @override
  Widget build(BuildContext context) {
    c2Dep();
    return const Center(child: Text("second"));
  }
}

class Bound extends StatelessWidget {
  const Bound({super.key});

  @override
  Widget build(BuildContext context) {
    c1.of(context);
    return const Center(child: Text("bound"));
  }
}

class Bound2 extends StatelessWidget {
  const Bound2({super.key});

  @override
  Widget build(BuildContext context) {
    c2Dep.of(context);
    return const Center(child: Text("bound2"));
  }
}
