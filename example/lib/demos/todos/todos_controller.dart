import 'package:brook/brook.dart';

/// An immutable row: an edit stores a new [Todo], so the list notifies.
class Todo {
  const Todo(this.id, this.title, {this.done = false});
  final int id;
  final String title;
  final bool done;

  Todo copyWith({String? title, bool? done}) =>
      Todo(id, title ?? this.title, done: done ?? this.done);
}

enum TodoFilter { all, active, done }

class TodosController extends BrookController {
  final todos = <Todo>[
    const Todo(1, 'Read the getting-started guide', done: true),
    const Todo(2, 'Try a typed route'),
    const Todo(3, 'Write a widget test'),
  ].obs;
  final filter = TodoFilter.all.obs;

  /// What the search field holds, and the query applied to the list: the
  /// list filters 300 ms after the last keystroke (a `debounce` worker).
  final query = ''.obs;
  final appliedQuery = ''.obs;

  late final Computed<List<Todo>> visible;
  late final Computed<int> remaining;
  var _nextId = 4;

  @override
  void onInit() {
    super.onInit();
    // Workers and Computeds made here are disposed with the controller.
    debounce(
      query,
      (q) => appliedQuery.value = q.trim().toLowerCase(),
      time: const Duration(milliseconds: 300),
    );
    visible = Computed(() {
      final q = appliedQuery.value;
      return [
        for (final t in todos)
          if (switch (filter.value) {
                TodoFilter.all => true,
                TodoFilter.active => !t.done,
                TodoFilter.done => t.done,
              } &&
              (q.isEmpty || t.title.toLowerCase().contains(q)))
            t,
      ];
    });
    remaining = Computed(() => todos.where((t) => !t.done).length);
  }

  void add(String title) {
    final text = title.trim();
    if (text.isEmpty) return;
    todos.add(Todo(_nextId++, text));
  }

  void toggle(Todo todo) {
    final i = todos.indexWhere((t) => t.id == todo.id);
    if (i >= 0) todos[i] = todos[i].copyWith(done: !todos[i].done);
  }

  void remove(Todo todo) => todos.removeWhere((t) => t.id == todo.id);

  void clearDone() => todos.removeWhere((t) => t.done);
}
