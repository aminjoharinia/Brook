import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A `userInputForm` too long for a snackbar scrolls; it overflowed. One that
/// fits is laid out as it asks.
void main() {
  tearDown(Brook.reset);

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    SnackPosition position = SnackPosition.bottom,
    double keyboard = 0,
    GlobalKey<FormState>? formKey,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(BrookApp(home: const Scaffold()));
    await tester.pumpAndSettle();
    Brook.rawSnackbar(
      duration: null,
      snackPosition: position,
      margin: const EdgeInsets.all(10),
      userInputForm: Form(key: formKey, child: child),
    );
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    Brook.closeAllSnackbars();
    await tester.pumpAndSettle();
  }

  Widget fields(int count, {VoidCallback? onSend}) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < count; i++)
        TextFormField(
          key: ValueKey(i),
          decoration: InputDecoration(labelText: 'field $i'),
          validator: (_) => 'wrong $i',
        ),
      TextButton(onPressed: onSend, child: const Text('Send')),
    ],
  );

  for (final position in SnackPosition.values) {
    for (final keyboard in [0.0, 300.0]) {
      testWidgets('a long form scrolls to its button '
          '(${position.name}, keyboard: $keyboard)', (tester) async {
        var sent = 0;
        await show(
          tester,
          fields(20, onSend: () => sent++),
          position: position,
          keyboard: keyboard,
        );
        expect(tester.takeException(), isNull);
        final visible = tester.getRect(
          find.ancestor(
            of: find.byType(Form),
            matching: find.byType(SingleChildScrollView),
          ),
        );
        expect(visible.top, greaterThanOrEqualTo(0));
        expect(visible.bottom, lessThanOrEqualTo(800 - keyboard));

        await tester.ensureVisible(find.text('Send'));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.text('Send')).bottom,
          lessThanOrEqualTo(800 - keyboard),
        );
        await tester.tap(find.text('Send'));
        expect(sent, 1);
        await close(tester);
      });
    }
  }

  testWidgets('a form that grows with its errors starts to scroll', (
    tester,
  ) async {
    final formKey = GlobalKey<FormState>();
    await show(tester, fields(12), formKey: formKey);
    expect(tester.takeException(), isNull);
    formKey.currentState!.validate();
    await tester.pumpAndSettle();
    expect(find.text('wrong 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Send').hitTestable(), findsOneWidget);
    await close(tester);
  });

  testWidgets('a form with an Expanded fills the screen, and can be too long', (
    tester,
  ) async {
    Widget child(int count) => Column(
      children: [
        for (var i = 0; i < count; i++) const SizedBox(height: 100),
        const Expanded(child: SizedBox()),
        const Text('end'),
      ],
    );
    await show(tester, child(2));
    expect(tester.takeException(), isNull);
    expect(find.text('end').hitTestable(), findsOneWidget);
    expect(tester.getRect(find.text('end')).bottom, greaterThan(700));
    await close(tester);

    await show(tester, child(12));
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('end'));
    await tester.pumpAndSettle();
    expect(find.text('end').hitTestable(), findsOneWidget);
    await close(tester);
  });

  for (final shrinkWrap in [true, false]) {
    testWidgets('a ListView scrolls by itself (shrinkWrap: $shrinkWrap)', (
      tester,
    ) async {
      await show(
        tester,
        ListView(
          shrinkWrap: shrinkWrap,
          children: [
            for (var i = 0; i < 40; i++)
              SizedBox(height: 50, child: Text('row $i')),
          ],
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.drag(find.text('row 5'), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.text('row 0').hitTestable(), findsNothing);
      expect(find.text('row 15').hitTestable(), findsOneWidget);
      await close(tester);
    });
  }

  testWidgets('a swipe on a form that fits closes it', (tester) async {
    await show(
      tester,
      const Column(mainAxisSize: MainAxisSize.min, children: [Text('hello')]),
    );
    await tester.fling(find.text('hello'), const Offset(0, 200), 1000);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('hello'), findsNothing);
  });
}
