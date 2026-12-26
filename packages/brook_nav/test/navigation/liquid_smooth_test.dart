// The wave of Transition.liquid has no stops, and is cheap for the page under
// it.
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(Brook.reset);

  test('the tip goes on until the whole page is there', () {
    var last = 0.0;
    for (var i = 1; i <= 100; i++) {
      final tip = LiquidClipper(
        progress: i / 100,
        crest: .5,
        fromRight: true,
      ).coverAt(.5);
      expect(tip, greaterThan(last), reason: 'at $i%');
      last = tip;
    }
    expect(last, 1);
  });

  testWidgets('the page under it is not rebuilt', (t) async {
    var builds = 0;
    final home = Scaffold(
      body: Builder(
        builder: (context) {
          Theme.of(context);
          builds++;
          return const Text('home');
        },
      ),
    );
    await t.pumpWidget(
      BrookApp(
        defaultTransition: Transition.liquid,
        getPages: [
          BrookPage(name: '/', page: () => home),
          BrookPage(
            name: '/a',
            page: () => const Scaffold(body: Text('a')),
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
    builds = 0;
    Brook.toNamed('/a');
    await t.pumpAndSettle();
    Brook.back();
    await t.pumpAndSettle();
    expect(find.text('a'), findsNothing);
    expect(builds, 0);
  });
}
