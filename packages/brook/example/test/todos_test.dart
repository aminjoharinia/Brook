import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('add, complete, filter and clear', (t) async {
    await pumpApp(t);
    await open(t, 'Todos');
    expect(find.text('2 items left'), findsOneWidget);

    await t.enterText(find.byKey(const Key('new-todo')), 'Ship it');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    expect(find.text('Ship it'), findsOneWidget);
    expect(find.text('3 items left'), findsOneWidget);

    await t.tap(find.text('Ship it'));
    await t.pump();
    expect(find.text('2 items left'), findsOneWidget);

    await t.tap(find.text('Done'));
    await t.pump();
    expect(find.text('Ship it'), findsOneWidget);
    expect(find.text('Try a typed route'), findsNothing);

    await t.tap(find.byIcon(Icons.cleaning_services_outlined));
    await t.pump();
    expect(find.text('Nothing here'), findsOneWidget);
  });

  testWidgets('search applies 300 ms after the last keystroke', (t) async {
    await pumpApp(t);
    await open(t, 'Todos');

    await t.enterText(find.byKey(const Key('search')), 'widget');
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Try a typed route'), findsOneWidget, reason: 'not yet');

    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Try a typed route'), findsNothing);
    expect(find.text('Write a widget test'), findsOneWidget);
  });
}
