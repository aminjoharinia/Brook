import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

void main() {
  testWidgets('closeAllSnackbars does not show the next queued snackbar', (
    t,
  ) async {
    await t.pumpWidget(BrookApp(home: const Text('home')));
    await t.pumpAndSettle();
    var secondDone = false;
    Brook.snackbar('first', 'm', duration: const Duration(seconds: 5));
    Brook.snackbar(
      'second',
      'm',
      duration: const Duration(seconds: 5),
    ).future.then((_) => secondDone = true);
    await t.pumpAndSettle();
    expect(find.text('first'), findsOneWidget);

    Brook.closeAllSnackbars();
    await t.pumpAndSettle();
    expect(find.text('first'), findsNothing);
    expect(find.text('second'), findsNothing);
    expect(Brook.isSnackbarOpen, false);

    // The queue still works afterwards.
    Brook.snackbar('third', 'm', duration: const Duration(milliseconds: 500));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('third'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(secondDone, true); // cancelled: closed without being shown
  });
}
