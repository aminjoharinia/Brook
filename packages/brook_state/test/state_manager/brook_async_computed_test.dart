import 'dart:async';

import 'package:brook_state/brook_state.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps [rx] listened to (like an `Obx` would); returns the remover.
void Function() listen(AsyncComputed<Object?> rx) => rx.addListener(() {});

void main() {
  group('BrookStatus helpers', () {
    test('when: refresh keeps data by default, skipError, empty', () {
      String build(
        BrookStatus<int> s, {
        bool skipLoadingOnRefresh = true,
        bool skipError = false,
      }) => s.when(
        loading: () => 'loading',
        success: (d) => 'data $d',
        error: (e) => 'error $e',
        skipLoadingOnRefresh: skipLoadingOnRefresh,
        skipError: skipError,
      );
      expect(build(const LoadingStatus()), 'loading');
      expect(build(const LoadingStatus.withData(1)), 'data 1');
      expect(
        build(const LoadingStatus.withData(1), skipLoadingOnRefresh: false),
        'loading',
      );
      expect(build(const ErrorStatus.withData('x', 1)), 'error x');
      expect(
        build(const ErrorStatus.withData('x', 1), skipError: true),
        'data 1',
      );
      expect(build(const ErrorStatus('x'), skipError: true), 'error x');
      expect(build(const EmptyStatus()), 'loading');
      expect(
        const EmptyStatus<int>().when(
          loading: () => 'l',
          success: (_) => 's',
          error: (_) => 'e',
          empty: () => 'none',
        ),
        'none',
      );
    });

    test('maybeWhen, whenData, requireData, guard', () async {
      expect(
        const SuccessStatus(2)
            .maybeWhen(success: (d) => 'd$d', orElse: () => 'other'),
        'd2',
      );
      expect(
        const LoadingStatus<int>().maybeWhen(orElse: () => 'other'),
        'other',
      );

      expect(
        const LoadingStatus.withData(2).whenData((d) => '$d!'),
        const LoadingStatus.withData('2!'),
      );
      expect(
        const ErrorStatus.withData('x', 2).whenData((d) => d * 10),
        const ErrorStatus.withData('x', 20),
      );
      expect(
        const SuccessStatus(1).whenData<int>((_) => throw 'bad').isError,
        isTrue,
      );

      expect(const ErrorStatus.withData('x', 3).requireData, 3);
      expect(() => const ErrorStatus<int>('boom').requireData, throwsA('boom'));
      expect(() => const LoadingStatus<int>().requireData, throwsStateError);

      expect(await BrookStatus.guard(() async => 4), const SuccessStatus(4));
      expect(
        (await BrookStatus.guard<int>(() async => throw 'no')).error,
        'no',
      );
    });
  });

  group('AsyncComputed', () {
    test('lazy: loads on first read, not before', () async {
      var calls = 0;
      final user = AsyncComputed((_) async => ++calls);
      expect(calls, 0);
      expect(user.value, const LoadingStatus<int>());
      expect(calls, 1);
      expect(await user.future, 1);
      expect(user.value, const SuccessStatus(1));
      expect(calls, 1);
      user.close();
    });

    test('reloads when a source read before the first await changes', () async {
      final id = 1.obs;
      final user = AsyncComputed((_) async => 'user ${id.value}');
      final stop = listen(user);
      expect(await user.future, 'user 1');

      id.value = 2;
      // A source change starts from a plain loading status.
      expect(user.value, const LoadingStatus<String>());
      expect(await user.future, 'user 2');
      stop();
      user.close();
    });

    test(
      'keepPreviousData keeps showing the old data on a source change',
      () async {
        final query = 'a'.obs;
        final results = AsyncComputed(
          (_) async => [query.value],
          keepPreviousData: true,
        );
        final stop = listen(results);
        await results.future;
        query.value = 'ab';
        expect(results.value, const LoadingStatus.withData(['a']));
        expect(await results.future, ['ab']);
        stop();
        results.close();
      },
    );

    test('newest load wins; the replaced one is cancelled', () async {
      final id = 1.obs;
      final gates = <int, Completer<String>>{};
      final cancelled = <int>[];
      final user = AsyncComputed((ref) {
        final key = id.value;
        ref.onCancel(() => cancelled.add(key));
        return (gates[key] = Completer<String>()).future;
      });
      final stop = listen(user);
      user.value;
      id.value = 2;
      expect(cancelled, [1]);
      gates[2]!.complete('two');
      await Future<void>.delayed(Duration.zero);
      gates[1]!.complete('one (late)');
      await Future<void>.delayed(Duration.zero);
      expect(user.value, const SuccessStatus('two'));
      stop();
      user.close();
    });

    test('reload keeps data while loading and when it fails', () async {
      var fail = false;
      final c = AsyncComputed((_) async {
        if (fail) throw 'offline';
        return 1;
      });
      await c.future;
      fail = true;
      final done = c.reload();
      expect(c.value, const LoadingStatus.withData(1));
      expect(c.value.isRefreshing, isTrue);
      await done;
      expect(c.value, isA<ErrorStatus<int>>());
      expect(c.value.data, 1);
      await expectLater(c.future, throwsA('offline'));
      c.close();
    });

    test(
      'sleeping: holds the data, reloads on wake only if a source changed',
      () async {
        final id = 1.obs;
        var calls = 0;
        final user = AsyncComputed((_) async {
          calls++;
          return id.value;
        });
        var stop = listen(user);
        await user.future;
        stop();
        expect(user.isSleeping, isTrue);

        stop = listen(user);
        await Future<void>.delayed(Duration.zero);
        expect(calls, 1, reason: 'nothing changed');
        stop();

        id.value = 5; // nobody listens: no load yet
        expect(calls, 1);
        stop = listen(user);
        expect(calls, 2);
        expect(await user.future, 5);
        stop();
        user.close();
      },
    );

    test(
      'invalidate: reloads now when listened, on next read when not',
      () async {
        var calls = 0;
        final c = AsyncComputed((_) async => ++calls);
        await c.future;
        c.invalidate();
        expect(calls, 1, reason: 'sleeping');
        expect(c.value, const LoadingStatus.withData(1));
        expect(calls, 2);
        await c.future;

        final stop = listen(c);
        c.invalidate();
        expect(calls, 3);
        expect(await c.future, 3);
        stop();
        c.close();
      },
    );

    test('setData: optimistic value, completes waiters, no load', () async {
      var calls = 0;
      final c = AsyncComputed((_) async => ++calls);
      c.setData(42);
      expect(c.value, const SuccessStatus(42));
      expect(await c.future, 42);
      expect(calls, 0);
      c.close();
    });

    test('depends on another AsyncComputed through its future', () async {
      final userId = 1.obs;
      final token = AsyncComputed((_) async => 'tok${userId.value}');
      final feed = AsyncComputed((_) async {
        final t = token.future;
        return 'feed for ${await t}';
      });
      final stop = listen(feed);
      expect(await feed.future, 'feed for tok1');
      userId.value = 2;
      // token reloads (it is listened to by feed's tracking) and so does feed.
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(await feed.future, 'feed for tok2');
      stop();
      feed.close();
      token.close();
    });

    test('debounce: one load after the changes settle', () {
      fakeAsync((async) {
        final query = ''.obs;
        final seen = <String>[];
        final search = AsyncComputed((_) async {
          final q = query.value;
          seen.add(q);
          return q;
        }, debounce: const Duration(milliseconds: 300));
        final stop = listen(search);
        async.flushMicrotasks();
        query.value = 'a';
        async.elapse(const Duration(milliseconds: 100));
        query.value = 'ab';
        async.elapse(const Duration(milliseconds: 100));
        query.value = 'abc';
        async.elapse(const Duration(milliseconds: 299));
        expect(seen, ['']);
        async.elapse(const Duration(milliseconds: 1));
        expect(seen, ['', 'abc']);
        async.flushMicrotasks();
        expect(search.value, const SuccessStatus('abc'));
        stop();
        search.close();
      });
    });

    test('retries before showing the error', () {
      fakeAsync((async) {
        var calls = 0;
        final c = AsyncComputed(
          (_) async {
            if (++calls < 3) throw 'flaky';
            return calls;
          },
          retries: 2,
          retryDelay: (_) => const Duration(seconds: 1),
        );
        c.value;
        async.flushMicrotasks();
        expect(c.value.isLoading, isTrue);
        async.elapse(const Duration(seconds: 2));
        expect(calls, 3);
        expect(c.value, const SuccessStatus(3));

        var always = 0;
        final d = AsyncComputed<int>(
          (_) async => throw 'down ${++always}',
          retries: 1,
          retryDelay: (_) => Duration.zero,
        );
        d.value;
        async.elapse(Duration.zero);
        expect(always, 2);
        expect(d.value.error, 'down 2');
        c.close();
        d.close();
      });
    });

    test('staleTime: stale data reloads on the next wake', () {
      fakeAsync((async) {
        var calls = 0;
        final c = AsyncComputed(
          (_) async => ++calls,
          staleTime: const Duration(seconds: 30),
        );
        var stop = listen(c);
        async.flushMicrotasks();
        stop();
        async.elapse(const Duration(seconds: 10));
        stop = listen(c);
        expect(calls, 1, reason: 'still fresh');
        async.elapse(const Duration(seconds: 60));
        expect(calls, 1, reason: 'no refetch while shown');
        stop();
        stop = listen(c);
        expect(calls, 2);
        expect(c.value, const LoadingStatus.withData(1));
        stop();
        c.close();
      });
    });

    test('closed with its controller owner; waiters fail', () async {
      final owner = ReactiveOwner();
      final gate = Completer<int>();
      final c = owner.run(() => AsyncComputed((_) => gate.future));
      final pending = c.future;
      owner.dispose();
      expect(c.isDisposed, isTrue);
      await expectLater(pending, throwsStateError);
      gate.complete(1); // a late result is ignored, no write-after-close
      await Future<void>.delayed(Duration.zero);
    });

    testWidgets('Obx shows loading, then data; first read notifies no one', (
      tester,
    ) async {
      final gate = Completer<String>();
      final c = AsyncComputed((_) => gate.future);
      await tester.pumpWidget(
        MaterialApp(
          home: Obx(
            () => c.when(
              loading: () => const Text('spinner'),
              success: Text.new,
              error: (e) => Text('$e'),
            ),
          ),
        ),
      );
      expect(find.text('spinner'), findsOneWidget);
      gate.complete('hello');
      await tester.pump();
      expect(find.text('hello'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(c.isSleeping, isTrue);
      c.close();
    });
    test('a Computed reading it wakes it and follows it', () async {
      final id = 1.obs;
      final user = AsyncComputed((_) async => id.value * 10);
      final label = Computed(
        () => user.value.when(
          loading: () => 'loading',
          success: (d) => '$d',
          error: (_) => 'e',
        ),
      );
      final seen = <String>[];
      final stop = label.addListener(() => seen.add(label.value));
      expect(label.value, 'loading');
      expect(user.isSleeping, isFalse);
      await user.future;
      expect(label.value, '10');
      id.value = 2;
      await user.future;
      expect(label.value, '20');
      expect(seen, ['10', 'loading', '20']);
      stop();
      expect(user.isSleeping, isTrue);
      label.dispose();
      user.close();
    });

    testWidgets('Obx follows a source change: loading, then the new data', (
      tester,
    ) async {
      final id = 1.obs;
      final user = AsyncComputed((_) async => 'user ${id.value}');
      await tester.pumpWidget(
        MaterialApp(
          home: Obx(
            () => user.when(
              loading: () => const Text('spinner'),
              success: Text.new,
              error: (e) => Text('$e'),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('user 1'), findsOneWidget);
      id.value = 2;
      await tester.pump();
      expect(find.text('user 2'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      user.close();
    });
  });

  group('AsyncFamily', () {
    test('one entry per key, loads each with its key', () async {
      final users = AsyncFamily<int, String>((id, _) async => 'user $id');
      expect(identical(users(1), users(1)), isTrue);
      expect(await users(1).future, 'user 1');
      expect(await users(2).future, 'user 2');
      expect(users.length, 2);
      users.dispose();
    });

    test('record keys', () async {
      final pages = AsyncFamily<(String, int), String>(
        (key, _) async => '${key.$1} p${key.$2}',
      );
      expect(await pages(('news', 2)).future, 'news p2');
      expect(identical(pages(('news', 2)), pages(('news', 2))), isTrue);
      pages.dispose();
    });

    test('unused entries are evicted after cacheTime, used ones kept', () {
      fakeAsync((async) {
        final users = AsyncFamily<int, int>(
          (id, _) async => id,
          cacheTime: const Duration(minutes: 1),
        );
        final stop = listen(users(1));
        users(2).value;
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 59));
        expect(users.keys, [1, 2]);
        async.elapse(const Duration(seconds: 1));
        expect(users.keys, [1], reason: '2 was unused');

        stop();
        async.elapse(const Duration(seconds: 30));
        // Back within cacheTime: the cached data, no eviction.
        final again = listen(users(1));
        expect(users(1).value, const SuccessStatus(1));
        async.elapse(const Duration(minutes: 5));
        expect(users.keys, [1]);
        again();
        async.elapse(const Duration(minutes: 1));
        expect(users.length, 0);
        users.dispose();
      });
    });

    test('an entry is not evicted while it loads', () {
      fakeAsync((async) {
        final gate = Completer<int>();
        final f = AsyncFamily<int, int>(
          (_, _) => gate.future,
          cacheTime: Duration.zero,
        );
        final pending = f(1).future;
        async.elapse(const Duration(seconds: 1));
        expect(f.containsKey(1), isTrue);
        int? got;
        pending.then((v) => got = v);
        gate.complete(9);
        async.flushMicrotasks();
        expect(got, 9);
        async.elapse(Duration.zero);
        expect(f.containsKey(1), isFalse);
        f.dispose();
      });
    });

    test('maxSize evicts the least recently used unused entries', () async {
      final f = AsyncFamily<int, int>((id, _) async => id, maxSize: 2);
      await f(1).future;
      await f(2).future;
      f(1); // used: 2 is now the oldest
      await f(3).future;
      expect(f.keys.toSet(), {1, 3});
      f.dispose();
    });

    test('invalidate, invalidateWhere, setData, reload', () async {
      var calls = 0;
      final f = AsyncFamily<int, int>((id, _) async {
        calls++;
        return id * 10;
      });
      f.setData(1, 99);
      expect(await f(1).future, 99);
      expect(calls, 0);

      await f(2).future;
      expect(calls, 1);
      f.invalidateWhere((k) => k.isEven);
      expect(await f(2).future, 20);
      expect(calls, 2);

      await f.reload(1);
      expect(f(1).value, const SuccessStatus(10));
      expect(f.cached(7), isNull);
      f.dispose();
      expect(() => f(1), throwsStateError);
    });

    test('a family created in a controller owner is disposed with it', () {
      final owner = ReactiveOwner();
      final f = owner.run(() => AsyncFamily<int, int>((id, _) async => id));
      final entry = f(1);
      owner.dispose();
      expect(f.isDisposed, isTrue);
      expect(entry.isDisposed, isTrue);
    });
  });
}
