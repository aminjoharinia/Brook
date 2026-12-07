import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('loading, then the forecast; a bad city shows an error', (
    t,
  ) async {
    await pumpApp(t);
    await t.tap(find.text('Weather'));
    await t.pump();
    await t.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await t.pumpAndSettle();
    expect(find.text('24°C'), findsOneWidget);

    await t.tap(find.text('Atlantis'));
    await t.pumpAndSettle();
    expect(find.textContaining('No station in Atlantis'), findsOneWidget);

    await t.tap(find.text('Retry'));
    await t.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('switching cities fast shows the last one', (t) async {
    await pumpApp(t);
    await open(t, 'Weather');
    await t.tap(find.text('Berlin'));
    await t.pump();
    await t.tap(find.text('London'));
    await t.pumpAndSettle();
    expect(find.text('9°C'), findsOneWidget);
    expect(find.text('11°C'), findsNothing);
  });
}
