import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxy_core/fluxy_core.dart';
import 'package:fluxy_nav/fluxy_nav.dart';

import 'utils/wrapper.dart';

void main() {
  testWidgets("Fluxy.defaultDialog smoke test", (tester) async {
    await tester.pumpWidget(
      Wrapper(child: Container()),
    );

    await tester.pump();

    Fluxy.defaultDialog(
        onConfirm: () {}, middleText: "Dialog made in 3 lines of code");

    await tester.pumpAndSettle();

    expect(find.text("Ok"), findsOneWidget);
  });

  testWidgets("Fluxy.dialog smoke test", (tester) async {
    await tester.pumpWidget(
      Wrapper(child: Container()),
    );

    await tester.pump();

    Fluxy.dialog(const YourDialogWidget());

    await tester.pumpAndSettle();

    expect(find.byType(YourDialogWidget), findsOneWidget);
  });

  testWidgets("defaultDialog's Cancel closes only its own dialog", (
    tester,
  ) async {
    await tester.pumpWidget(Wrapper(child: Container()));
    await tester.pump();

    Fluxy.dialog(const YourDialogWidget());
    await tester.pumpAndSettle();
    Fluxy.defaultDialog(middleText: 'Sure?', textCancel: 'Cancel');
    await tester.pumpAndSettle();
    expect(find.text('Sure?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Sure?'), findsNothing);
    expect(find.byType(YourDialogWidget), findsOneWidget);
    expect(Fluxy.isDialogOpen, true);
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

  group("Fluxy dialog close tests", () {
    /// Set up the test by opening a dialog and checking to ensure state is correct
    Future<void> setUpCloseTest(WidgetTester tester) async {
      await tester.pumpWidget(
        Wrapper(child: Container()),
      );

      await tester.pump();

      Fluxy.dialog(const YourDialogWidget());
      await tester.pumpAndSettle();

      expect(find.byType(YourDialogWidget), findsOneWidget);
      expect(Fluxy.isDialogOpen, true);
    }

    /// Tear down the test by checking after closing the dialog
    Future<void> tearDownCloseTest(WidgetTester tester) async {
      await tester.pumpAndSettle();

      expect(find.byType(YourDialogWidget), findsNothing);
      expect(Fluxy.isDialogOpen, false);
      await tester.pumpAndSettle();
    }

    testWidgets("Fluxy dialog close - with back", (tester) async {
      await setUpCloseTest(tester);
      Fluxy.back();
      await tearDownCloseTest(tester);
    });

    testWidgets("Fluxy dialog close - with closeDialog", (tester) async {
      await setUpCloseTest(tester);
      // Close using closeDialog
      Fluxy.closeDialog();
      await tearDownCloseTest(tester);
    });
  });

  group("Fluxy.closeDialog", () {
    testWidgets("Fluxy.closeDialog - closes dialog and returns value",
        (tester) async {
      await tester.pumpWidget(
        Wrapper(child: Container()),
      );

      await tester.pump();

      final result = Fluxy.dialog(const YourDialogWidget());
      await tester.pumpAndSettle();

      expect(find.byType(YourDialogWidget), findsOneWidget);
      expect(Fluxy.isDialogOpen, true);

      const dialogResult = "My dialog result";

      Fluxy.closeDialog(result: dialogResult);
      await tester.pumpAndSettle();

      final returnedResult = await result;
      expect(returnedResult, dialogResult);

      expect(find.byType(YourDialogWidget), findsNothing);
      expect(Fluxy.isDialogOpen, false);
      await tester.pumpAndSettle();
    });

    testWidgets("Fluxy.closeDialog - does not close bottomsheets",
        (tester) async {
      await tester.pumpWidget(
        Wrapper(child: Container()),
      );

      await tester.pump();

      Fluxy.bottomSheet(const YourDialogWidget());
      await tester.pumpAndSettle();

      expect(find.byType(YourDialogWidget), findsOneWidget);
      expect(Fluxy.isDialogOpen, false);

      Fluxy.closeDialog();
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
