import 'dart:async';
import 'dart:convert';

import 'package:brook_state/brook_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Scroller extends BrookController with ScrollMixin {
  int top = 0, end = 0;

  @override
  Future<void> onTopScroll() async {
    if (++top == 1) throw StateError('offline');
  }

  @override
  Future<void> onEndScroll() async {
    if (++end == 1) throw StateError('offline');
  }
}

class _Closes extends BrookController {
  _Closes([this.error]);
  final Object? error;

  @override
  void onClose() {
    super.onClose();
    if (error != null) throw error!;
  }
}

class _Model {
  Map<String, dynamic> toJson() => {'id': 1};
}

Iterable<int> _failsAfter(int first) sync* {
  yield first;
  throw StateError('source');
}

void main() {
  testWidgets('ScrollMixin loads again after a load that failed', (t) async {
    final errors = <Object>[];
    final c = _Scroller()..onStart();
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          controller: c.scroll,
          children: [for (var i = 0; i < 50; i++) const SizedBox(height: 100)],
        ),
      ),
    );
    Future<void> jump(double Function() to) async {
      runZonedGuarded(() => c.scroll.jumpTo(to()), (e, _) => errors.add(e));
      await t.pump();
    }

    for (var i = 0; i < 2; i++) {
      await jump(() => c.scroll.position.maxScrollExtent);
      await jump(() => 1000);
      await jump(() => 0);
      await jump(() => 1000);
    }
    expect((c.top, c.end), (2, 2));
    expect(errors, hasLength(2)); // still reported
    c.onDelete();
  });

  group('an onClose that throws', () {
    tearDown(BrookScope.resetAll);

    test('does not keep the rest of its scope open', () {
      final scope = BrookScope(name: 'page');
      final first = _Closes(), last = _Closes();
      final error = StateError('close');
      scope.putAt('first', first);
      scope.putAt('bad', _Closes(error));
      scope.putAt('last', last);
      expect(scope.close, throwsA(same(error)));
      expect((first.isClosed, last.isClosed), (true, true));
      expect(scope.isClosed, isTrue);
      expect(BrookScope.openScopes, isEmpty);
      scope.close(); // nothing left to do
    });

    test('a second error is reported', () {
      final reported = <Object>[];
      final old = FlutterError.onError;
      FlutterError.onError = (d) => reported.add(d.exception);
      addTearDown(() => FlutterError.onError = old);
      final one = StateError('one'), two = StateError('two');
      final scope = BrookScope(name: 'page');
      scope.putAt('two', _Closes(two));
      scope.putAt('one', _Closes(one));
      expect(scope.close, throwsA(same(one)));
      expect(reported, [same(two)]);
    });

    test('does not stop a reset', () {
      final kept = _Closes();
      BrookScope.root.putAt('kept', kept);
      BrookScope.overrideAt('override', 1);
      final error = StateError('close');
      BrookScope(name: 'page').putAt('bad', _Closes(error));
      expect(BrookScope.resetAll, throwsA(same(error)));
      expect(kept.isClosed, isTrue);
      expect(BrookScope.root.entries, isEmpty);
      expect(BrookScope.openScopes, isEmpty);
      expect(BrookScope.hasOverrides, isFalse);
    });
  });

  test('RxMap: a key that cannot be in the map reads null', () {
    final map = {'a': 1}.obs;
    const Object? none = null;
    const Object number = 1;
    expect(map[none], isNull);
    expect(map[number], isNull);
    expect(map['a'], 1);
  });

  test('toJson of plain values, and of a model', () {
    final json = {
      'int': 3.obs,
      'double': 1.5.obs,
      'string': 'a'.obs,
      'bool': true.obs,
      'null': Rxn<int>(),
      'nullable': Rxn<int>(4),
      'list': Rx<List<int>>([1]),
      'model': Rx(_Model()),
    };
    expect(
      jsonEncode(json),
      '{"int":3,"double":1.5,"string":"a","bool":true,"null":null,'
      '"nullable":4,"list":[1],"model":{"id":1}}',
    );
  });

  group('an edit whose source throws part-way notifies what it changed', () {
    void check(
      BrookListenable<Object?> rx,
      void Function() edit,
      Object expected,
    ) {
      var n = 0;
      rx.addListener(() => n++);
      expect(edit, throwsStateError);
      expect(rx.peek, expected);
      expect(n, 1);
    }

    test('RxList.addAll', () {
      final list = [1].obs;
      check(list, () => list.addAll(_failsAfter(2)), [1, 2]);
    });

    test('RxList.setAll', () {
      final list = [1, 1].obs;
      check(list, () => list.setAll(0, _failsAfter(2)), [2, 1]);
    });

    test('RxSet.addAll', () {
      final set = {1}.obs;
      check(set, () => set.addAll(_failsAfter(2)), {1, 2});
    });
  });
}
