import 'package:fluxy/fluxy.dart';
import 'package:material_ui/material_ui.dart';

import 'todos_controller.dart';

final todosController = Dep(() => TodosController());

class TodosBinding extends Binding {
  @override
  void dependencies() => todosController.register();
}

class TodosPage extends StatefulWidget {
  const TodosPage({super.key});

  @override
  State<TodosPage> createState() => _TodosPageState();
}

class _TodosPageState extends State<TodosPage> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _submit(TodosController c) {
    c.add(_input.text);
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = todosController.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('demo_todos'.tr),
        actions: [
          IconButton(
            tooltip: 'clear_done'.tr,
            onPressed: c.clearDone,
            icon: const Icon(Icons.cleaning_services_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('new-todo'),
                    controller: _input,
                    decoration: InputDecoration(hintText: 'new_todo'.tr),
                    onSubmitted: (_) => _submit(c),
                  ),
                ),
                IconButton.filled(
                  tooltip: 'add'.tr,
                  onPressed: () => _submit(c),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              key: const Key('search'),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'search'.tr,
              ),
              onChanged: (q) => c.query.value = q,
            ),
          ),
          Obx(
            () => SegmentedButton<TodoFilter>(
              segments: [
                for (final f in TodoFilter.values)
                  ButtonSegment(value: f, label: Text('filter_${f.name}'.tr)),
              ],
              selected: {c.filter.value},
              onSelectionChanged: (s) => c.filter.value = s.first,
            ),
          ),
          Expanded(
            child: Obx(() {
              final items = c.visible.value;
              if (items.isEmpty) return Center(child: Text('nothing_here'.tr));
              return ListView(
                children: [
                  for (final todo in items)
                    Dismissible(
                      key: ValueKey(todo.id),
                      onDismissed: (_) => c.remove(todo),
                      child: CheckboxListTile(
                        value: todo.done,
                        onChanged: (_) => c.toggle(todo),
                        title: Text(
                          todo.title,
                          style: todo.done
                              ? const TextStyle(
                                  decoration: TextDecoration.lineThrough,
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              );
            }),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Obx(() => Text('todos_left'.trCount(c.remaining.value))),
          ),
        ],
      ),
    );
  }
}
