import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

void main() {
  testWidgets("test if Brook.isSnackbarOpen works with Brook.snackbar", (
    tester,
  ) async {
    await tester.pumpWidget(
      BrookApp(
        popGesture: true,
        home: ElevatedButton(
          child: const Text('Open Snackbar'),
          onPressed: () {
            Brook.snackbar(
              'title',
              "message",
              duration: const Duration(seconds: 1),
              mainButton: TextButton(
                onPressed: () {},
                child: const Text('button'),
              ),
              isDismissible: false,
            );
          },
        ),
      ),
    );

    await tester.pump();

    expect(Brook.isSnackbarOpen, false);
    await tester.tap(find.text('Open Snackbar'));

    expect(Brook.isSnackbarOpen, true);
    await tester.pump(const Duration(seconds: 1));
    expect(Brook.isSnackbarOpen, false);
  });

  testWidgets("Brook.rawSnackbar test", (tester) async {
    await tester.pumpWidget(
      BrookApp(
        popGesture: true,
        home: ElevatedButton(
          child: const Text('Open Snackbar'),
          onPressed: () {
            Brook.rawSnackbar(
              title: 'title',
              message: "message",
              onTap: (_) {},
              shouldIconPulse: true,
              icon: const Icon(Icons.alarm),
              showProgressIndicator: true,
              duration: const Duration(seconds: 1),
              isDismissible: true,
              leftBarIndicatorColor: Colors.amber,
              overlayBlur: 1.0,
            );
          },
        ),
      ),
    );

    await tester.pump();

    expect(Brook.isSnackbarOpen, false);
    await tester.tap(find.text('Open Snackbar'));

    expect(Brook.isSnackbarOpen, true);
    await tester.pump(const Duration(seconds: 1));
    expect(Brook.isSnackbarOpen, false);
  });

  testWidgets("test snackbar queue", (tester) async {
    const messageOne = Text('title');

    const messageTwo = Text('titleTwo');

    await tester.pumpWidget(
      BrookApp(
        popGesture: true,
        home: ElevatedButton(
          child: const Text('Open Snackbar'),
          onPressed: () {
            Brook.rawSnackbar(
              messageText: messageOne,
              duration: const Duration(seconds: 1),
            );
            Brook.rawSnackbar(
              messageText: messageTwo,
              duration: const Duration(seconds: 1),
            );
          },
        ),
      ),
    );

    await tester.pump();

    expect(Brook.isSnackbarOpen, false);
    await tester.tap(find.text('Open Snackbar'));
    expect(Brook.isSnackbarOpen, true);

    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('title'), findsOneWidget);
    expect(find.text('titleTwo'), findsNothing);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('title'), findsNothing);
    expect(find.text('titleTwo'), findsOneWidget);
    Brook.closeAllSnackbars();
    await tester.pumpAndSettle();
  });

  testWidgets("test snackbar dismissible", (tester) async {
    const dismissDirection = DismissDirection.down;
    const snackBarTapTarget = Key('snackbar-tap-target');

    const BrookSnackBar getBar = BrookSnackBar(
      key: ValueKey('dismissible'),
      message: 'bar1',
      duration: Duration(seconds: 2),
      isDismissible: true,
      snackPosition: SnackPosition.bottom,
      dismissDirection: dismissDirection,
    );

    await tester.pumpWidget(
      BrookApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return Column(
                children: <Widget>[
                  GestureDetector(
                    key: snackBarTapTarget,
                    onTap: () {
                      Brook.showSnackbar(getBar);
                    },
                    behavior: HitTestBehavior.opaque,
                    child: const SizedBox(height: 100.0, width: 100.0),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    await tester.pump();

    expect(Brook.isSnackbarOpen, false);
    expect(find.text('bar1'), findsNothing);

    await tester.tap(find.byKey(snackBarTapTarget));
    await tester.pumpAndSettle();

    expect(Brook.isSnackbarOpen, true);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byWidget(getBar), findsOneWidget);
    await tester.ensureVisible(find.byWidget(getBar));
    await tester.drag(find.byType(Dismissible), const Offset(0.0, 50.0));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    expect(Brook.isSnackbarOpen, false);
  });

  testWidgets("test snackbar onTap", (tester) async {
    const dismissDirection = DismissDirection.vertical;
    const snackBarTapTarget = Key('snackbar-tap-target');
    var counter = 0;

    late final BrookSnackBar getBar;

    late final SnackbarController getBarController;

    await tester.pumpWidget(
      BrookApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return Column(
                children: <Widget>[
                  GestureDetector(
                    key: snackBarTapTarget,
                    onTap: () {
                      getBar = BrookSnackBar(
                        message: 'bar1',
                        onTap: (_) {
                          counter++;
                        },
                        duration: const Duration(seconds: 2),
                        isDismissible: true,
                        dismissDirection: dismissDirection,
                      );
                      getBarController = Brook.showSnackbar(getBar);
                    },
                    behavior: HitTestBehavior.opaque,
                    child: const SizedBox(height: 100.0, width: 100.0),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(Brook.isSnackbarOpen, false);
    expect(find.text('bar1'), findsNothing);

    await tester.tap(find.byKey(snackBarTapTarget));
    await tester.pumpAndSettle();

    expect(Brook.isSnackbarOpen, true);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byWidget(getBar), findsOneWidget);
    await tester.ensureVisible(find.byWidget(getBar));
    await tester.tap(find.byWidget(getBar));
    expect(counter, 1);
    await tester.pump(const Duration(milliseconds: 3000));
    await getBarController.close(withAnimations: false);
  });

  testWidgets("Brook test actions and icon", (tester) async {
    const icon = Icon(Icons.alarm);
    final action = TextButton(onPressed: () {}, child: const Text('button'));

    late final BrookSnackBar getBar;

    await tester.pumpWidget(const BrookApp(home: Scaffold()));

    await tester.pump();

    expect(Brook.isSnackbarOpen, false);
    expect(find.text('bar1'), findsNothing);

    getBar = BrookSnackBar(
      message: 'bar1',
      icon: icon,
      mainButton: action,
      leftBarIndicatorColor: Colors.yellow,
      showProgressIndicator: true,
      // maxWidth: 100,
      borderColor: Colors.red,
      duration: const Duration(seconds: 1),
      isDismissible: false,
    );
    Brook.showSnackbar(getBar);

    expect(Brook.isSnackbarOpen, true);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byWidget(getBar), findsOneWidget);
    expect(find.byWidget(icon), findsOneWidget);
    expect(find.byWidget(action), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));

    expect(Brook.isSnackbarOpen, false);
  });
}
