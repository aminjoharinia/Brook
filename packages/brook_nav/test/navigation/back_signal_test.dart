import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'utils/stack.dart';

/// Since Android 13 the system closes the app on back by itself, unless the
/// app said before that it wants the press
/// (`SystemNavigator.setFrameworkHandlesBack`).
void main() {
  tearDown(Brook.reset);

  /// What the system was last told; null when nothing.
  bool? wantsBack;
  late GlobalKey<ScaffoldState> scaffold;

  Widget withDrawer(Widget body) => Scaffold(
    key: scaffold,
    drawer: const Drawer(child: Text('drawer')),
    body: body,
  );

  Future<void> pump(
    WidgetTester t,
    List<BrookPage> pages, {
    String? initialRoute,
  }) async {
    wantsBack = null;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          wantsBack = call.arguments as bool;
        }
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpWidget(
      BrookApp.router(getPages: pages, initialRoute: initialRoute),
    );
    await t.pumpAndSettle();
  }

  setUp(() => scaffold = GlobalKey<ScaffoldState>());

  final android = TargetPlatformVariant.only(TargetPlatform.android);

  testWidgets('an open drawer on the first page wants back', (t) async {
    await pump(t, [
      BrookPage(name: '/', page: () => withDrawer(const Text('root'))),
    ]);
    expect(wantsBack, isFalse);
    scaffold.currentState!.openDrawer();
    await t.pumpAndSettle();
    expect(wantsBack, isTrue);

    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('drawer'), findsNothing);
    expect(wantsBack, isFalse); // the next one closes the app

    // Closed by a tap beside it.
    scaffold.currentState!.openDrawer();
    await t.pumpAndSettle();
    expect(wantsBack, isTrue);
    scaffold.currentState!.closeDrawer();
    await t.pumpAndSettle();
    expect(wantsBack, isFalse);
  }, variant: android);

  testWidgets('also when a page opened from it is gone again', (t) async {
    await pump(t, [
      BrookPage(name: '/', page: () => withDrawer(const Text('root'))),
      BrookPage(name: '/settings', page: () => const Text('settings')),
    ]);
    scaffold.currentState!.openDrawer();
    await t.pumpAndSettle();
    Brook.toNamed('/settings');
    await t.pumpAndSettle();
    expect(wantsBack, isTrue);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(stackNames(), ['/']);
    expect(find.text('drawer'), findsOneWidget);
    expect(wantsBack, isTrue);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('drawer'), findsNothing);
    expect(wantsBack, isFalse);
  }, variant: android);

  testWidgets('nested pages: the history wants back, not each navigator', (
    t,
  ) async {
    await pump(t, initialRoute: '/home/feed', [
      BrookPage(
        name: '/home',
        participatesInRootNavigator: true,
        page: () => const BrookRouterOutlet(parent: '/home'),
        children: [
          BrookPage(name: '/feed', page: () => const Text('feed')),
          BrookPage(name: '/edit', page: () => withDrawer(const Text('edit'))),
        ],
      ),
    ]);
    expect(wantsBack, isFalse);
    Brook.toNamed('/home/edit');
    await t.pumpAndSettle();
    expect(stackNames(), ['/home/feed', '/home/edit']);
    expect(wantsBack, isTrue);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(stackNames(), ['/home/feed']);
    expect(wantsBack, isFalse);

    // A drawer in a nested page.
    Brook.offAllNamed('/home/edit');
    await t.pumpAndSettle();
    expect(wantsBack, isFalse);
    scaffold.currentState!.openDrawer();
    await t.pumpAndSettle();
    expect(wantsBack, isTrue);
  }, variant: android);
}
