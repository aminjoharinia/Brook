import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_i18n/brook_i18n.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:material_ui/material_ui.dart';

class _Counter extends StatefulWidget {
  const _Counter(this.label);
  final String label;
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int builds = 0;
  @override
  Widget build(BuildContext context) =>
      Text('${widget.label} ${++builds}', textDirection: TextDirection.ltr);
}

void main() {
  testWidgets('a rebuilt BrookApp shows its new home', (tester) async {
    await tester.pumpWidget(BrookApp(home: const Text('first')));
    expect(find.text('first'), findsOneWidget);
    await tester.pumpWidget(BrookApp(home: const Text('second')));
    expect(find.text('second'), findsOneWidget);
    expect(find.text('first'), findsNothing);
  });

  testWidgets('a BrookApp replaced by a new one (new key) leaves it working', (
    tester,
  ) async {
    // The old app is disposed after the new one has mounted; it must not
    // clear the root the new one registered.
    await tester.pumpWidget(BrookApp(key: UniqueKey(), home: const Text('a')));
    await tester.pumpWidget(BrookApp(key: UniqueKey(), home: const Text('b')));
    expect(tester.takeException(), isNull);
    expect(Brook.navigator, isNotNull);
    Brook.to(() => const Text('next'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('next'), findsOneWidget);
  });

  testWidgets('a home of the same type is updated in place (state kept)', (
    tester,
  ) async {
    await tester.pumpWidget(BrookApp(home: const _Counter('a')));
    expect(find.text('a 1'), findsOneWidget);
    await tester.pumpWidget(BrookApp(home: const _Counter('b')));
    expect(find.text('b 2'), findsOneWidget);
  });

  testWidgets('a rebuilt BrookApp takes a new theme', (tester) async {
    late BuildContext ctx;
    Widget app(Brightness b) => BrookApp(
      theme: ThemeData(brightness: b),
      home: Builder(
        builder: (c) {
          ctx = c;
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(app(Brightness.light));
    expect(Theme.of(ctx).brightness, Brightness.light);
    await tester.pumpWidget(app(Brightness.dark));
    await tester.pumpAndSettle();
    expect(Theme.of(ctx).brightness, Brightness.dark);
  });

  testWidgets('changeThemeMode survives a rebuild that passes the same theme', (
    tester,
  ) async {
    late BuildContext ctx;
    Widget app() => BrookApp(
      theme: ThemeData(brightness: Brightness.light),
      darkTheme: ThemeData(brightness: Brightness.dark),
      themeMode: ThemeMode.light,
      home: Builder(
        builder: (c) {
          ctx = c;
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(app());
    Brook.changeThemeMode(ThemeMode.dark);
    await tester.pumpAndSettle();
    expect(Theme.of(ctx).brightness, Brightness.dark);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(Theme.of(ctx).brightness, Brightness.dark);
  });

  // An app may build its BrookApp inside an Obx on its language.
  group('a rebuilt BrookApp takes a new locale', () {
    const tr = {
      'en_US': {'hi': 'Hello'},
      'fa_IR': {'hi': 'Salam'},
    };
    Widget app(Locale locale, {Locale? fallback}) => BrookApp(
      translationsKeys: tr,
      locale: locale,
      fallbackLocale: fallback,
      home: const _Hi(),
    );

    testWidgets('const widgets reading .tr show the new language', (
      tester,
    ) async {
      await tester.pumpWidget(app(const Locale('en', 'US')));
      expect(find.text('Hello'), findsOneWidget);
      await tester.pumpWidget(app(const Locale('fa', 'IR')));
      expect(Brook.locale, const Locale('fa', 'IR'));
      await tester.pumpAndSettle();
      expect(find.text('Salam'), findsOneWidget);
      expect(find.text('Hello'), findsNothing);
    });

    testWidgets('updateLocale survives a rebuild that passes the same locale', (
      tester,
    ) async {
      await tester.pumpWidget(app(const Locale('en', 'US')));
      Brook.updateLocale(const Locale('fa', 'IR'));
      await tester.pumpAndSettle();
      expect(find.text('Salam'), findsOneWidget);
      await tester.pumpWidget(app(const Locale('en', 'US')));
      await tester.pumpAndSettle();
      expect(Brook.locale, const Locale('fa', 'IR'));
      expect(find.text('Salam'), findsOneWidget);
    });

    testWidgets('a changed fallbackLocale is applied', (tester) async {
      const other = Locale('de', 'DE');
      await tester.pumpWidget(app(other, fallback: const Locale('en', 'US')));
      expect(find.text('Hello'), findsOneWidget);
      await tester.pumpWidget(app(other, fallback: const Locale('fa', 'IR')));
      await tester.pumpAndSettle();
      expect(Brook.fallbackLocale, const Locale('fa', 'IR'));
      expect(find.text('Salam'), findsOneWidget);
    });
  });

  // An app's boot may apply the saved dark mode before BrookApp is
  // built; GetX 4 kept it, Brook threw).
  group('theme changes before BrookApp is mounted', () {
    tearDown(Brook.reset);
    late BuildContext ctx;
    Widget app({ThemeMode mode = ThemeMode.light}) => BrookApp(
      theme: ThemeData(brightness: Brightness.light),
      darkTheme: ThemeData(brightness: Brightness.dark),
      themeMode: mode,
      home: Builder(
        builder: (c) {
          ctx = c;
          return const SizedBox();
        },
      ),
    );

    testWidgets('changeThemeMode during boot is applied on mount', (
      tester,
    ) async {
      Brook.changeThemeMode(ThemeMode.dark); // no app yet: kept, no throw
      await tester.pumpWidget(app());
      expect(Theme.of(ctx).brightness, Brightness.dark);
      // Kept until the app passes a different mode, like a call after mount.
      await tester.pumpWidget(app());
      expect(Theme.of(ctx).brightness, Brightness.dark);
      await tester.pumpWidget(app(mode: ThemeMode.system));
      await tester.pumpWidget(app(mode: ThemeMode.light));
      await tester.pumpAndSettle(); // the theme animates
      expect(Theme.of(ctx).brightness, Brightness.light);
    });

    testWidgets('changeTheme during boot is applied on mount', (tester) async {
      Brook.changeTheme(
        ThemeData(
          brightness: Brightness.light,
          primaryColor: const Color(0xFF123456),
        ),
      );
      await tester.pumpWidget(app());
      expect(Theme.of(ctx).primaryColor, const Color(0xFF123456));
    });

    testWidgets('a change between an unmount and a remount is kept', (
      tester,
    ) async {
      await tester.pumpWidget(app());
      await tester.pumpWidget(const SizedBox());
      Brook.changeThemeMode(ThemeMode.dark);
      await tester.pumpWidget(app());
      expect(Theme.of(ctx).brightness, Brightness.dark);
    });

    testWidgets('Brook.reset forgets a kept change', (tester) async {
      Brook.changeThemeMode(ThemeMode.dark);
      Brook.reset();
      await tester.pumpWidget(app());
      expect(Theme.of(ctx).brightness, Brightness.light);
    });
  });
}

class _Hi extends StatelessWidget {
  const _Hi();
  @override
  Widget build(BuildContext context) => Text('hi'.tr);
}
