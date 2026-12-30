import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('lists every demo', (t) async {
    await pumpApp(t);
    for (final title in [
      'Counter',
      'Todos',
      'Shop',
      'Weather',
      'Account',
      'Language and theme',
      'Page transitions',
      'Snackbars and dialogs',
    ]) {
      await t.scrollUntilVisible(find.text(title), 100);
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets('one column on a phone, three on a desktop window', (t) async {
    await pumpApp(t);
    final phoneCard = t.getSize(find.byType(Card).first).width;

    await pumpApp(t, size: const Size(1400, 900));
    final desktopCard = t.getSize(find.byType(Card).first).width;
    expect(phoneCard, greaterThan(350));
    expect(desktopCard, lessThan(1400 / 3));
  });
}
