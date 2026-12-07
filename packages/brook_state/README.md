# brook_state

State management: `.obs` / `Rx*`, `RxList/Map/Set`, `Obx`, `BrookController`, `StateMixin`, workers (`ever`, `debounce` ...) and dependency injection (`Dep<T>` handles, page bindings, `DependencyScope`).

## Dependencies

Every dependency is a top-level `Dep`. Widgets are plain `StatelessWidget` / `StatefulWidget` and read it with `.of(context)`. A page that owns a controller registers it in its `Binding`.

```dart
final api = Dep<Api>(() => HttpApi());           // app-wide: built on first use, kept
final product = Dep(() => ProductController());  // page-owned: see the binding

class ProductBinding extends Binding {
  @override
  void dependencies() => product.register(); // this page's own, closed with it
}

class ProductView extends StatelessWidget {
  const ProductView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = product.of(context);
    return Obx(() => Text(controller.title.value));
  }
}

// tests: api.overrideWith(FakeApi());
```

- **Why `Dep`:** the handle is its own key (no type keys or string tags, no two registrations colliding), a reference you can find usages of, and `.overrideWith(fake)` swaps it in a test without touching the code under test.
- **Why `.of(context)`:** it looks from the widget's place in the tree: the page's scope (its bindings), the enclosing `DependencyScope`s, then the root. Two pages of the same type on the stack (`/product/1` under `/product/2`) each get their own controller, also while the other is on top. A handle found nowhere is registered in the root. `handle()` without a context takes the newest open scope that has it, so keep it for app-wide handles and code outside widgets (services, redirects, tests).
- `handle.register()` in a `Binding` (or a `DependencyScope(dependencies: ...)`) gives that page or subtree its own instance; `handle.put(x)` registers a ready instance in the current scope, replacing (and closing) one there; `handle.delete()` closes it, and the builder stays, so the next read builds a new one (`delete(force: true)` removes it). `Dep(..., permanent: true)` instances and `BrookService`s need `force`.
- Tests: `handle.overrideWith(fake)` wins over every registration until `Brook.clearOverrides()` or `Brook.resetInstance()`, which closes every instance, newest first.
- Coming from GetX's `put` / `find`, `GetView`, `GetBuilder` or `Bind`: [MIGRATING.md](../../MIGRATING.md).

## Changing state

An Rx notifies when it gets a new value (`value = …`, `list[i] = …`, `add`, `removeWhere`, `map[k] = …` …), never because something inside its old value changed. `refresh()` is `@protected`: there is a public way to say each kind of change.

- **Immutable edits** (maps and lists as rows, JSON documents): `list.patch(i, {'done': true})`, `map.patch(key, {...})`, `map.addEntry(key, v)`, `doc.setIn(['Places', 0, 'Name'], 'x')`, `doc.editListIn(path, (l) => l.add(x))`. Only the edited path is copied; the rest is shared. The map helpers work on any `RxMap<K, V>`, untyped `{}.obs` included.
- **Rows that are mutable objects** edited in place (`item.price = 3`): store the same object back, `items[i] = item`. That notifies, and it is the way to say "this row changed". After an `await`, look the row up again by identity, since rows may have moved:

  ```dart
  item.finalPrice = price;
  final i = items.peek.indexWhere((e) => identical(e, item));
  if (i >= 0) items[i] = item;
  ```

- **Derived values** (a total, a balance shown on another list's cards): read both sources in the `Obx`, or in a `Computed` over both, instead of refreshing one list when the other changes.

### A report over big lists

A summary that scans every row (totals, a ledger) inside `Obx` runs on every rebuild of that widget, including rebuilds caused by something else it reads (a setting). Put the scan in a `Computed`: it recomputes only when a list it read changes, and the `Obx` reads one value.

```dart
class Summary extends BrookController {
  late final Computed<num> total;

  @override
  void onInit() {
    super.onInit();
    total = Computed(() => sales.fold<num>(0, (s, f) => s + f['Total']));
  }
}

Obx(() => Text('${summary.total.value}  ${settings.currency.value}'));
```

A `Computed` made in `onInit` / `onReady` is disposed with its controller; elsewhere, call `dispose()`.

A `Computed` that always reads the same values, whatever they hold (a sum over a fixed list of cells, a formula over fields it always reads), can say so: `Computed(fn, fixedSources: true)`. Release builds then track only its first run and read untracked afterwards, about 25% faster over 1,000 sources. Debug builds keep tracking and throw a `StateError` (at the read) if a run reads different values, so a wrong promise shows up during development. Leave it off when what it reads depends on a condition.

Depends on: brook_core.

Part of [Brook](../../BROOK.md), a fork of GetX (MIT, © Jonny Borges).
