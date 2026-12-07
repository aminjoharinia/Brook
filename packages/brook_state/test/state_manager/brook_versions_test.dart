import 'package:flutter_test/flutter_test.dart';
import 'package:brook_state/brook_state.dart';

/// Which reads record versions: a subscribed Computed, Obx and BrookX skip
/// plain sources' versions; everything that compares versions still works.
void main() {
  test('subscribed while a plain source changed, then asleep: right value,'
      ' one recompute at most', () {
    final a = 1.obs, b = 1.obs;
    var runs = 0;
    final c = Computed(() {
      runs++;
      return a.value + b.value;
    });
    final remove = c.addListener(() {});
    a.value = 2; // recorded no version for a
    expect(c.value, 3);
    remove(); // asleep: versions unknown
    final before = runs;
    expect(c.value, 3);
    expect(runs - before, lessThanOrEqualTo(1));
    final after = runs;
    expect(c.value, 3);
    expect(runs, after, reason: 'versions known again: no recompute');
    b.value = 5;
    expect(c.value, 7);
  });

  test('woken again after sleeping: marks work', () {
    final a = 1.obs;
    final c = Computed(() => a.value * 10);
    var r = c.addListener(() {});
    r();
    a.value = 2;
    expect(c.value, 20);
    var calls = 0;
    r = c.addListener(() => calls++);
    a.value = 3;
    expect(calls, 1);
    expect(c.value, 30);
  });

  test('an unsubscribed Computed over a subscribed one sees its changes', () {
    final a = 1.obs;
    final mid = Computed(() => a.value + 1);
    mid.addListener(() {});
    var runs = 0;
    final top = Computed(() {
      runs++;
      return mid.value * 2;
    });
    expect(top.value, 4);
    expect(top.value, 4);
    expect(runs, 1);
    a.value = 5;
    expect(top.value, 12);
    expect(runs, 2);
  });

  test('an Effect still skips a run when nothing it read changed', () {
    final a = 1.obs;
    final mid = Computed(() => a.value.isEven);
    var runs = 0;
    final e = effect(() {
      runs++;
      mid.value;
    });
    expect(runs, 1);
    a.value = 3; // mid stays false
    expect(runs, 1);
    a.value = 4;
    expect(runs, 2);
    e.dispose();
  });
}
