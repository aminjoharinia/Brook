// Dependencies and routes: lifetimes of Dep handles used on pages, in
// dialogs and in page bindings.
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxy_core/fluxy_core.dart';
import 'package:fluxy_nav/fluxy_nav.dart';
import 'package:fluxy_state/fluxy_state.dart';
import 'package:material_ui/material_ui.dart';

class Counter extends FluxyController {
  Counter([this.n = 0]);
  final int n;
  final count = 0.obs;
  int inits = 0;
  int readies = 0;
  int closes = 0;
  bool workerDisposed = false;

  @override
  void onInit() {
    super.onInit();
    inits++;
    own(ever(count, (_) {}));
    onDispose(() => workerDisposed = true);
  }

  @override
  void onReady() => readies++;

  @override
  void onClose() {
    closes++;
    super.onClose();
  }
}

class PageCtrl extends FluxyController {
  int closes = 0;
  @override
  void onClose() {
    closes++;
    super.onClose();
  }
}

/// App-wide: built on first use, kept.
final counter = Dep(() => Counter());

/// Page-owned: registered by the page's binding.
final pageCtrl = Dep(() => PageCtrl());

class UsesCounter extends StatelessWidget {
  const UsesCounter({super.key});
  @override
  Widget build(BuildContext context) {
    final c = counter.of(context);
    return Scaffold(body: Obx(() => Text('count ${c.count.value}')));
  }
}

class ShowsPageCtrl extends StatelessWidget {
  const ShowsPageCtrl({super.key});
  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Text('page ${pageCtrl.of(context).closes}'));
}

class RegisterBinding extends Binding {
  @override
  void dependencies() => pageCtrl.register();
}

class PutBinding extends Binding {
  @override
  void dependencies() => pageCtrl.put(PageCtrl());
}

Widget app({String home = '/'}) => FluxyApp(
  initialRoute: home,
  getPages: [
    FluxyPage(name: '/', page: () => const UsesCounter()),
    FluxyPage(
      name: '/plain',
      page: () => const Scaffold(body: Text('plain')),
    ),
    FluxyPage(name: '/uses', page: () => const UsesCounter()),
    FluxyPage(
      name: '/bound',
      binding: RegisterBinding(),
      page: () => const ShowsPageCtrl(),
    ),
    FluxyPage(
      name: '/put-bound',
      binding: PutBinding(),
      page: () => const ShowsPageCtrl(),
    ),
  ],
);

void main() {
  tearDown(Fluxy.reset);

  group('lifecycle', () {
    testWidgets(
      'onInit once, onReady after the frame, own() disposed on delete',
      (t) async {
        await t.pumpWidget(app(home: '/plain'));
        await t.pumpAndSettle();
        final c = counter();
        expect(c.inits, 1);
        expect(c.readies, 0);
        await t.pump();
        expect(c.readies, 1);
        expect(counter(), same(c));
        expect(c.inits, 1);
        counter.delete();
        expect(c.closes, 1);
        expect(c.workerDisposed, isTrue);
        expect(c.isClosed, isTrue);
        counter.delete();
        expect(c.closes, 1);
      },
    );
  });

  group('page bindings', () {
    testWidgets('register: the page closes its instance when it goes', (
      t,
    ) async {
      await t.pumpWidget(app(home: '/plain'));
      await t.pumpAndSettle();
      Fluxy.toNamed('/bound');
      await t.pumpAndSettle();
      expect(find.text('page 0'), findsOneWidget);
      final c = pageCtrl();
      Fluxy.back();
      await t.pumpAndSettle();
      expect(c.closes, 1);
      expect(pageCtrl.isRegistered, isFalse);
    });

    testWidgets('put: lives as long as the page', (t) async {
      await t.pumpWidget(app(home: '/plain'));
      await t.pumpAndSettle();
      Fluxy.toNamed('/put-bound');
      await t.pumpAndSettle();
      final c = pageCtrl();
      Fluxy.back();
      await t.pumpAndSettle();
      expect(c.closes, 1);
      expect(pageCtrl.isRegistered, isFalse);
    });
  });

  group('an app-wide handle lives as long as the app', () {
    testWidgets('first used on a page that is popped', (t) async {
      await t.pumpWidget(app(home: '/plain'));
      await t.pumpAndSettle();
      Fluxy.toNamed('/uses');
      await t.pumpAndSettle();
      final c = counter();
      Fluxy.back();
      await t.pumpAndSettle();
      expect(c.isClosed, isFalse);
      expect(counter(), same(c));
    });

    testWidgets('first used inside a dialog', (t) async {
      await t.pumpWidget(app(home: '/plain'));
      await t.pumpAndSettle();
      Fluxy.dialog(
        Builder(builder: (context) => Text('n ${counter.of(context).n}')),
      );
      await t.pumpAndSettle();
      final c = counter();
      Fluxy.back();
      await t.pumpAndSettle();
      expect(c.isClosed, isFalse);
      expect(c.workerDisposed, isFalse);
    });

    testWidgets('first used on the root page, then offAllNamed', (t) async {
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      final c = counter();
      Fluxy.offAllNamed('/plain');
      await t.pumpAndSettle();
      expect(c.isClosed, isFalse);
      Fluxy.offAllNamed('/');
      await t.pumpAndSettle();
      expect(counter(), same(c));
      c.count.value++;
      await t.pump();
      expect(find.text('count 1'), findsOneWidget);
    });
  });
}
