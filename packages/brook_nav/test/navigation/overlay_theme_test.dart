import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Open sheets and dialogs follow the app's theme: they kept the one from
/// when they were opened.
void main() {
  tearDown(Brook.reset);

  final light = ThemeData(
    colorScheme: const ColorScheme.light(
      secondary: Color(0xFF000011),
      surface: Color(0xFFFFFFF1),
    ),
  );
  final dark = ThemeData(
    colorScheme: const ColorScheme.dark(
      secondary: Color(0xFF0000EE),
      surface: Color(0xFF111112),
    ),
  );

  Future<void> pumpApp(WidgetTester tester, {ThemeData? darkTheme}) async {
    await tester.pumpWidget(
      BrookApp(
        theme: light,
        darkTheme: darkTheme,
        themeMode: ThemeMode.light,
        home: const Scaffold(),
      ),
    );
    await tester.pumpAndSettle();
  }

  final content = Builder(
    builder: (context) => Text(Theme.of(context).brightness.name),
  );

  final overlays = <String, void Function()>{
    'bottomSheet': () => Brook.bottomSheet<void>(content),
    'dialog': () => Brook.dialog<void>(content),
    'defaultDialog': () => Brook.defaultDialog<void>(content: content),
  };

  for (final MapEntry(key: name, value: open) in overlays.entries) {
    testWidgets('an open $name follows changeTheme', (tester) async {
      await pumpApp(tester);
      open();
      await tester.pumpAndSettle();
      expect(find.text('light'), findsOneWidget);

      Brook.changeTheme(dark);
      await tester.pumpAndSettle();
      expect(find.text('dark'), findsOneWidget);

      Brook.changeTheme(light);
      await tester.pumpAndSettle();
      expect(find.text('light'), findsOneWidget);
    });

    testWidgets('an open $name follows changeThemeMode', (tester) async {
      await pumpApp(tester, darkTheme: dark);
      open();
      await tester.pumpAndSettle();
      expect(find.text('light'), findsOneWidget);

      Brook.changeThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();
      expect(find.text('dark'), findsOneWidget);
    });
  }

  Color? fill(WidgetTester tester, String label) => tester
      .widget<TextButton>(find.widgetWithText(TextButton, label))
      .style!
      .backgroundColor
      ?.resolve({});
  Color border(WidgetTester tester, String label) =>
      (tester
                  .widget<TextButton>(find.widgetWithText(TextButton, label))
                  .style!
                  .shape!
                  .resolve({})!
              as RoundedRectangleBorder)
          .side
          .color;
  Color? textColor(WidgetTester tester, String label) =>
      tester.widget<Text>(find.text(label)).style!.color;

  testWidgets('the buttons of an open defaultDialog follow the theme', (
    tester,
  ) async {
    await pumpApp(tester);
    Brook.defaultDialog<void>(textConfirm: 'Yes', textCancel: 'No');
    await tester.pumpAndSettle();

    void expectColorsOf(ThemeData theme) {
      final ColorScheme(:secondary, :surface) = theme.colorScheme;
      expect(fill(tester, 'Yes'), secondary);
      expect(textColor(tester, 'Yes'), surface);
      expect(border(tester, 'No'), secondary);
      expect(textColor(tester, 'No'), secondary);
    }

    expectColorsOf(light);
    Brook.changeTheme(dark);
    await tester.pumpAndSettle();
    expectColorsOf(dark);
  });

  testWidgets('button colors given to defaultDialog stay', (tester) async {
    const button = Color(0xFF123456);
    const confirm = Color(0xFF234567);
    const cancel = Color(0xFF345678);
    await pumpApp(tester);
    Brook.defaultDialog<void>(
      textConfirm: 'Yes',
      textCancel: 'No',
      buttonColor: button,
      confirmTextColor: confirm,
      cancelTextColor: cancel,
    );
    await tester.pumpAndSettle();
    Brook.changeTheme(dark);
    await tester.pumpAndSettle();

    expect(fill(tester, 'Yes'), button);
    expect(textColor(tester, 'Yes'), confirm);
    expect(border(tester, 'No'), button);
    expect(textColor(tester, 'No'), cancel);
  });

  testWidgets('a theme given to BrookModalBottomSheetRoute stays', (
    tester,
  ) async {
    await pumpApp(tester);
    Brook.key.currentState!.push(
      BrookModalBottomSheetRoute<void>(
        builder: (_) => content,
        theme: light,
        isScrollControlled: false,
      ),
    );
    await tester.pumpAndSettle();
    Brook.changeTheme(dark);
    await tester.pumpAndSettle();
    expect(find.text('light'), findsOneWidget);
  });
}
