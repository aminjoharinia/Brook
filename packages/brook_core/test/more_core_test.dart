// More brook_core cases: equality corners, the queue under load, logging
// switches and the event-loop helpers.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';

class Tagged with Equality {
  Tagged(this.name, [this.extra]);
  final String? name;
  final Object? extra;

  @override
  List get props => [name, extra];
}

class Empty with Equality {
  @override
  List get props => const [];
}

void main() {
  group('Equality mixin', () {
    test('null props compare and hash', () {
      expect(Tagged(null), Tagged(null));
      expect(Tagged(null).hashCode, Tagged(null).hashCode);
      expect(Tagged(null), isNot(Tagged('a')));
    });

    test('an instance equals itself', () {
      final t = Tagged('a', [1]);
      expect(t == t, isTrue);
    });

    test('objects with empty props are equal by type', () {
      expect(Empty(), Empty());
      expect(Empty().hashCode, Empty().hashCode);
    });

    test('nested Equality objects compare by their props', () {
      expect(Tagged('a', Tagged('b')), Tagged('a', Tagged('b')));
      expect(Tagged('a', Tagged('b')), isNot(Tagged('a', Tagged('c'))));
    });

    test('usable as Set members and Map keys', () {
      final set = {
        Tagged('a', [1, 2]),
        Tagged('a', [1, 2]),
      };
      expect(set, hasLength(1));
      final map = {Tagged('k'): 1};
      expect(map[Tagged('k')], 1);
    });
  });

  group('collection equalities', () {
    test('DefaultEquality uses ==', () {
      const eq = DefaultEquality<Object?>();
      expect(eq.equals(1, 1), isTrue);
      expect(eq.equals(null, null), isTrue);
      expect(eq.equals([1], [1]), isFalse, reason: 'lists have identity ==');
      expect(eq.isValidKey('anything'), isTrue);
    });

    test('ListEquality with a deep element equality', () {
      const eq = ListEquality<Object?>(DeepCollectionEquality());
      expect(
        eq.equals(
          [
            [1],
            {'a': 1},
          ],
          [
            [1],
            {'a': 1},
          ],
        ),
        isTrue,
      );
      expect(
        eq.hash([
          [1],
        ]),
        eq.hash([
          [1],
        ]),
      );
      expect(eq.isValidKey([1]), isTrue);
      expect(eq.isValidKey({1}), isFalse);
    });

    test('MapEquality: different sizes, missing keys, null maps', () {
      const eq = MapEquality<String, int>();
      expect(eq.equals({'a': 1}, {'a': 1, 'b': 2}), isFalse);
      expect(eq.equals({'a': 1}, {'b': 1}), isFalse);
      expect(eq.equals(null, null), isTrue);
      expect(eq.equals({}, null), isFalse);
      expect(eq.hash({'a': 1, 'b': 2}), eq.hash({'b': 2, 'a': 1}));
    });

    test('SetEquality and UnorderedIterableEquality with nulls', () {
      const set = SetEquality<int?>();
      expect(set.equals({1, null}, {null, 1}), isTrue);
      expect(set.equals(null, null), isTrue);
      expect(set.equals({}, null), isFalse);

      const unordered = UnorderedIterableEquality<int>();
      expect(unordered.hash([1, 2, 2]), unordered.hash([2, 2, 1]));
      expect(unordered.equals([1], [1, 1]), isFalse);
    });

    test('DeepCollectionEquality: hash agrees with equals', () {
      const eq = DeepCollectionEquality();
      final a = {
        'list': [1, 2],
        'set': {3, 4},
        'map': {
          'x': [5],
        },
      };
      final b = {
        'map': {
          'x': [5],
        },
        'set': {4, 3},
        'list': [1, 2],
      };
      expect(eq.equals(a, b), isTrue);
      expect(eq.hash(a), eq.hash(b));
      expect(eq.equals([1, 2], [2, 1]), isFalse, reason: 'lists are ordered');
      expect(eq.equals({'a': 1}, [1]), isFalse);
      expect(eq.equals([1].map((e) => e), [1]), isTrue);
      expect(eq.hash(null), eq.hash(null));
    });
  });

  group('BrookQueue', () {
    test('a sync job and a job returning a value', () async {
      final q = BrookQueue();
      expect(await q.add(() => 1), 1);
      expect(await q.add(() async => 'two'), 'two');
    });

    test('jobs added while one runs wait for it, in the order added', () async {
      final q = BrookQueue();
      final order = <int>[];
      final gate = Completer<void>();
      // The first job starts at once, so the job it adds is queued before
      // the one added after this call.
      final first = q.add(() async {
        order.add(1);
        q.add(() => order.add(3));
        await gate.future;
        order.add(2);
      });
      final last = q.add(() => order.add(4));
      await Future<void>.delayed(Duration.zero);
      expect(order, [1]);
      gate.complete();
      await first;
      await last;
      expect(order, [1, 2, 3, 4]);
    });

    test('a failing job does not block later ones', () async {
      final q = BrookQueue();
      final failed = q.add<int>(() => throw StateError('x'));
      final next = q.add(() => 'ok');
      await expectLater(failed, throwsStateError);
      expect(await next, 'ok');
    });

    test('cancelAllJobs leaves the running job alone', () async {
      final q = BrookQueue();
      final gate = Completer<void>();
      final running = q.add(() async {
        await gate.future;
        return 'finished';
      });
      final waiting = q.add(() => 'never');
      await Future<void>.delayed(Duration.zero);
      q.cancelAllJobs();
      gate.complete();
      expect(await running, 'finished');
      await expectLater(waiting, throwsA(isA<BrookQueueCancelledException>()));
    });

    test('the queue keeps working after a cancel', () async {
      final q = BrookQueue();
      q.cancelAllJobs();
      expect(await q.add(() => 5), 5);
    });

    test('100 jobs run one at a time', () async {
      final q = BrookQueue();
      var running = 0, maxRunning = 0;
      await Future.wait([
        for (var i = 0; i < 100; i++)
          q.add(() async {
            running++;
            if (running > maxRunning) maxRunning = running;
            await Future<void>.delayed(Duration.zero);
            running--;
          }),
      ]);
      expect(maxRunning, 1);
    });

    test('the cancellation names itself', () {
      expect(
        const BrookQueueCancelledException().toString(),
        contains('cancelled'),
      );
    });
  });

  group('logging', () {
    test('isLogEnable can be switched off and on', () {
      final previous = Brook.isLogEnable;
      addTearDown(() => Brook.isLogEnable = previous);
      Brook.isLogEnable = false;
      expect(Brook.isLogEnable, isFalse);
      // The default writer still takes errors with logging off.
      defaultLogWriterCallback('silent');
      defaultLogWriterCallback('loud', isError: true);
      Brook.isLogEnable = true;
      expect(Brook.isLogEnable, isTrue);
    });
  });

  group('event loop', () {
    test('asap with a false condition waits for the next event', () async {
      final order = <String>[];
      final f = Brook.asap(() => order.add('job'), condition: () => false);
      order.add('caller');
      await f;
      expect(order, ['caller', 'job']);
    });

    test('toEnd passes errors to its future', () async {
      await expectLater(
        Brook.toEnd<int>(() => throw ArgumentError('bad')),
        throwsArgumentError,
      );
    });

    test('toEnd waits for an async computation', () async {
      final value = await Brook.toEnd(() async {
        await Future<void>.delayed(Duration.zero);
        return 7;
      });
      expect(value, 7);
    });
  });
}
