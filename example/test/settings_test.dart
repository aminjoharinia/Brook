import 'package:flutter_test/flutter_test.dart';
import 'package:fluxy/fluxy.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('English plurals', (t) async {
    await pumpApp(t);
    await open(t, 'Language and theme');
    expect(find.text('No files'), findsOneWidget);
    expect(find.text('1 file'), findsOneWidget);
    expect(find.text('21 files'), findsOneWidget);
  });

  testWidgets('Persian: translated, right-to-left, Persian digits', (t) async {
    await pumpApp(t);
    await open(t, 'Language and theme');
    await t.tap(find.text('فارسی'));
    await t.pumpAndSettle();

    expect(find.text('زبان و پوسته'), findsOneWidget);
    expect(find.text('۲۱ پرونده'), findsOneWidget);
    expect(
      Directionality.of(t.element(find.text('زبان'))),
      TextDirection.rtl,
    );
  });

  testWidgets('dark mode', (t) async {
    await pumpApp(t);
    await open(t, 'Language and theme');
    await t.tap(find.text('Dark'));
    await t.pumpAndSettle();
    expect(
      Theme.of(t.element(find.text('Theme'))).brightness,
      Brightness.dark,
    );
    expect(Fluxy.isDarkMode, isTrue);
  });
}
