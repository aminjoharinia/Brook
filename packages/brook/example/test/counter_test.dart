import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('counts by the chosen step and shows the parity', (t) async {
    await pumpApp(t);
    await open(t, 'Counter');
    expect(find.text('0'), findsOneWidget);
    expect(find.text('even'), findsOneWidget);

    await t.tap(find.byIcon(Icons.add));
    await t.pump();
    expect(find.text('1'), findsOneWidget);
    expect(find.text('odd'), findsOneWidget);

    await t.tap(find.text('×5'));
    await t.pump();
    await t.tap(find.byIcon(Icons.add));
    await t.pump();
    expect(find.text('6'), findsOneWidget);

    await t.tap(find.byIcon(Icons.restart_alt));
    await t.pump();
    expect(find.text('0'), findsOneWidget);
  });

  testWidgets('the controller belongs to the page: a new visit starts at 0', (
    t,
  ) async {
    await pumpApp(t);
    await open(t, 'Counter');
    await t.tap(find.byIcon(Icons.add));
    await t.pump();
    expect(find.text('1'), findsOneWidget);

    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await open(t, 'Counter');
    expect(find.text('0'), findsOneWidget);
  });
}
