import 'package:brook/brook.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<void> openDemo(WidgetTester t) async {
  await pumpApp(t);
  await t.scrollUntilVisible(find.text('Snackbars and dialogs'), 200);
  await t.pumpAndSettle();
  await open(t, 'Snackbars and dialogs');
}

/// Long enough to slide in, not to leave.
Future<void> slideIn(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(seconds: 1));
}

Future<void> closeSnackbars(WidgetTester t) async {
  Brook.closeAllSnackbars();
  await t.pumpAndSettle();
}

void main() {
  BrookSnackBar shown(WidgetTester t) => t.widget(find.byType(BrookSnackBar));

  testWidgets('the style is for every snackbar, a call wins over it', (
    t,
  ) async {
    await openDemo(t);
    await t.tap(find.text('Show a snackbar'));
    await slideIn(t);
    expect(find.text('Your changes are safe.'), findsOneWidget);
    expect(shown(t).snackPosition, SnackPosition.bottom);
    await closeSnackbars(t);

    await t.tap(find.text('Sunset'));
    await t.pumpAndSettle();
    await t.tap(find.text('Show a snackbar'));
    await slideIn(t);
    expect(shown(t).snackPosition, SnackPosition.top);
    expect(shown(t).backgroundGradient, isNotNull);
    await closeSnackbars(t);

    await t.tap(find.text('Show an error'));
    await slideIn(t);
    expect(shown(t).backgroundGradient, isNull);
    await closeSnackbars(t);
  });

  testWidgets('a snackbar after every fifth tap', (t) async {
    await openDemo(t);
    for (var i = 0; i < 4; i++) {
      await t.tap(find.text('Tapped $i times'));
      await t.pump();
    }
    expect(find.byType(BrookSnackBar), findsNothing);
    await t.tap(find.text('Tapped 4 times'));
    await slideIn(t);
    expect(find.text('5 taps so far'), findsOneWidget);
    await closeSnackbars(t);
  });

  testWidgets('long terms: the buttons are in reach', (t) async {
    await openDemo(t);
    await open(t, 'A dialog with a long text');
    await t.tap(find.text('Accept'));
    await slideIn(t);
    expect(Brook.isDialogOpen, false);
    expect(find.text('You accepted the terms.'), findsOneWidget);
    await closeSnackbars(t);
  });

  testWidgets('a long form scrolls above the keyboard', (t) async {
    await openDemo(t);
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    await open(t, 'A form in a snackbar');
    Future<void> send() async {
      await t.ensureVisible(find.text('Send'));
      await t.pumpAndSettle();
      expect(t.getRect(find.text('Send')).bottom, lessThan(500));
      await t.tap(find.text('Send'));
    }

    await send();
    await t.pumpAndSettle();
    expect(find.text('Please answer this one'), findsOneWidget);

    await t.ensureVisible(find.byType(TextFormField).first);
    await t.enterText(find.byType(TextFormField).first, 'yes');
    await t.pumpAndSettle(); // the field scrolls itself into view
    await send();
    await t.pumpAndSettle();
    expect(find.text('Thank you for your answers!'), findsOneWidget);
    await closeSnackbars(t);
  });

  testWidgets('the open sheet follows the theme', (t) async {
    await openDemo(t);
    await open(t, 'A sheet that follows the theme');
    final text = find.text('Change the theme: this sheet follows');
    expect(Theme.of(t.element(text)).brightness, Brightness.light);
    expect(t.getSize(text).width, 400 - 2 * 24); // as wide as the screen
    await t.tap(find.text('Dark'));
    await t.pumpAndSettle();
    expect(Theme.of(t.element(text)).brightness, Brightness.dark);
  });
}
