import 'package:flutter_test/flutter_test.dart';
import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('signed out, Account asks to sign in, then goes there', (
    t,
  ) async {
    await pumpApp(t);
    await open(t, 'Account');
    expect(Brook.currentRoute, startsWith('/login'));

    await t.enterText(find.byKey(const Key('name')), 'Ada');
    await t.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await t.pumpAndSettle();
    expect(Brook.currentRoute, '/account');
    expect(find.text('Hello, Ada'), findsOneWidget);

    await t.tap(find.text('Sign out'));
    await t.pumpAndSettle();
    expect(Brook.currentRoute, '/');
  });
}
