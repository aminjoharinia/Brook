// Dep handles, scopes and overrides.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_state/brook_state.dart';

class C extends BrookController {
  C([this.n = 0]);
  final int n;
  int closes = 0;
  @override
  void onClose() {
    closes++;
    super.onClose();
  }
}

class S extends BrookService {
  int closes = 0;
  @override
  void onClose() => closes++;
}

abstract class Api {
  String get();
}

class RealApi implements Api {
  @override
  String get() => 'real';
}

class FakeApi implements Api {
  @override
  String get() => 'fake';
}

final counter = Dep(() => C(1), name: 'counter');
final other = Dep(() => C(2), name: 'other');
final pinned = Dep(() => C(3), permanent: true);
final service = Dep(() => S());
final api = Dep<Api>(() => RealApi());

/// Shows `counter.of(context)`.
class ShowsCounter extends StatelessWidget {
  const ShowsCounter({super.key});
  @override
  Widget build(BuildContext context) =>
      Text('n ${counter.of(context).n}', textDirection: TextDirection.ltr);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(Brook.resetInstance);

  group('a handle', () {
    test('built on first call, started, kept; each handle is its own key', () {
      final a = counter();
      expect(a.n, 1);
      expect(a.initialized, isTrue);
      expect(counter(), same(a));
      expect(other().n, 2);
    });

    test('the handle type can be an interface', () {
      expect(api().get(), 'real');
    });

    test('delete closes and keeps the builder; force removes it', () {
      final a = counter();
      expect(counter.delete(), isTrue);
      expect(a.closes, 1);
      expect(counter.isRegistered, isTrue);
      final b = counter();
      expect(identical(b, a), isFalse);
      expect(b.initialized, isTrue);
      counter.delete(force: true);
      expect(counter.isRegistered, isFalse);
    });

    test('put replaces and closes the old instance', () {
      final a = counter();
      final b = counter.put(C(3));
      expect(a.closes, 1);
      expect(counter(), same(b));
      expect(b.initialized, isTrue);
    });

    test('the same instance put twice is kept, not closed', () {
      final c = counter.put(C(4));
      counter.put(c);
      expect(c.closes, 0);
    });

    test('register is ignored when registered in the scope already', () {
      counter.put(C(5));
      counter.register();
      expect(counter().n, 5);
    });

    test('permanent needs force', () {
      final c = pinned();
      expect(pinned.delete(), isFalse);
      expect(c.closes, 0);
      expect(pinned.delete(force: true), isTrue);
      expect(c.closes, 1);
    });

    test('a BrookService needs force', () {
      final s = service();
      expect(service.delete(), isFalse);
      expect(s.closes, 0);
      expect(service.delete(force: true), isTrue);
      expect(s.closes, 1);
    });

    test('reset closes every instance, newest first', () {
      final order = <int>[];
      counter().onDispose(() => order.add(1));
      other().onDispose(() => order.add(2));
      final s = service();
      Brook.resetInstance();
      expect(order, [2, 1]);
      expect(s.closes, 1);
      expect(counter.isRegistered, isFalse);
    });
  });

  group('scopes', () {
    test('register in a scope gives that scope its own instance', () {
      final appWide = counter();
      final scope = BrookScope(name: 'page');
      scope.run(counter.register);
      final pageOne = counter();
      expect(identical(pageOne, appWide), isFalse);
      scope.close();
      expect(pageOne.closes, 1);
      expect(counter(), same(appWide));
    });

    test('a builder that registers does so in its own scope', () {
      final scope = BrookScope(name: 'page');
      final outer = Dep(() {
        other.put(C(7));
        return C();
      });
      scope.run(outer.register);
      outer();
      expect(scope.local(other), isNotNull);
      scope.close();
      expect(other.isRegistered, isFalse);
    });

    test('entryOf looks in the parents, not in sibling scopes', () {
      final a = BrookScope(name: 'a');
      final b = BrookScope(name: 'b');
      a.run(() => counter.put(C(1)));
      expect(b.entryOf(counter), isNull);
      final child = BrookScope(name: 'child', parent: a);
      expect(child.entryOf(counter), isNotNull);
      a.close();
      b.close();
      child.close();
    });

    test('a closed scope refuses registrations', () {
      final scope = BrookScope(name: 'gone')..close();
      expect(() => scope.run(counter.register), throwsStateError);
    });

    testWidgets('DependencyScope registers for its subtree and closes it', (
      t,
    ) async {
      final show = ValueNotifier(true);
      C? seen;
      await t.pumpWidget(
        ValueListenableBuilder<bool>(
          valueListenable: show,
          builder: (_, on, _) => on
              ? DependencyScope(
                  dependencies: () => counter.put(C(9)),
                  child: Builder(
                    builder: (context) {
                      seen = counter.of(context);
                      return const SizedBox();
                    },
                  ),
                )
              : const SizedBox(),
        ),
      );
      expect(seen!.n, 9);
      show.value = false;
      await t.pump();
      expect(seen!.closes, 1);
      expect(counter.isRegistered, isFalse);
    });

    testWidgets('of(context) reads its own scope, never a sibling\'s', (
      t,
    ) async {
      await t.pumpWidget(
        Column(
          textDirection: TextDirection.ltr,
          children: [
            DependencyScope(
              dependencies: () => counter.put(C(10)),
              child: const ShowsCounter(),
            ),
            DependencyScope(
              dependencies: () => counter.put(C(20)),
              child: const ShowsCounter(),
            ),
            // Nothing above it has the handle: the root's, built on demand.
            const ShowsCounter(),
          ],
        ),
      );
      expect(find.text('n 10'), findsOneWidget);
      expect(find.text('n 20'), findsOneWidget);
      expect(find.text('n 1'), findsOneWidget);
      expect(BrookScope.root.local(counter), isNotNull);
    });
  });

  group('overrides', () {
    test('an override wins over every registration until cleared', () {
      api();
      api.overrideWith(FakeApi());
      expect(api().get(), 'fake');
      Brook.clearOverrides();
      expect(api().get(), 'real');
    });

    test('reset closes the override and drops it', () {
      final fake = counter.overrideWith(C(42));
      expect(counter().n, 42);
      Brook.resetInstance();
      expect(fake.closes, 1);
      expect(counter().n, 1);
    });

    testWidgets('of(context) sees the override too', (t) async {
      counter.overrideWith(C(42));
      await t.pumpWidget(
        DependencyScope(
          dependencies: () => counter.put(C(10)),
          child: const ShowsCounter(),
        ),
      );
      expect(find.text('n 42'), findsOneWidget);
    });
  });
}
