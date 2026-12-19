import 'package:flutter/widgets.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_i18n/brook_i18n.dart';
import 'package:brook_state/brook_state.dart';
import 'package:brook_nav/brook_nav.dart';

import 'utils/wrapper.dart';

void main() {
  tearDown(Brook.reset);

  testWidgets(
    'an app-wide handle first read in a build lives as long as the app',
    (tester) async {
      await tester.pumpWidget(Wrapper(child: Container()));
      Brook.to(() => const First());
      await tester.pumpAndSettle();
      Brook.to(() => const Second());
      await tester.pumpAndSettle();
      expect(c1.isRegistered, true);
      expect(c2Dep.isRegistered, true);

      Brook.back();
      await tester.pumpAndSettle();
      Brook.back();
      await tester.pumpAndSettle();
      expect(c1.isRegistered, true);
      expect(c2Dep.isRegistered, true);
    },
  );

  testWidgets('dependencies in a page binding go with the page', (
    tester,
  ) async {
    await tester.pumpWidget(Wrapper(child: Container()));
    Brook.to(() => const Bound(), bindings: [_Binding(c1.register)]);
    await tester.pumpAndSettle();
    Brook.to(
      () => const Bound2(),
      bindings: [_Binding(() => c2Dep.put(Controller2()))],
    );
    await tester.pumpAndSettle();
    final c2 = c2Dep();
    expect(c1.isRegistered, true);

    Brook.back();
    await tester.pumpAndSettle();
    expect(c2.isClosed, true);
    expect(c2Dep.isRegistered, false);
    expect(c1.isRegistered, true);

    Brook.back();
    await tester.pumpAndSettle();
    expect(c1.isRegistered, false);
  });

  // Apps put controllers in main() before runApp; an app widget
  // unmounted and mounted again must find them open.
  group('disposing BrookApp', () {
    testWidgets('keeps root dependencies and translations', (tester) async {
      final c = c1();
      c2Dep.register();
      Brook.addTranslations({
        'en_US': {'hi': 'Hello'},
      });
      await tester.pumpWidget(BrookApp(home: const Text('app')));
      await tester.pumpWidget(const SizedBox()); // the app is unmounted
      expect(c.isClosed, false);
      expect(c1(), same(c));
      expect(c2Dep.isRegistered, true);
      expect(Brook.translations['en_US'], {'hi': 'Hello'});

      await tester.pumpWidget(BrookApp(home: const Text('again')));
      expect(find.text('again'), findsOneWidget);
      expect(c1(), same(c));
    });

    testWidgets('closes the scopes of its pages', (tester) async {
      await tester.pumpWidget(BrookApp(home: const Text('home')));
      Brook.to(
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

    testWidgets('Brook.reset still clears everything', (tester) async {
      final c = c1();
      Brook.addTranslations({
        'en_US': {'hi': 'Hello'},
      });
      Brook.reset();
      expect(c.isClosed, true);
      expect(c1.isRegistered, false);
      expect(Brook.translations, isEmpty);
    });
  });
}

class _Binding extends Binding {
  _Binding(this.register);
  final void Function() register;
  @override
  void dependencies() => register();
}

class Controller extends BrookController {}

class Controller2 extends BrookController {}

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
