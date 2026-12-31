import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// `snackbarStyle:` of the app and `Brook.snackbarStyle`.
void main() {
  tearDown(Brook.reset);

  const gradient = LinearGradient(colors: [Colors.red, Colors.blue]);
  const shadows = [BoxShadow(blurRadius: 3)];
  const full = SnackbarStyle(
    backgroundColor: Color(0xFF000001),
    backgroundGradient: gradient,
    textColor: Color(0xFF000002),
    leftBarIndicatorColor: Color(0xFF000003),
    position: SnackPosition.bottom,
    snackStyle: SnackStyle.grounded,
    margin: EdgeInsets.all(3),
    padding: EdgeInsets.all(21),
    maxWidth: 333,
    borderRadius: 7,
    borderColor: Color(0xFF000004),
    borderWidth: 2,
    boxShadows: shadows,
    barBlur: 4,
    animationDuration: Duration(milliseconds: 300),
    forwardAnimationCurve: Curves.easeIn,
    reverseAnimationCurve: Curves.easeOut,
  );
  const red = SnackbarStyle(backgroundColor: Colors.red);
  const blue = SnackbarStyle(backgroundColor: Colors.blue);

  Future<void> pumpApp(WidgetTester tester, [SnackbarStyle? style]) async {
    await tester.pumpWidget(
      BrookApp(snackbarStyle: style, home: const Scaffold()),
    );
    await tester.pumpAndSettle();
  }

  /// Shows one with [show], and gives what it was made with.
  Future<BrookSnackBar> shown(WidgetTester tester, void Function() show) async {
    show();
    await tester.pumpAndSettle();
    final bar = tester.widget<BrookSnackBar>(find.byType(BrookSnackBar));
    Brook.closeAllSnackbars();
    await tester.pumpAndSettle();
    return bar;
  }

  void snackbar() => Brook.snackbar('title', 'message', duration: null);
  void rawSnackbar() =>
      Brook.rawSnackbar(title: 'title', message: 'message', duration: null);

  /// All that a style can set.
  List<Object?> look(BrookSnackBar bar) => [
    bar.backgroundColor,
    bar.backgroundGradient,
    bar.leftBarIndicatorColor,
    bar.snackPosition,
    bar.snackStyle,
    bar.margin,
    bar.padding,
    bar.maxWidth,
    bar.borderRadius,
    bar.borderColor,
    bar.borderWidth,
    bar.boxShadows,
    bar.barBlur,
    bar.animationDuration,
    bar.forwardAnimationCurve,
    bar.reverseAnimationCurve,
  ];
  final fullLook = [
    full.backgroundColor,
    gradient,
    full.leftBarIndicatorColor,
    full.position,
    full.snackStyle,
    full.margin,
    full.padding,
    full.maxWidth,
    full.borderRadius,
    full.borderColor,
    full.borderWidth,
    shadows,
    full.barBlur,
    full.animationDuration,
    full.forwardAnimationCurve,
    full.reverseAnimationCurve,
  ];

  Color? colorOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!.color;

  testWidgets('without a style: the look from before', (tester) async {
    await pumpApp(tester);
    expect(Brook.snackbarStyle, isNull);
    expect(look(await shown(tester, snackbar)), [
      Colors.grey.withValues(alpha: 0.2),
      null,
      null,
      SnackPosition.top,
      SnackStyle.floating,
      const EdgeInsets.symmetric(horizontal: 10),
      const EdgeInsets.all(16),
      null,
      15.0,
      null,
      1.0,
      null,
      7.0,
      const Duration(seconds: 1),
      Curves.easeOutCirc,
      Curves.easeOutCirc,
    ]);
    expect(look(await shown(tester, rawSnackbar)), [
      const Color(0xFF303030),
      null,
      null,
      SnackPosition.bottom,
      SnackStyle.floating,
      EdgeInsets.zero,
      const EdgeInsets.all(16),
      null,
      0.0,
      null,
      1.0,
      null,
      0.0,
      const Duration(seconds: 1),
      Curves.easeOutCirc,
      Curves.easeOutCirc,
    ]);
    rawSnackbar();
    await tester.pumpAndSettle();
    expect(colorOf(tester, 'title'), Colors.white);
    expect(colorOf(tester, 'message'), Colors.white);
  });

  for (final (name, show) in [
    ('snackbar', snackbar),
    ('rawSnackbar', rawSnackbar),
  ]) {
    testWidgets('$name takes everything in the style', (tester) async {
      await pumpApp(tester, full);
      show();
      await tester.pumpAndSettle();
      expect(look(tester.widget(find.byType(BrookSnackBar))), fullLook);
      expect(colorOf(tester, 'title'), full.textColor);
      expect(colorOf(tester, 'message'), full.textColor);
    });
  }

  testWidgets('what neither names stays as each has it', (tester) async {
    await pumpApp(tester, red);
    final bar = await shown(tester, snackbar);
    final raw = await shown(tester, rawSnackbar);
    expect(
      (bar.backgroundColor, raw.backgroundColor),
      (Colors.red, Colors.red),
    );
    expect((bar.borderRadius, raw.borderRadius), (15, 0));
    expect(
      (bar.snackPosition, raw.snackPosition),
      (SnackPosition.top, SnackPosition.bottom),
    );
  });

  testWidgets('a call wins over the style', (tester) async {
    await pumpApp(tester, full);
    final other = [
      const Color(0xFF000011),
      const LinearGradient(colors: [Colors.green, Colors.pink]),
      const Color(0xFF000013),
      SnackPosition.top,
      SnackStyle.floating,
      const EdgeInsets.all(5),
      const EdgeInsets.all(23),
      222.0,
      9.0,
      const Color(0xFF000014),
      3.0,
      const [BoxShadow(blurRadius: 9)],
      6.0,
      const Duration(milliseconds: 200),
      Curves.linear,
      Curves.decelerate,
    ];
    for (final raw in [false, true]) {
      final show = raw ? Brook.rawSnackbar : Brook.snackbar;
      final bar = await shown(
        tester,
        () => Function.apply(show, raw ? [] : ['title', 'message'], {
          if (raw) #message: 'message',
          #duration: null,
          #backgroundColor: other[0],
          #backgroundGradient: other[1],
          #leftBarIndicatorColor: other[2],
          #snackPosition: other[3],
          #snackStyle: other[4],
          #margin: other[5],
          #padding: other[6],
          #maxWidth: other[7],
          #borderRadius: other[8],
          #borderColor: other[9],
          #borderWidth: other[10],
          #boxShadows: other[11],
          #barBlur: other[12],
          #animationDuration: other[13],
          #forwardAnimationCurve: other[14],
          #reverseAnimationCurve: other[15],
        }),
      );
      expect(look(bar), other, reason: 'raw: $raw');
    }

    Brook.snackbar('title', 'a', colorText: Colors.green, duration: null);
    await tester.pumpAndSettle();
    expect(colorOf(tester, 'a'), Colors.green);
    Brook.closeAllSnackbars();
    await tester.pumpAndSettle();
    Brook.rawSnackbar(message: 'b', textColor: Colors.pink, duration: null);
    await tester.pumpAndSettle();
    expect(colorOf(tester, 'b'), Colors.pink);
  });

  testWidgets('a color in a call shows, not the gradient of the style', (
    tester,
  ) async {
    await pumpApp(tester, full);
    for (final show in [
      () => Brook.snackbar(
        't',
        'm',
        backgroundColor: Colors.green,
        duration: null,
      ),
      () => Brook.rawSnackbar(
        message: 'm',
        backgroundColor: Colors.green,
        duration: null,
      ),
    ]) {
      final bar = await shown(tester, show);
      expect(
        (bar.backgroundColor, bar.backgroundGradient),
        (Colors.green, null),
      );
    }
  });

  testWidgets('a gradient is not faded by the background color', (
    tester,
  ) async {
    await pumpApp(tester);
    for (final form in [null, Form(child: const Text('message'))]) {
      // The color of Brook.snackbar is see-through: it made the gradient so.
      Brook.snackbar(
        'title',
        'message',
        backgroundGradient: gradient,
        userInputForm: form,
        duration: null,
      );
      await tester.pumpAndSettle();
      final box = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(BrookSnackBar),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .singleWhere((decoration) => decoration.gradient != null);
      expect((box.gradient, box.color), (gradient, null));
      Brook.closeAllSnackbars();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a BrookSnackBar of your own does not use it', (tester) async {
    await pumpApp(tester, full);
    final bar = await shown(
      tester,
      () => Brook.showSnackbar(const BrookSnackBar(message: 'message')),
    );
    expect(bar.backgroundColor, const Color(0xFF303030));
    expect(bar.borderRadius, 0);
  });

  testWidgets('Brook.snackbarStyle is for the next ones', (tester) async {
    await pumpApp(tester, red);
    snackbar();
    await tester.pumpAndSettle();
    Brook.snackbarStyle = blue;
    await tester.pumpAndSettle();
    BrookSnackBar open() => tester.widget(find.byType(BrookSnackBar));
    expect(open().backgroundColor, Colors.red);
    Brook.closeAllSnackbars();
    await tester.pumpAndSettle();

    expect((await shown(tester, snackbar)).backgroundColor, Colors.blue);
    Brook.snackbarStyle = null;
    expect(
      (await shown(tester, rawSnackbar)).backgroundColor,
      const Color(0xFF303030),
    );
    expect(Brook.snackbarStyle, isNull);
  });

  testWidgets('a rebuilt app: only another style replaces a set one', (
    tester,
  ) async {
    await pumpApp(tester, red);
    Brook.snackbarStyle = full;
    // Equal, though not the same object.
    // ignore: prefer_const_constructors
    await pumpApp(tester, SnackbarStyle(backgroundColor: Colors.red));
    expect(Brook.snackbarStyle, full);
    await pumpApp(tester, blue);
    expect(Brook.snackbarStyle, blue);
    await pumpApp(tester);
    expect(Brook.snackbarStyle, isNull);
  });

  testWidgets('BrookCupertinoApp and the .router constructors', (tester) async {
    final pages = [BrookPage(name: '/', page: () => const SizedBox())];
    for (final app in [
      BrookCupertinoApp(snackbarStyle: red, home: const SizedBox()),
      BrookCupertinoApp.router(snackbarStyle: red, getPages: pages),
      BrookApp.router(snackbarStyle: red, getPages: pages),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect((await shown(tester, snackbar)).backgroundColor, Colors.red);
    }
  });
}
