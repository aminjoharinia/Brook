import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The size of a snackbar when the screen turns or its text is long, and what
/// a screen reader is told.
void main() {
  tearDown(Brook.reset);

  const barColor = Color(0xFFFF0001);
  const background = Color(0xFF00FF01);
  final words = List.filled(30, 'word').join(' ');
  final long = List.filled(1000, 'word').join(' ');

  Future<void> pumpApp(
    WidgetTester tester, {
    Size size = const Size(400, 800),
    TextDirection? textDirection,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BrookApp(textDirection: textDirection, home: const Scaffold()),
    );
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    Brook.closeAllSnackbars();
    await tester.pumpAndSettle();
  }

  final body = find.byWidgetPredicate(
    (w) =>
        w is DecoratedBox &&
        w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).color == background,
  );
  final leftBar = find.byWidgetPredicate(
    (w) => w is ColoredBox && w.color == barColor,
  );
  final blur = find.byType(BackdropFilter);

  for (final direction in TextDirection.values) {
    testWidgets('blur and left bar fit after a turn (${direction.name})', (
      tester,
    ) async {
      await pumpApp(
        tester,
        size: const Size(800, 400),
        textDirection: direction,
      );
      Brook.snackbar(
        'title',
        words,
        backgroundColor: background,
        leftBarIndicatorColor: barColor,
        duration: null,
      );
      await tester.pumpAndSettle();

      void expectFits() {
        final rect = tester.getRect(body);
        expect(tester.getRect(blur), rect);
        final bar = tester.getRect(leftBar);
        expect((bar.top, bar.bottom), (rect.top, rect.bottom));
        expect(bar.width, 5);
        direction == TextDirection.ltr
            ? expect(bar.left, rect.left)
            : expect(bar.right, rect.right);
      }

      expectFits();
      final wide = tester.getSize(body).height;
      tester.view.physicalSize = const Size(300, 800);
      await tester.pumpAndSettle();
      expect(tester.getSize(body).height, greaterThan(wide));
      expectFits();
      tester.view.physicalSize = const Size(800, 400);
      await tester.pumpAndSettle();
      expect(tester.getSize(body).height, wide);
      expectFits();
      await close(tester);
    });
  }

  for (final position in SnackPosition.values) {
    testWidgets('a long text scrolls (${position.name})', (tester) async {
      await pumpApp(tester);
      var undone = 0;
      Brook.snackbar(
        'title',
        long,
        backgroundColor: background,
        snackPosition: position,
        icon: const Icon(Icons.info),
        shouldIconPulse: false,
        mainButton: TextButton(
          onPressed: () => undone++,
          child: const Text('Undo'),
        ),
        duration: null,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(body).top, greaterThanOrEqualTo(0));
      expect(tester.getRect(body).bottom, lessThanOrEqualTo(800));
      await tester.tap(find.text('Undo'));
      expect(undone, 1);

      final top = tester.getRect(find.text(long)).top;
      await tester.dragFrom(const Offset(200, 500), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text(long)).top, lessThan(top - 100));
      await close(tester);
    });
  }

  group('at the bottom, under a status bar of 60', () {
    Future<Rect> show(
      WidgetTester tester, {
      String? message,
      Form? form,
      SnackStyle style = SnackStyle.floating,
      double keyboard = 0,
    }) async {
      tester.view.padding = const FakeViewPadding(top: 60);
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await pumpApp(tester);
      Brook.rawSnackbar(
        message: message,
        userInputForm: form,
        snackStyle: style,
        backgroundColor: background,
        margin: const EdgeInsets.all(10),
        duration: null,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      return tester.getRect(body);
    }

    for (final style in SnackStyle.values) {
      testWidgets('a long text ends below it (${style.name})', (tester) async {
        final rect = await show(tester, message: long, style: style);
        expect((rect.top, rect.bottom), (70, 790));
        // Its color as well, which a grounded one has around it.
        final material = find.ancestor(
          of: body,
          matching: find.byType(Material),
        );
        expect(tester.getRect(material.first).top, 70);
        await close(tester);
      });
    }

    testWidgets('a short one stays as small as it was', (tester) async {
      final rect = await show(tester, message: 'message');
      expect(rect.height, lessThan(60));
      expect(rect.bottom, 790);
      final material = find.ancestor(of: body, matching: find.byType(Material));
      expect(tester.getRect(material.first), rect);
      await close(tester);
    });

    testWidgets('a long form above the keyboard', (tester) async {
      final rect = await show(
        tester,
        keyboard: 300,
        form: Form(
          child: Column(
            children: [
              for (var i = 0; i < 20; i++)
                TextFormField(decoration: InputDecoration(labelText: '$i')),
            ],
          ),
        ),
      );
      expect((rect.top, rect.bottom), (70, 490));
      expect(tester.getRect(find.text('0')).top, greaterThan(70));
      await tester.ensureVisible(find.text('19'));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('19')).bottom, lessThan(490));
      await close(tester);
    });
  });

  for (final (platform, name) in [
    (TargetPlatform.android, 'Android'),
    (TargetPlatform.iOS, 'iOS'),
  ]) {
    testWidgets('a swipe on a text that fits closes it ($name)', (
      tester,
    ) async {
      await tester.pumpWidget(
        BrookApp(
          theme: ThemeData(platform: platform),
          home: const Scaffold(),
        ),
      );
      await tester.pumpAndSettle();
      Brook.snackbar('title', 'message', duration: null);
      await tester.pumpAndSettle();
      await tester.fling(find.text('message'), const Offset(0, -200), 1000);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('message'), findsNothing);
    });
  }

  testWidgets('a centered icon or button does not stretch it', (tester) async {
    await pumpApp(tester);
    Brook.rawSnackbar(
      message: 'message',
      backgroundColor: background,
      icon: const Center(child: Icon(Icons.info)),
      shouldIconPulse: false,
      mainButton: const Center(widthFactor: 1, child: Text('Undo')),
      duration: null,
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(body).height, lessThan(100));
    await close(tester);
  });

  testWidgets('a long one closes with a swipe on its edge', (tester) async {
    await pumpApp(tester);
    Brook.snackbar('title', long, duration: null);
    await tester.pumpAndSettle();
    final left = tester.getRect(find.text(long)).left;
    await tester.flingFrom(Offset(left - 8, 600), const Offset(0, -500), 2000);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text(long), findsNothing);
  });

  testWidgets('a screen reader announces the title and the message', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    Brook.snackbar(
      'title',
      'message',
      mainButton: TextButton(onPressed: () {}, child: const Text('Undo')),
      duration: null,
    );
    await tester.pumpAndSettle();
    // iOS and Android announce the label of the live region itself.
    expect(
      tester.getSemantics(find.text('message')),
      isSemantics(isLiveRegion: true, label: 'title\nmessage'),
    );
    // The button is still one of its own.
    expect(
      tester.getSemantics(find.text('Undo')),
      isSemantics(isButton: true, isLiveRegion: false, label: 'Undo'),
    );
    await close(tester);
    handle.dispose();
  });
}
