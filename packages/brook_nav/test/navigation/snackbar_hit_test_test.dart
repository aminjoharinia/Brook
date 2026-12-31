import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A snackbar takes the taps on it, not those on the empty space around it:
/// its margin, and the sides of one with a `maxWidth`, blocked the page.
void main() {
  tearDown(Brook.reset);

  late int pageTaps;
  const message = SizedBox(height: 40, child: Text('message'));

  Future<void> pumpPage(WidgetTester tester) async {
    pageTaps = 0;
    await tester.pumpWidget(
      BrookApp(
        home: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => pageTaps++,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> show(
    WidgetTester tester, {
    EdgeInsets margin = EdgeInsets.zero,
    double? maxWidth,
    bool isDismissible = true,
    HitTestBehavior? hitTestBehavior,
    OnTap? onTap,
  }) async {
    Brook.showSnackbar(
      BrookSnackBar(
        messageText: message,
        margin: margin,
        maxWidth: maxWidth,
        isDismissible: isDismissible,
        hitTestBehavior: hitTestBehavior,
        onTap: onTap,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('message'), findsOneWidget);
  }

  Future<void> close(WidgetTester tester) async {
    Brook.closeAllSnackbars();
    await tester.pumpAndSettle();
  }

  // The test screen is 800 x 600, and the snackbar at its bottom.
  for (final dismissible in [true, false]) {
    group('isDismissible: $dismissible', () {
      testWidgets('a tap on the margin reaches the page', (tester) async {
        await pumpPage(tester);
        await show(
          tester,
          margin: const EdgeInsets.fromLTRB(50, 0, 50, 100),
          isDismissible: dismissible,
        );
        await tester.tapAt(const Offset(400, 550)); // below it
        await tester.tapAt(const Offset(20, 470)); // beside it
        expect(pageTaps, 2);
        await close(tester);
      });

      testWidgets('a tap beside one with a maxWidth reaches the page', (
        tester,
      ) async {
        await pumpPage(tester);
        await show(tester, maxWidth: 300, isDismissible: dismissible);
        final y = tester.getCenter(find.text('message')).dy;
        await tester.tapAt(Offset(50, y));
        await tester.tapAt(Offset(750, y));
        expect(pageTaps, 2);
        await close(tester);
      });

      testWidgets('a tap on it does not reach the page', (tester) async {
        await pumpPage(tester);
        var taps = 0;
        await show(
          tester,
          margin: const EdgeInsets.all(50),
          maxWidth: 300,
          isDismissible: dismissible,
          onTap: (_) => taps++,
        );
        final bar = tester.getRect(
          find
              .ancestor(
                of: find.text('message'),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(bar.width, 300);
        await tester.tapAt(bar.center);
        await tester.tapAt(bar.topLeft + const Offset(3, 3)); // its padding
        expect(taps, 2);
        expect(pageTaps, 0);
        await close(tester);
      });
    });
  }

  testWidgets('a swipe on its padding still closes it', (tester) async {
    await pumpPage(tester);
    await show(tester, margin: const EdgeInsets.all(50), maxWidth: 300);
    final text = tester.getRect(find.text('message'));
    await tester.flingFrom(
      text.topLeft - const Offset(8, 8),
      const Offset(0, 200),
      1000,
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('message'), findsNothing);
    expect(Brook.isSnackbarOpen, false);
  });

  testWidgets('hitTestBehavior: opaque keeps the margin for itself', (
    tester,
  ) async {
    await pumpPage(tester);
    await show(
      tester,
      margin: const EdgeInsets.only(bottom: 100),
      hitTestBehavior: HitTestBehavior.opaque,
    );
    await tester.tapAt(const Offset(400, 550));
    expect(pageTaps, 0);
    await close(tester);
  });
}
