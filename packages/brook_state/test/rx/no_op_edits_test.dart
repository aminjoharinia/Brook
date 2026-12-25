import 'package:brook_state/brook_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// How often [rx] notifies while [edit] runs.
int notified(BrookListenable<Object?> rx, void Function() edit) {
  var n = 0;
  final stop = rx.addListener(() => n++);
  edit();
  stop();
  return n;
}

void main() {
  group('an edit that changes nothing does not notify', () {
    test('RxList', () {
      final list = [1, 2].obs;
      final edits = <String, void Function()>{
        'remove': () => list.remove(9),
        'removeWhere': () => list.removeWhere((e) => e == 9),
        'retainWhere': () => list.retainWhere((e) => e < 9),
        'removeRange': () => list.removeRange(1, 1),
        'replaceRange': () => list.replaceRange(1, 1, const []),
        'addAll': () => list.addAll(const []),
        'insertAll': () => list.insertAll(0, const []),
        'length': () => list.length = 2,
      };
      edits.forEach((name, edit) {
        expect(notified(list, edit), 0, reason: name);
      });
      expect(list, [1, 2]);
      final empty = <int>[].obs;
      expect(notified(empty, empty.clear), 0);
      expect(notified(empty, () => empty.assignAll(const [])), 0);
    });

    test('RxMap', () {
      final map = {'a': 1}.obs;
      final edits = <String, void Function()>{
        'remove': () => map.remove('x'),
        'removeWhere': () => map.removeWhere((k, v) => v == 9),
        'addAll': () => map.addAll(const {}),
        'addEntries': () => map.addEntries(const []),
      };
      edits.forEach((name, edit) {
        expect(notified(map, edit), 0, reason: name);
      });
      final empty = <String, int>{}.obs;
      expect(notified(empty, empty.clear), 0);
      expect(notified(empty, () => empty.updateAll((k, v) => v)), 0);
      expect(notified(empty, () => empty.assignAll(const {})), 0);
    });

    test('RxSet', () {
      final set = {1, 2}.obs;
      final edits = <String, void Function()>{
        'addAll': () => set.addAll([1, 2]),
        'removeAll': () => set.removeAll([9]),
        'retainAll': () => set.retainAll([1, 2, 9]),
        'removeWhere': () => set.removeWhere((e) => e == 9),
        'retainWhere': () => set.retainWhere((e) => e < 9),
      };
      edits.forEach((name, edit) {
        expect(notified(set, edit), 0, reason: name);
      });
      final empty = <int>{}.obs;
      expect(notified(empty, empty.clear), 0);
      expect(notified(empty, () => empty.assignAll(const [])), 0);
    });

    test('so it keeps the redo steps', () async {
      final list = [1].obs;
      final history = list.withHistory();
      list.add(2);
      await pumpEventQueue();
      history.undo();
      list.remove(9);
      await pumpEventQueue();
      expect(history.canRedo, isTrue);
      history.redo();
      expect(list, [1, 2]);
      history.dispose();
    });
  });

  test('an edit that changes something still notifies once', () {
    final list = [1, 2, 3].obs;
    expect(notified(list, () => list.remove(1)), 1);
    expect(notified(list, () => list.replaceRange(0, 1, [7])), 1);
    expect(notified(list, () => list.assignAll(const [])), 1);
    expect(list, isEmpty);
    final map = <String, int?>{'a': null, 'b': 1}.obs;
    expect(notified(map, () => map.remove('a')), 1); // its value is null
    expect(notified(map, () => map.addAll({'b': 2})), 1); // same length
    expect(notified(map, () => map.assignAll(const {})), 1);
    expect(map, isEmpty);
    final set = {1, 2}.obs;
    expect(notified(set, () => set.assignAll([3, 4])), 1); // same length
    expect(notified(set, set.clear), 1);
  });

  group('RxMap.assignAll copies the map', () {
    test('which stays as it was', () {
      final defaults = {'x': 1};
      final map = <String, int>{}.obs..assignAll(defaults);
      map['x'] = 9;
      map['y'] = 2;
      expect(defaults, {'x': 1});
      defaults['z'] = 3;
      expect(map, {'x': 9, 'y': 2});
    });

    test('a const one can be edited afterwards', () {
      final map = <String, int>{}.obs..assignAll(const {'x': 1});
      map['x'] = 2;
      expect(map, {'x': 2});
    });

    test('so does another RxMap', () {
      final other = {'x': 1}.obs;
      final map = <String, int>{}.obs..assignAll(other);
      map['x'] = 2;
      expect(other, {'x': 1});
    });
  });
}
