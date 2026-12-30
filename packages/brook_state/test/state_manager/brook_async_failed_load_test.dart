// A failed AsyncComputed load is tried again later, and `future` waits for a
// load that is still in its debounce.
import 'package:brook_state/brook_state.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const stale = Duration(seconds: 30);

  /// A loader that counts its runs and fails while [offline].
  var loads = 0;
  var offline = false;
  Future<int> load(AsyncRef ref) async {
    loads++;
    if (offline) throw 'offline';
    return loads;
  }

  setUp(() {
    loads = 0;
    offline = false;
  });

  group('a failed load', () {
    test('staleTime: data kept by a failed reload still goes stale', () {
      fakeAsync((async) {
        final data = AsyncComputed(load, staleTime: stale)..value;
        async.flushMicrotasks();
        offline = true;
        data.reload();
        async.flushMicrotasks();
        expect(data.peek, isA<ErrorStatus<int>>());
        expect(data.peek.data, 1);
        offline = false;

        async.elapse(const Duration(seconds: 29));
        data.value;
        expect(loads, 2, reason: 'not stale yet');
        async.elapse(const Duration(seconds: 2));
        expect(data.value.isRefreshing, isTrue);
        async.flushMicrotasks();
        expect(data.peek.data, 3);
        data.close();
      });
    });

    test('staleTime: a failed first load is tried again by a later read', () {
      fakeAsync((async) {
        offline = true;
        final data = AsyncComputed(load, staleTime: stale)..value;
        async.flushMicrotasks();
        offline = false;
        async.elapse(const Duration(seconds: 31));
        data.value;
        async.flushMicrotasks();
        expect(data.peek, const SuccessStatus(2));
        data.close();
      });
    });

    test('is tried again by the next first listener, not by a read', () {
      fakeAsync((async) {
        offline = true;
        final data = AsyncComputed(load);
        final stop = data.addListener(() {});
        async.flushMicrotasks();
        // Another listener finds the error on screen.
        data.addListener(() {})();
        expect(loads, 1);
        stop();

        expect(data.value, isA<ErrorStatus<int>>());
        async.flushMicrotasks();
        expect(loads, 1, reason: 'a read shows the error');

        offline = false;
        data.addListener(() {});
        expect(data.peek, isA<LoadingStatus<int>>());
        async.flushMicrotasks();
        expect(data.peek, const SuccessStatus(2));
        data.close();
      });
    });

    testWidgets('coming back to the screen loads once more', (tester) async {
      offline = true;
      final data = AsyncComputed(load);
      addTearDown(data.close);
      final screen = MaterialApp(
        home: Obx(
          () => data.when(
            loading: () => const Text('loading'),
            success: (n) => Text('data $n'),
            error: (e) => Text('$e'),
          ),
        ),
      );
      await tester.pumpWidget(screen);
      await tester.pump();
      expect(find.text('offline'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(screen);
      expect(find.text('loading'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('offline'), findsOneWidget);
      expect(loads, 2, reason: 'failing again does not loop');

      await tester.pumpWidget(const SizedBox());
      offline = false;
      await tester.pumpWidget(screen);
      await tester.pumpAndSettle();
      expect(find.text('data 3'), findsOneWidget);
    });

    test('of a source does not make a dependent load in a loop', () {
      fakeAsync((async) {
        offline = true;
        final source = AsyncComputed(load);
        var runs = 0;
        final dependent = AsyncComputed((ref) async {
          runs++;
          return await source.future * 10;
        });
        dependent.addListener(() {})();
        async.elapse(const Duration(minutes: 1));
        final before = (loads, runs);
        dependent.addListener(() {});
        async.elapse(const Duration(minutes: 1));
        expect(loads - before.$1, 1);
        expect(runs - before.$2, lessThanOrEqualTo(3));
        expect(dependent.peek, isA<ErrorStatus<int>>());

        offline = false;
        source.reload();
        async.elapse(const Duration(minutes: 1));
        expect(dependent.peek.data, loads * 10);
        dependent.close();
        source.close();
      });
    });
  });

  group('future during a debounce', () {
    late Rx<int> id;
    late AsyncComputed<int> data;
    late void Function() stop;

    void run(void Function(FakeAsync async) body, {Duration? takes}) {
      fakeAsync((async) {
        id = 1.obs;
        data = AsyncComputed((ref) async {
          final now = id.value;
          if (takes != null) await Future<void>.delayed(takes);
          return now * 10;
        }, debounce: const Duration(milliseconds: 300));
        stop = data.addListener(() {});
        body(async);
        data.close();
      });
    }

    test('waits for the load of the new value', () {
      run((async) {
        async.flushMicrotasks();
        id.value = 2;
        int? got;
        data.future.then((v) => got = v);
        async.elapse(const Duration(milliseconds: 299));
        expect(got, isNull);
        async.elapse(const Duration(milliseconds: 2));
        expect(got, 20);
      });
    });

    test('is not given the result of the load before the change', () {
      run((async) {
        async.elapse(const Duration(milliseconds: 50));
        id.value = 2;
        int? got;
        data.future.then((v) => got = v);
        async.elapse(const Duration(milliseconds: 100));
        expect(data.peek, const SuccessStatus(10));
        expect(got, isNull);
        async.elapse(const Duration(seconds: 1));
        expect(got, 20);
      }, takes: const Duration(milliseconds: 100));
    });

    test('completes when the last listener leaves meanwhile', () {
      run((async) {
        async.flushMicrotasks();
        id.value = 2;
        int? got;
        data.future.then((v) => got = v);
        stop();
        async.flushMicrotasks();
        expect(got, 20);
      });
    });
  });
}
