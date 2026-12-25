import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

import 'utils/wrapper.dart';

void main() {
  testWidgets("Brook.defaultDialog smoke test", (tester) async {
    await tester.pumpWidget(Wrapper(child: Container()));

    await tester.pump();

    Brook.defaultDialog(
      onConfirm: () {},
      middleText: "Dialog made in 3 lines of code",
    );

    await tester.pumpAndSettle();

    expect(find.text("Ok"), findsOneWidget);
  });

  testWidgets("Brook.dialog smoke test", (tester) async {
    await tester.pumpWidget(Wrapper(child: Container()));

    await tester.pump();

    Brook.dialog(const YourDialogWidget());

    await tester.pumpAndSettle();

    expect(find.byType(YourDialogWidget), findsOneWidget);
  });

  testWidgets("defaultDialog's Cancel closes only its own dialog", (
    tester,
  ) async {
    await tester.pumpWidget(Wrapper(child: Container()));
    await tester.pump();

    Brook.dialog(const YourDialogWidget());
    await tester.pumpAndSettle();
    Brook.defaultDialog(middleText: 'Sure?', textCancel: 'Cancel');
    await tester.pumpAndSettle();
    expect(find.text('Sure?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Sure?'), findsNothing);
    expect(find.byType(YourDialogWidget), findsOneWidget);
    expect(Brook.isDialogOpen, true);
  });

  test("Routing is a value: copyWith changes a copy, == compares", () {
    const a = Routing(current: '/a', previous: '/', isBack: false);
    final b = a.copyWith(isBack: true, removed: '/b');
    expect(a.isBack, false);
    expect(b.isBack, true);
    expect(b.removed, '/b');
    expect(b.current, '/a');
    expect(b.copyWith(isBack: false, removed: ''), a);
    expect(b.copyWith(isBack: false, removed: '').hashCode, a.hashCode);
    expect(a.copyWith(args: 1).args, 1);
    expect(a.copyWith(args: 1).copyWith(args: null).args, isNull);
  });

  group("Brook dialog close tests", () {
    /// Set up the test by opening a dialog and checking to ensure state is correct
    Future<void> setUpCloseTest(WidgetTester tester) async {
      await tester.pumpWidget(Wrapper(child: Container()));

      await tester.pump();

      Brook.dialog(const YourDialogWidget());
      await tester.pumpAndSettle();

      expect(find.byType(YourDialogWidget), findsOneWidget);
      expect(Brook.isDialogOpen, true);
    }

    /// Tear down the test by checking after closing the dialog
    Future<void> tearDownCloseTest(WidgetTester tester) async {
      await tester.pumpAndSettle();

      expect(find.byType(YourDialogWidget), findsNothing);
      expect(Brook.isDialogOpen, false);
      await tester.pumpAndSettle();
    }

    testWidgets("Brook dialog close - with back", (tester) async {
      await setUpCloseTest(tester);
      Brook.back();
      await tearDownCloseTest(tester);
    });

    testWidgets("Brook dialog close - with closeDialog", (tester) async {
      await setUpCloseTest(tester);
      // Close using closeDialog
      Brook.closeDialog();
      await tearDownCloseTest(tester);
    });
  });

  group("Brook.closeDialog", () {
    testWidgets("Brook.closeDialog - closes dialog and returns value", (
      tester,
    ) async {
      await tester.pumpWidget(Wrapper(child: Container()));

      await tester.pump();

      final result = Brook.dialog(const YourDialogWidget());
      await tester.pumpAndSettle();

      expect(find.byType(YourDialogWidget), findsOneWidget);
      expect(Brook.isDialogOpen, true);

      const dialogResult = "My dialog result";

      Brook.closeDialog(result: dialogResult);
      await tester.pumpAndSettle();

      final returnedResult = await result;
      expect(returnedResult, dialogResult);

      expect(find.byType(YourDialogWidget), findsNothing);
      expect(Brook.isDialogOpen, false);
      await tester.pumpAndSettle();
    });

    testWidgets('defaultDialog leaves the actions list it is given alone', (
      tester,
    ) async {
      await tester.pumpWidget(Wrapper(child: Container()));
      await tester.pump();

      final actions = <Widget>[const Text('mine')];
      for (var i = 0; i < 2; i++) {
        Brook.defaultDialog(actions: actions, onCancel: () {});
        await tester.pumpAndSettle();
        expect(find.text('mine'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        Brook.closeDialog();
        await tester.pumpAndSettle();
      }
      expect(actions, hasLength(1));

      Brook.defaultDialog(actions: const [Text('const')], onConfirm: () {});
      await tester.pumpAndSettle();
      expect(find.text('const'), findsOneWidget);
      expect(find.text('Ok'), findsOneWidget);
    });

    testWidgets("Brook.closeDialog - does not close bottomsheets", (
      tester,
    ) async {
      await tester.pumpWidget(Wrapper(child: Container()));

      await tester.pump();

      Brook.bottomSheet(const YourDialogWidget());
      await tester.pumpAndSettle();

      expect(find.byType(YourDialogWidget), findsOneWidget);
      expect(Brook.isDialogOpen, false);

      Brook.closeDialog();
      await tester.pumpAndSettle();

      expect(find.byType(YourDialogWidget), findsOneWidget);
    });
  });
}

class YourDialogWidget extends StatelessWidget {
  const YourDialogWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Container();
  }
}
