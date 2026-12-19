import 'dart:async';

import 'package:brook_core/brook_core.dart';
import 'package:brook_state/brook_state.dart';
import 'package:fake_async/fake_async.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lets the microtask that ends the open step run.
Future<void> endStep() => Future<void>.delayed(Duration.zero);

class _Invoice {
  const _Invoice(this.lines, this.discount);
  final List<String> lines;
  final int discount;

  _Invoice add(String line) => _Invoice([...lines, line], discount);
  _Invoice withDiscount(int d) => _Invoice(lines, d);
}

class _EditorController extends BrookController {
  final title = 'draft'.obs;
  late RxHistory history;

  @override
  void onInit() {
    super.onInit();
    history = title.withHistory();
  }
}

final editor = Dep(() => _EditorController());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(Brook.resetInstance);

  group('one Rx', () {
    test('undo and redo walk the values back and forth', () async {
      final count = 0.obs;
      final history = count.withHistory();
      expect(history.canUndo, isFalse);

      count.value = 1;
      await endStep();
      count.value = 2;
      await endStep();
      expect(history.undoCount, 2);

      expect(history.undo(), isTrue);
      expect(count.value, 1);
      expect(history.undo(), isTrue);
      expect(count.value, 0);
      expect(history.undo(), isFalse, reason: 'nothing left');
      expect(history.canRedo, isTrue);

      expect(history.redo(), isTrue);
      expect(count.value, 1);
      expect(history.redo(), isTrue);
      expect(count.value, 2);
      expect(history.redo(), isFalse);
    });

    test('immutable models: each new value is a step', () async {
      final invoice = const _Invoice([], 0).obs;
      final history = invoice.withHistory();

      invoice.value = invoice.value.add('tea');
      await endStep();
      invoice.value = invoice.value.withDiscount(10);
      await endStep();

      history.undo();
      expect(invoice.value.lines, ['tea']);
      expect(invoice.value.discount, 0);
      history.redo();
      expect(invoice.value.discount, 10);
    });

    test('everything changed in one synchronous run is one step', () async {
      final count = 0.obs;
      final history = count.withHistory();

      count.value = 1;
      count.value = 2;
      count.value = 3;
      expect(history.undoCount, 1, reason: 'the step exists at once');
      await endStep();

      history.undo();
      expect(count.value, 0);
    });

    test('undo right after a write, before the step ended', () {
      final count = 0.obs;
      final history = count.withHistory();
      count.value = 5;
      expect(history.undo(), isTrue);
      expect(count.value, 0);
    });

    test('a new change drops what could have been redone', () async {
      final count = 0.obs;
      final history = count.withHistory();
      count.value = 1;
      await endStep();
      count.value = 2;
      await endStep();

      history.undo();
      expect(history.canRedo, isTrue);
      count.value = 7;
      expect(history.canRedo, isFalse);
      await endStep();

      history.undo();
      expect(count.value, 1);
    });

    test('undo and redo are not recorded as steps', () async {
      final count = 0.obs;
      final history = count.withHistory();
      count.value = 1;
      await endStep();

      history.undo();
      await endStep();
      expect(history.undoCount, 0);
      expect(history.redoCount, 1);
      history.redo();
      await endStep();
      expect(history.undoCount, 1);
      expect(history.redoCount, 0);
    });

    test('a step that ends as it began is dropped', () async {
      final name = 'Ann'.obs;
      final history = name.withHistory();
      name.value = 'Anna';
      name.value = 'Ann';
      await endStep();
      expect(history.canUndo, isFalse);
    });

    test('an equal value is no step', () async {
      final count = 0.obs;
      final history = count.withHistory();
      count.value = 0;
      await endStep();
      expect(history.canUndo, isFalse);
    });

    test('limit forgets the oldest steps', () async {
      final count = 0.obs;
      final history = count.withHistory(limit: 2);
      for (var i = 1; i <= 4; i++) {
        count.value = i;
        await endStep();
      }
      expect(history.undoCount, 2);
      history.undo();
      history.undo();
      expect(count.value, 2, reason: 'steps to 1 and 2 were forgotten');
      expect(history.undo(), isFalse);
    });
  });

  group('collections edited in place', () {
    test('RxList add / remove / [] are undone', () async {
      final items = <String>['a'].obs;
      final history = items.withHistory();

      items.add('b');
      await endStep();
      items.removeAt(0);
      await endStep();
      items[0] = 'B';
      await endStep();
      expect(items, ['B']);

      history.undo();
      expect(items, ['b']);
      history.undo();
      expect(items, ['a', 'b']);
      history.undo();
      expect(items, ['a']);
      history.redo();
      expect(items, ['a', 'b']);
    });

    test('edits after an undo do not reach the kept snapshots', () async {
      final items = <int>[1].obs;
      final history = items.withHistory();
      items.add(2);
      await endStep();

      history.undo();
      expect(items, [1]);
      // In place on the restored list: a new step, the old redo dropped.
      items.add(9);
      await endStep();
      history.undo();
      expect(items, [1], reason: 'the snapshot was not edited by add(9)');
      history.redo();
      expect(items, [1, 9]);
    });

    test('RxMap and RxSet', () async {
      final prices = <String, int>{'tea': 4}.obs;
      final tags = <String>{'new'}.obs;
      final history = RxHistory([prices, tags]);

      prices['tea'] = 5;
      tags.add('sale');
      await endStep();

      history.undo();
      expect(prices, {'tea': 4});
      expect(tags, {'new'});
      expect(prices.value, isA<Map<String, int>>(), reason: 'typed copy');
    });
  });

  group('several Rx values', () {
    test('one step covers every source it touched', () async {
      final name = 'Ann'.obs;
      final age = 30.obs;
      final history = RxHistory([name, age]);

      name.value = 'Bob';
      age.value = 40;
      await endStep();
      age.value = 41;
      await endStep();

      history.undo();
      expect((name.value, age.value), ('Bob', 40));
      history.undo();
      expect((name.value, age.value), ('Ann', 30));
      history.redo();
      expect((name.value, age.value), ('Bob', 40));
    });

    test(
      'an undo is one change: derived values never see half of it',
      () async {
        final price = 10.obs;
        final qty = 1.obs;
        final total = Computed(() => price.value * qty.value);
        final seen = <int>[];
        final logger = effect(() => seen.add(total.value));
        final history = RxHistory([price, qty]);

        Brook.batch(() {
          price.value = 20;
          qty.value = 3;
        });
        await endStep();
        seen.clear();

        history.undo();
        expect(seen, [10], reason: 'not 30 or 20 on the way');
        logger.dispose();
        total.dispose();
      },
    );

    test('a source given twice is tracked once', () async {
      final count = 0.obs;
      final history = RxHistory([count, count]);
      count.value = 1;
      await endStep();
      history.undo();
      expect(count.value, 0);
      expect(history.undo(), isFalse);
    });
  });

  group('coalesce', () {
    test('writes closer than the pause join one step', () {
      fakeAsync((async) {
        final text = ''.obs;
        final history = text.withHistory(coalesce: true);

        for (final word in ['H', 'He', 'Hel', 'Hell', 'Hello']) {
          text.value = word;
          async.elapse(const Duration(milliseconds: 100));
        }
        async.elapse(const Duration(milliseconds: 600));
        text.value = 'Hello!';
        async.elapse(const Duration(milliseconds: 600));

        expect(history.undoCount, 2);
        history.undo();
        expect(text.value, 'Hello');
        history.undo();
        expect(text.value, '');
      });
    });
  });

  group('group()', () {
    test('an action with awaits is one step', () async {
      final customer = 'none'.obs;
      final discount = 0.obs;
      final history = RxHistory([customer, discount]);

      await history.group(() async {
        customer.value = 'Ann';
        await endStep();
        await Future<void>.delayed(const Duration(milliseconds: 5));
        discount.value = 10;
      });
      await endStep();

      expect(history.undoCount, 1);
      history.undo();
      expect((customer.value, discount.value), ('none', 0));
      history.redo();
      expect((customer.value, discount.value), ('Ann', 10));
    });

    test('without group the same action is two steps', () async {
      final customer = 'none'.obs;
      final discount = 0.obs;
      final history = RxHistory([customer, discount]);
      customer.value = 'Ann';
      await endStep();
      discount.value = 10;
      await endStep();
      expect(history.undoCount, 2);
    });

    test('returns the action result; sync actions work', () async {
      final count = 0.obs;
      final history = count.withHistory();
      final result = await history.group(() {
        count.value = 1;
        count.value = 2;
        return 'done';
      });
      expect(result, 'done');
      expect(history.undoCount, 1);
    });

    test('what changed before the group is its own step', () async {
      final count = 0.obs;
      final history = count.withHistory();
      count.value = 1; // same synchronous run as the group's start
      await history.group(() async {
        await endStep();
        count.value = 2;
      });
      expect(history.undoCount, 2);
      history.undo();
      expect(count.value, 1);
    });

    test('nested and overlapping groups share one step', () async {
      final count = 0.obs;
      final history = count.withHistory();
      final slow = Completer<void>();

      final outer = history.group(() async {
        count.value = 1;
        await history.group(() async {
          await endStep();
          count.value = 2;
        });
        await slow.future;
      });
      final other = history.group(() async {
        await endStep();
        count.value = 3;
      });
      await other;
      await endStep();
      expect(history.undoCount, 1, reason: 'still open: outer runs');
      slow.complete();
      await outer;

      history.undo();
      expect(count.value, 0);
      expect(history.canUndo, isFalse);
    });

    test('undoOnError undoes a failed action and rethrows', () async {
      final lines = <String>['tea', 'mug'].obs;
      final history = lines.withHistory();
      lines.add('cup');
      await endStep();

      await expectLater(
        history.group(() async {
          lines.removeAt(0);
          await endStep();
          throw StateError('server said no');
        }, undoOnError: true),
        throwsStateError,
      );
      expect(lines, ['tea', 'mug', 'cup'], reason: 'the line is back');
      expect(history.undoCount, 1, reason: 'only the earlier step');
      expect(history.canRedo, isFalse, reason: 'a refused edit is no redo');
    });

    test('without undoOnError a failed action keeps its step', () async {
      final count = 0.obs;
      final history = count.withHistory();
      await expectLater(
        history.group(() async {
          count.value = 1;
          throw StateError('x');
        }),
        throwsStateError,
      );
      expect(count.value, 1);
      expect(history.undoCount, 1);
    });

    test('undo while a group runs ends its step first', () async {
      final count = 0.obs;
      final history = count.withHistory();
      final gate = Completer<void>();
      final running = history.group(() async {
        count.value = 1;
        await gate.future;
        count.value = 2;
      });
      await endStep();

      expect(history.undo(), isTrue);
      expect(count.value, 0);
      gate.complete();
      await running;
      expect(count.value, 2);
      expect(history.undoCount, 1, reason: 'the rest is a new step');
      history.undo();
      expect(count.value, 0);
    });

    test('the group step ends even with coalesce', () {
      fakeAsync((async) {
        final text = ''.obs;
        final history = text.withHistory(coalesce: true);
        history.group(() async {
          text.value = 'a';
          await Future<void>.delayed(const Duration(seconds: 2));
          text.value = 'ab';
        });
        async.elapse(const Duration(seconds: 3));
        expect(history.undoCount, 1);
        text.value = 'abc';
        async.elapse(const Duration(seconds: 1));
        expect(history.undoCount, 2);
      });
    });
  });

  group('per-source coalesce', () {
    const typingPause = Duration(milliseconds: 500);

    void type(FakeAsync async, RxString field, String text) {
      for (var i = 1; i <= text.length; i++) {
        field.value = text.substring(0, i);
        async.elapse(const Duration(milliseconds: 100));
      }
    }

    test('only the listed sources join quick writes', () {
      fakeAsync((async) {
        final note = ''.obs;
        final lines = <String>[].obs;
        final history = RxHistory([lines, note], coalesce: [note]);

        type(async, note, 'Hi');
        async.elapse(typingPause);
        lines.add('tea');
        async.elapse(const Duration(milliseconds: 100));
        lines.add('mug'); // a quick second tap: still its own step
        async.flushMicrotasks();

        expect(history.undoCount, 3);
        history.undo();
        expect(lines, ['tea']);
        history.undo();
        expect(lines, isEmpty);
        history.undo();
        expect(note.value, '');
      });
    });

    test('a change to another source ends the typing step', () {
      fakeAsync((async) {
        final note = ''.obs;
        final lines = <String>[].obs;
        final history = RxHistory([lines, note], coalesce: [note]);

        type(async, note, 'ab'); // no pause yet
        lines.add('tea');
        async.flushMicrotasks();
        type(async, note, 'abcd');
        async.elapse(typingPause);

        expect(history.undoCount, 3);
        history.undo();
        expect(note.value, 'ab', reason: 'typing after the tap is new');
        history.undo();
        expect(lines, isEmpty);
        history.undo();
        expect(note.value, '');
      });
    });

    test('typing in two coalesced fields makes two steps', () {
      fakeAsync((async) {
        final name = ''.obs;
        final note = ''.obs;
        final history = RxHistory([name, note], coalesce: [name, note]);
        type(async, name, 'Ann');
        type(async, note, 'vip');
        async.elapse(typingPause);
        expect(history.undoCount, 2);
        history.undo();
        expect((name.value, note.value), ('Ann', ''));
      });
    });

    test('one action writing the field and others is one step', () {
      fakeAsync((async) {
        final note = ''.obs;
        final lines = <String>[].obs;
        final history = RxHistory([lines, note], coalesce: [note]);

        // "Apply template": one synchronous run.
        note.value = 'Thanks';
        lines.add('tea');
        async.flushMicrotasks();
        type(async, note, 'Thanks!'); // typing afterwards: a new step
        async.elapse(typingPause);

        expect(history.undoCount, 2);
        history.undo();
        expect((note.value, lines.length), ('Thanks', 1));
        history.undo();
        expect((note.value, lines.length), ('', 0));
      });
    });

    test('the pause is coalesceWithin', () {
      fakeAsync((async) {
        final note = ''.obs;
        final history = RxHistory(
          [note],
          coalesce: [note],
          coalesceWithin: const Duration(seconds: 2),
        );
        note.value = 'a';
        async.elapse(const Duration(seconds: 1));
        note.value = 'ab';
        async.elapse(const Duration(seconds: 3));
        note.value = 'abc';
        async.elapse(const Duration(seconds: 3));
        expect(history.undoCount, 2);
      });
    });
  });

  group('onRestore', () {
    test('runs after undo and redo with the sources they changed', () async {
      final a = 0.obs;
      final b = ''.obs;
      final seen = <List<Object?>>[];
      final history = RxHistory([
        a,
        b,
      ], onRestore: (changed) => seen.add([...changed]));
      a.value = 1;
      await endStep();
      b.value = 'x';
      await endStep();

      history.undo();
      history.undo();
      history.redo();
      expect(seen.length, 3);
      expect(identical(seen[0].single, b), isTrue);
      expect(identical(seen[1].single, a), isTrue);
      expect(identical(seen[2].single, a), isTrue);
    });

    test('changed.contains finds a list, map or set source', () async {
      final lines = <String>['tea'].obs;
      final prices = <String, int>{}.obs;
      final tags = <String>{}.obs;
      final note = ''.obs;
      final seen = <List<BrookListenable<Object?>>>[];
      final history = RxHistory([
        lines,
        prices,
        tags,
        note,
      ], onRestore: seen.add);
      lines.add('milk');
      prices['tea'] = 3;
      tags.add('hot');
      await endStep();

      history.undo();
      final changed = seen.single;
      expect(changed.contains(lines), isTrue);
      expect(changed.contains(prices), isTrue);
      expect(changed.contains(tags), isTrue);
      expect(changed.contains(note), isFalse);
    });

    test('a source written from it is no new step; redo stays', () async {
      final price = 10.obs;
      final total = 10.obs; // follows price, kept in the history too
      final history = RxHistory([
        price,
        total,
      ], onRestore: (_) => total.value = price.value);
      price.value = 20;
      total.value = 20;
      await endStep();

      history.undo();
      expect((price.value, total.value), (10, 10));
      await endStep();
      expect(history.undoCount, 0);
      expect(history.redoCount, 1, reason: 'the hook did not drop redo');
    });

    test('a revert tells it once, with every source', () async {
      final a = 0.obs;
      final b = 0.obs;
      var calls = 0;
      List<Object?> last = const [];
      final history = RxHistory(
        [a, b],
        onRestore: (changed) {
          calls++;
          last = changed;
        },
      );
      a.value = 1;
      await endStep();
      b.value = 1;
      await endStep();
      history.revert();
      expect(calls, 1);
      expect(last.length, 2);
    });

    test('an undoOnError rollback tells it', () async {
      final lines = <String>['tea'].obs;
      var calls = 0;
      final history = RxHistory([lines], onRestore: (_) => calls++);
      await expectLater(
        history.group(() async {
          lines.removeAt(0);
          throw StateError('no');
        }, undoOnError: true),
        throwsStateError,
      );
      expect(lines, ['tea']);
      expect(calls, 1);
    });
  });

  group('async onRestore', () {
    test('isRestoring and restoring follow the work it started', () async {
      final qty = 1.obs;
      final stock = 0.obs; // what a database would hold
      final gate = Completer<void>();
      late final RxHistory history;
      history = RxHistory(
        [qty],
        onRestore: (_) async {
          await gate.future;
          stock.value = qty.value;
        },
      );
      qty.value = 2;
      await endStep();

      expect(history.isRestoring, isFalse);
      var settled = false;
      history.undo();
      unawaited(history.restoring.then((_) => settled = true));
      expect(history.isRestoring, isTrue);
      await endStep();
      expect(settled, isFalse);

      gate.complete();
      await history.restoring;
      expect(settled, isTrue);
      expect(history.isRestoring, isFalse);
      expect(stock.value, 1);
    });

    test('restoring waits for every restore still running', () async {
      final qty = 1.obs;
      final gates = <Completer<void>>[];
      final history = RxHistory(
        [qty],
        onRestore: (_) {
          final gate = Completer<void>();
          gates.add(gate);
          return gate.future;
        },
      );
      qty.value = 2;
      await endStep();
      qty.value = 3;
      await endStep();
      history.undo();
      history.undo();
      var settled = false;
      unawaited(history.restoring.then((_) => settled = true));
      gates[1].complete();
      await endStep();
      expect(settled, isFalse, reason: 'the first one still runs');
      gates[0].complete();
      await history.restoring;
      expect(settled, isTrue);
    });

    test('restoreCount tells async work that an undo came after it', () async {
      final qty = 1.obs;
      final history = qty.withHistory();
      expect(history.restoreCount, 0);
      qty.value = 2;
      await endStep();
      final before = history.restoreCount;
      history.undo();
      expect(history.restoreCount, before + 1);
      history.redo();
      expect(history.restoreCount, before + 2);
      history.revert();
      expect(history.restoreCount, before + 3, reason: 'a revert is one');
    });

    test(
      'an error after an await is reported, and restoring completes',
      () async {
        final qty = 1.obs;
        final history = RxHistory(
          [qty],
          onRestore: (_) async {
            await Future<void>.delayed(Duration.zero);
            throw StateError('db down');
          },
        );
        final reported = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = reported.add;
        addTearDown(() => FlutterError.onError = previous);
        qty.value = 2;
        await endStep();
        expect(history.undo(), isTrue);
        await history.restoring;
        expect(reported.single.exception, isStateError);
        expect(history.isRestoring, isFalse);
      },
    );

    test(
      'a source written after its await is a step; in untracked it is not',
      () async {
        final price = 10.obs;
        final total = 10.obs;
        late final RxHistory history;
        history = RxHistory(
          [price, total],
          onRestore: (_) async {
            await Future<void>.delayed(Duration.zero);
            history.untracked(() => total.value = price.value);
          },
        );
        price.value = 20;
        total.value = 20;
        await endStep();
        history.undo();
        await history.restoring;
        await endStep();
        expect(total.value, 10);
        expect(history.undoCount, 0);
        expect(history.redoCount, 1);
      },
    );
  });

  group('untracked', () {
    test('writes inside are no step and keep redo', () async {
      final count = 0.obs;
      final history = count.withHistory();
      count.value = 1;
      await endStep();
      history.undo();

      history.untracked(() => count.value = 5);
      await endStep();
      expect(history.undoCount, 0);
      expect(history.redoCount, 1);
    });

    test('also when an outer batch holds the notifications', () async {
      final count = 0.obs;
      final history = count.withHistory();
      Brook.batch(() {
        history.untracked(() => count.value = 3);
      });
      await endStep();
      expect(history.canUndo, isFalse);
      count.value = 4;
      await endStep();
      history.undo();
      expect(count.value, 3, reason: 'the untracked value is the start');
    });

    test('returns what fn returns', () {
      final history = 0.obs.withHistory();
      expect(history.untracked(() => 'ok'), 'ok');
    });
  });

  group('checkpoint', () {
    test('ends a typing step', () {
      fakeAsync((async) {
        final rows = <String>['a'].obs;
        final history = RxHistory([rows], coalesce: [rows]);
        rows[0] = 'ab'; // typing in the row
        async.elapse(const Duration(milliseconds: 100));
        history.checkpoint();
        rows.add('b'); // the row's + right after
        async.elapse(const Duration(seconds: 1));
        expect(history.undoCount, 2);
        history.undo();
        expect(rows, ['ab']);
      });
    });

    test('splits one synchronous run', () async {
      final count = 0.obs;
      final history = count.withHistory();
      count.value = 1;
      history.checkpoint();
      count.value = 2;
      await endStep();
      expect(history.undoCount, 2);
    });
  });

  group('clean state', () {
    test('isDirty follows undo back to the saved point', () async {
      final count = 0.obs;
      final history = count.withHistory();
      expect(history.isDirty, isFalse);

      count.value = 1;
      await endStep();
      history.markClean();
      expect(history.isDirty, isFalse);

      count.value = 2;
      await endStep();
      expect(history.isDirty, isTrue);
      history.undo();
      expect(history.isDirty, isFalse, reason: 'back at the save');
      history.undo();
      expect(history.isDirty, isTrue);
    });

    test('revert goes back, or forward, to the clean state', () async {
      final count = 0.obs;
      final history = count.withHistory();
      for (var i = 1; i <= 3; i++) {
        count.value = i;
        await endStep();
      }
      expect(history.revert(), isTrue);
      expect(count.value, 0);
      expect(history.redoCount, 3, reason: 'a revert can be redone');

      history.redo();
      history.redo();
      history.markClean(); // clean at 2
      history.undo();
      history.undo(); // at 0, the clean state is ahead
      expect(history.revert(), isTrue);
      expect(count.value, 2);
    });

    test('revert reports a clean state out of reach', () async {
      final count = 0.obs;
      final history = count.withHistory(limit: 1);
      count.value = 1;
      await endStep();
      count.value = 2;
      await endStep();
      expect(history.revert(), isFalse);
      expect(count.value, 2, reason: 'nothing changed');
    });

    test('clear forgets the steps, keeps the values', () async {
      final count = 0.obs;
      final history = count.withHistory();
      count.value = 1;
      await endStep();
      history.clear();
      expect(history.canUndo, isFalse);
      expect(count.value, 1);
      expect(history.isDirty, isTrue, reason: 'it was not saved');
      history.markClean();
      history.clear();
      expect(history.isDirty, isFalse);
    });
  });

  group('lifetime', () {
    test('dispose stops recording and leaves the sources alone', () async {
      final count = 0.obs;
      final history = count.withHistory();
      count.value = 1;
      await endStep();
      history.dispose();
      count.value = 2;
      expect(count.value, 2);
      expect(count.listenersLength, 0);
    });

    test('made in onInit, it is disposed with the controller', () async {
      final c = editor();
      c.title.value = 'final';
      await endStep();
      expect(c.history.canUndo, isTrue);

      editor.delete();
      expect(c.history.isDisposed, isTrue);
    });
  });

  testWidgets('canUndo / canRedo rebuild an Obx', (tester) async {
    final count = 0.obs;
    final history = count.withHistory();
    var builds = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Obx(() {
          builds++;
          return Text('undo ${history.canUndo} redo ${history.canRedo}');
        }),
      ),
    );
    expect(find.text('undo false redo false'), findsOneWidget);

    count.value = 1;
    count.value = 2; // the same step
    await tester.pump();
    expect(find.text('undo true redo false'), findsOneWidget);

    history.undo();
    await tester.pump();
    expect(find.text('undo false redo true'), findsOneWidget);
    expect(builds, lessThanOrEqualTo(4));
  });
}
