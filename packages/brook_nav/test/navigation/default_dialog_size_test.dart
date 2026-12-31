import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:brook_state/brook_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The content of `Brook.defaultDialog` scrolls when it does not fit: it
/// overflowed, and pushed the buttons off the screen.
void main() {
  tearDown(Brook.reset);

  Future<void> pumpPhone(WidgetTester tester, {double keyboard = 0}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(BrookApp(home: const Scaffold()));
    await tester.pumpAndSettle();
  }

  testWidgets('a long text scrolls, the buttons stay in reach', (tester) async {
    await pumpPhone(tester);
    var confirmed = 0;
    Brook.defaultDialog<void>(
      title: 'Terms',
      middleText: List.filled(400, 'long text').join(' '),
      textConfirm: 'Yes',
      textCancel: 'No',
      onConfirm: () => confirmed++,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Yes'));
    expect(confirmed, 1);
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    expect(Brook.isDialogOpen, false);
  });

  testWidgets('the end of a long content can be reached', (tester) async {
    await pumpPhone(tester);
    var taps = 0;
    Brook.defaultDialog<void>(
      content: Column(
        children: [
          const SizedBox(height: 1000),
          TextButton(onPressed: () => taps++, child: const Text('last')),
        ],
      ),
      textConfirm: 'Yes',
    );
    await tester.pumpAndSettle();
    expect(find.text('last').hitTestable(), findsNothing);
    await tester.ensureVisible(find.text('last'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('last'));
    expect(taps, 1);
    expect(find.text('Yes').hitTestable(), findsOneWidget);
  });

  testWidgets('a form with the keyboard open', (tester) async {
    await pumpPhone(tester, keyboard: 300);
    Brook.defaultDialog<void>(
      content: const Column(
        children: [TextField(), TextField(), TextField(), TextField()],
      ),
      textConfirm: 'Yes',
      textCancel: 'No',
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('Yes')).bottom, lessThan(340));
    expect(find.text('Yes').hitTestable(), findsOneWidget);
  });

  testWidgets('a content with its own scrolling keeps it', (tester) async {
    await pumpPhone(tester);
    Brook.defaultDialog<void>(
      content: SizedBox(
        width: 200,
        height: 150,
        child: ListView(
          children: [
            for (var i = 0; i < 30; i++)
              SizedBox(height: 50, child: Text('$i')),
          ],
        ),
      ),
      textConfirm: 'Yes',
    );
    await tester.pumpAndSettle();
    final yes = tester.getRect(find.text('Yes'));
    await tester.drag(find.text('1'), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsNothing);
    expect(find.text('10'), findsOneWidget);
    expect(tester.getRect(find.text('Yes')), yes);
  });

  // Only a Column takes these: in the scroll view of the dialog they threw.
  for (final (name, wrap) in <(String, Widget Function(Widget))>[
    ('an Expanded', (child) => Expanded(child: child)),
    ('a Flexible', (child) => Flexible(child: child)),
    (
      'an Expanded in a Builder',
      (child) {
        return Builder(builder: (_) => Expanded(child: child));
      },
    ),
    (
      'an Expanded in an Obx',
      (child) {
        final shown = true.obs;
        return Obx(() => Expanded(child: shown.value ? child : const Text('')));
      },
    ),
  ]) {
    testWidgets('$name as the content scrolls itself', (tester) async {
      await pumpPhone(tester);
      var taps = 0;
      Brook.defaultDialog<void>(
        content: wrap(
          SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 1000),
                TextButton(onPressed: () => taps++, child: const Text('last')),
              ],
            ),
          ),
        ),
        textConfirm: 'Yes',
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Yes').hitTestable(), findsOneWidget);
      await tester.ensureVisible(find.text('last'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('last'));
      expect(taps, 1);
    });
  }

  testWidgets('an Expanded with a ListView as the content', (tester) async {
    await pumpPhone(tester);
    Brook.defaultDialog<void>(
      content: Expanded(
        child: SizedBox(
          width: 200,
          child: ListView(
            children: [
              for (var i = 0; i < 30; i++)
                SizedBox(height: 50, child: Text('$i')),
            ],
          ),
        ),
      ),
      textConfirm: 'Yes',
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Yes').hitTestable(), findsOneWidget);
    await tester.drag(find.text('1'), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsNothing);
  });

  testWidgets('an Expanded in an Obx fits again when the keyboard opens', (
    tester,
  ) async {
    await pumpPhone(tester);
    final count = 0.obs;
    Brook.defaultDialog<void>(
      content: Obx(
        () => Expanded(
          child: SizedBox(
            key: const Key('content'),
            width: 200,
            child: Text('${count.value}'),
          ),
        ),
      ),
      textConfirm: 'Yes',
    );
    await tester.pumpAndSettle();
    double height() => tester.getSize(find.byKey(const Key('content'))).height;
    final before = height();
    expect(before, greaterThan(300));

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(height(), closeTo(before - 300, 1));
    expect(tester.getRect(find.text('Yes')).bottom, lessThan(340));

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(height(), before);
    count.value = 1;
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('an Obx that changes between an Expanded and a long content', (
    tester,
  ) async {
    await pumpPhone(tester);
    final loading = true.obs;
    Brook.defaultDialog<void>(
      content: Obx(
        () => loading.value
            ? const Expanded(child: Center(child: Text('loading')))
            : const Column(children: [SizedBox(height: 1000), Text('last')]),
      ),
      textConfirm: 'Yes',
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      expect(find.text('loading').hitTestable(), findsOneWidget);
      loading.value = false;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('last').hitTestable(), findsNothing);
      await tester.ensureVisible(find.text('last'));
      await tester.pumpAndSettle();
      expect(find.text('last').hitTestable(), findsOneWidget);
      expect(find.text('Yes').hitTestable(), findsOneWidget);
      loading.value = true;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
