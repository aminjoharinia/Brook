// closeDialog, closeBottomSheet and close: each closes what its name says, and
// gives it the result.
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(Brook.reset);

  Widget text(String s) => Scaffold(body: Center(child: Text(s)));

  Future<void> pump(WidgetTester t) async {
    await t.pumpWidget(
      BrookApp.router(
        getPages: [
          BrookPage(name: '/', page: () => text('home')),
          BrookPage(name: '/other', page: () => text('other')),
          BrookPage(
            name: '/shell',
            participatesInRootNavigator: true,
            page: () => Scaffold(body: BrookRouterOutlet(parent: '/shell')),
            children: [BrookPage(name: '/list', page: () => text('list'))],
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
  }

  /// Opens it and returns the values its future completed with.
  Future<List<Object?>> dialog(WidgetTester t, {String? on}) async {
    final results = <Object?>[];
    Brook.dialog<Object?>(
      const Text('dialog'),
      navigatorKey: on == null
          ? null
          : Navigator.of(t.element(find.text(on))).widget.key!
                as GlobalKey<NavigatorState>,
    ).then(results.add);
    await t.pumpAndSettle();
    return results;
  }

  Future<List<Object?>> sheet(WidgetTester t) async {
    final results = <Object?>[];
    Brook.bottomSheet<Object?>(const Text('sheet')).then(results.add);
    await t.pumpAndSettle();
    return results;
  }

  testWidgets('closeDialog closes the dialog under a sheet', (t) async {
    await pump(t);
    final dialogResults = await dialog(t);
    final sheetResults = await sheet(t);
    Brook.closeDialog(result: 'x');
    await t.pumpAndSettle();
    expect(find.text('dialog'), findsNothing);
    expect(find.text('sheet'), findsOneWidget);
    expect(dialogResults, ['x']);
    expect(sheetResults, isEmpty);
    expect(Brook.isDialogOpen, isFalse);
    expect(Brook.isBottomSheetOpen, isTrue);
  });

  testWidgets('closeBottomSheet closes the sheet under a dialog', (t) async {
    await pump(t);
    final sheetResults = await sheet(t);
    final dialogResults = await dialog(t);
    Brook.closeBottomSheet(result: 'x');
    await t.pumpAndSettle();
    expect(find.text('sheet'), findsNothing);
    expect(find.text('dialog'), findsOneWidget);
    expect(sheetResults, ['x']);
    expect(dialogResults, isEmpty);
  });

  testWidgets('closeAllDialogs leaves a sheet above them open', (t) async {
    await pump(t);
    await dialog(t);
    await dialog(t);
    await sheet(t);
    Brook.closeAllDialogs();
    await t.pumpAndSettle();
    expect(find.text('dialog'), findsNothing);
    expect(find.text('sheet'), findsOneWidget);
  });

  testWidgets("closeAllDialogs closes Flutter's own dialog above", (t) async {
    await pump(t);
    await dialog(t);
    showDialog<void>(
      context: t.element(find.text('dialog')),
      builder: (_) => const Text('flutter'),
    );
    await t.pumpAndSettle();
    Brook.closeAllDialogs();
    await t.pumpAndSettle();
    expect(find.text('dialog'), findsNothing);
    expect(find.text('flutter'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a dialog on an outlet navigator closes', (t) async {
    await pump(t);
    Brook.toNamed('/shell/list');
    await t.pumpAndSettle();
    final results = await dialog(t, on: 'list');
    expect(Brook.isDialogOpen, isTrue);
    Brook.closeDialog(result: 'x');
    await t.pumpAndSettle();
    expect(find.text('dialog'), findsNothing);
    expect(results, ['x']);

    for (final close in [
      Brook.closeAllDialogs,
      Brook.closeAllOverlays,
      Brook.closeOverlay<Object>,
      Brook.close<Object>,
    ]) {
      await dialog(t, on: 'list');
      close();
      await t.pumpAndSettle();
      expect(find.text('dialog'), findsNothing);
      expect(find.text('list'), findsOneWidget);
    }
  });

  testWidgets('a dialog under a page opened later stays', (t) async {
    await pump(t);
    final results = await dialog(t);
    Brook.toNamed('/other');
    await t.pumpAndSettle();
    await sheet(t);
    Brook.closeDialog();
    Brook.closeAllDialogs();
    await t.pumpAndSettle();
    expect(find.text('other'), findsOneWidget);
    expect(results, isEmpty);
    Brook.closeBottomSheet();
    await t.pumpAndSettle();
    Brook.back();
    await t.pumpAndSettle();
    expect(find.text('dialog'), findsOneWidget);
    Brook.closeDialog(result: 'x');
    await t.pumpAndSettle();
    expect(results, ['x']);
  });

  for (final all in [false, true]) {
    testWidgets('close(closeAll: $all) gives the result', (t) async {
      await pump(t);
      final results = await dialog(t);
      Brook.close(closeAll: all, result: 'x');
      await t.pumpAndSettle();
      expect(find.text('dialog'), findsNothing);
      expect(results, ['x']);
    });
  }

  testWidgets('close(closeAll: false) closes one of each kind; the newest gets '
      'the result', (t) async {
    await pump(t);
    final first = await dialog(t);
    final second = await dialog(t);
    final sheetResults = await sheet(t);
    Brook.close(closeAll: false, result: 'x');
    await t.pumpAndSettle();
    expect(sheetResults, ['x']);
    expect(second, [null]);
    expect(first, isEmpty);
    expect(find.text('dialog'), findsOneWidget);
  });

  group('close(closeAll: false) and snackbars', () {
    Future<void> snackbars(WidgetTester t) async {
      Brook.snackbar('one', 'message');
      Brook.snackbar('two', 'message');
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('one'), findsOneWidget);
    }

    Future<void> finish(WidgetTester t) async {
      Brook.closeAllSnackbars();
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    testWidgets('closes the one on screen; the next one follows', (t) async {
      await pump(t);
      await snackbars(t);
      Brook.close(closeAll: false);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('one'), findsNothing);
      expect(find.text('two'), findsOneWidget);
      await finish(t);
    });

    testWidgets('closeSnackbar: false leaves it', (t) async {
      await pump(t);
      await snackbars(t);
      Brook.close(closeAll: false, closeSnackbar: false);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('one'), findsOneWidget);
      await finish(t);
    });
  });
}
