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

An Rx notifies when it gets a new value (`value = …`, `list[i] = …`, `add`, `removeWhere`, `map[k] = …` …), and only then. There is no `refresh()` or `trigger()`, and no other way to announce a change without a new value: an object edited in place and stored back (`items[i] = item`, `rx.update((m) => m..name = 'x')`, `setSuccess(sameList)`) notifies nothing, and debug builds log a warning. That is what keeps derived values, `RxHistory` (undo) and the UI in step: what notified is always a new value, and the old one is intact.

- **Immutable edits** (maps and lists as rows, JSON documents): `list.patch(i, {'done': true})`, `map.patch(key, {...})`, `map.addEntry(key, v)`, `doc.setIn(['Places', 0, 'Name'], 'x')`, `doc.editListIn(path, (l) => l.add(x))`. Only the edited path is copied; the rest is shared. The map helpers work on any `RxMap<K, V>`, untyped `{}.obs` included.
- **Rows that are objects:** give them `copyWith` and replace the row, `items[i] = item.copyWith(price: 3)`; for a model in an Rx, `invoice.update((i) => i.copyWith(note: 'x'))`. After an `await`, look the row up again by identity, since rows may have moved:

  ```dart
  final i = items.peek.indexWhere((e) => identical(e, item));
  if (i >= 0) items[i] = item.copyWith(finalPrice: price);
  ```

- **An object you cannot copy** (a third-party object that changes inside): keep a version number next to it, `final mapVersion = 0.obs;`, read it in the `Obx` and bump it after the change (`mapVersion.value++`).
- **Events** ("scroll to top", "show this message", again and again): give each one a new value, a counter (`scrollToTop.value++`) or a new event object (a class without its own `==` is a new value every time).

- **Derived values** (a total, a balance shown on another list's cards): read both sources in the `Obx`, or in a `Computed` over both, instead of refreshing one list when the other changes.

### Showing a snackbar when a value changes

`RxListener` runs a function on each change, in the widget tree: a snackbar, a dialog, another page.

```dart
RxListener(
  cart.error, // an Rx, a Computed, async data or any ValueListenable
  listener: (context, error) {
    if (error != null) Brook.snackbar('Cart', error);
  },
  child: const CartView(),
);
```

It does not run for the first value, never rebuilds its child, and stops when it leaves the tree. `when: (previous, current) => ...` picks the changes it runs for. A change made while widgets build waits for the end of the frame, so a dialog can open. In a controller, use `ever` or `effect`.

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

## Why did this rebuild?

Turn tracing on before `runApp`, and debug builds print a reason for every `Obx` that rebuilds because of an Rx:

```dart
void main() {
  Brook.traceRebuilds = .changes;
  runApp(const MyApp());
}
```

```
↻ Obx (lib/counter_page.dart:14:9) rebuilt
    count: 0 → 1
      written by CounterController.increment (package:app/counter_controller.dart:6:5)
    + 4 Obx below it
```

It shows the value that changed, what it was when the widget last built, and the innermost call in your own code that wrote it (also after an `await` or inside a batch). For a `Computed` it names the values behind it that were written.

**Levels**

| | Prints |
|---|---|
| `.off` | nothing (the default) |
| `.changes` | the rebuilds an Rx caused. The rest is counted in one line: the `Obx`es below one that rebuilt, those that rebuilt with a `setState`, and equal ones (`4 × Obx`, the tiles of a list). One that rebuilds more than 3 times within a second (an animation, a loop) is counted once a second from there on |
| `.all` | every rebuild on its own, as it happens |

**One page or controller**

```dart
Brook.traceRebuildsOnly = {HomePage, CartController};
```

A widget's type keeps the rebuilds below that widget; a controller's type keeps the rebuilds its values caused, on any page. An empty set means everything. Set it in `main` too: a controller's values are known by having been created while tracing was on. On the web that needs a controller made by its `Dep` (not handed to `put`).

**Names:** an Rx does not know the name of its field. Give it one, `final count = 0.obs.named('count');`, or it is shown by its type and where it was created (`RxInt from CounterController (…:3:17)`; only the type if it was created before tracing was on).

- A long value is shown from where it differs. A collection of more than 5 items is shown by its size only, so a replaced row reads "changed, still shown as a List of 12"; so does an object without a `toString`.
- It covers `Obx`, `Observer`, `ObxValue` and `ObxStatelessWidget`. A widget that listens on its own (`addListener`, `ValueListenableBuilder`) prints nothing.
- Every write records a stack trace while it is on, so leave it off otherwise. Profile and release builds ignore it.

## Undo and redo

Undo and redo for the state you keep in Rx values, in a few lines. Brook already asks for new values instead of edits in place, so every write leaves the old value intact and a history only has to keep it. What follows from those values outside them (text fields, a database, a server) is yours to bring along, and the tools below make that short. Ask for a history with `withHistory()`, or give `RxHistory` several Rx values to share one timeline:

```dart
class InvoiceController extends BrookController {
  final lines = <Line>[].obs;
  final customer = Rxn<Customer>();
  final note = ''.obs;
  final noteField = TextEditingController();

  // One timeline for the whole form. Typing in the note is one step per word.
  // own(): disposed with the controller, wherever the field is first read.
  late final history = own(RxHistory(
    [lines, customer, note],
    coalesce: [note],
    // What follows from the restored values but is not one of them.
    onRestore: (changed) async {
      if (changed.contains(lines)) await stock.reconcile(lines.peek);
    },
  ));

  @override
  void onInit() {
    super.onInit();
    note.bindText(noteField); // an undo shows in the field
  }

  void addLine(Line line) => lines.add(line);

  void deleteLine(int i) {
    lines.removeAt(i);
    // No "are you sure?" dialog: a mistake is one tap to fix.
    Brook.snackbar('Line deleted', '',
        mainButton: TextButton(onPressed: history.undo, child: const Text('Undo')));
  }

  // Awaits included, one step. If the server refuses, the change undoes itself.
  Future<void> changeCustomer(Customer c) => history.group(() async {
        customer.value = c;
        lines.value = await api.repriceFor(c, lines);
      }, undoOnError: true);

  Future<void> load(String id) async {
    final invoice = await api.invoice(id);
    lines.value = invoice.lines;
    customer.value = invoice.customer;
    history.clear(); // loading is not an undo step
  }

  Future<void> save() async {
    await api.save(lines, customer.value, note.value);
    history.markClean();
  }
}

// A toolbar that enables itself.
Obx(() => Row(children: [
  IconButton(icon: const Icon(Icons.undo), onPressed: c.history.canUndo ? c.history.undo : null),
  IconButton(icon: const Icon(Icons.redo), onPressed: c.history.canRedo ? c.history.redo : null),
]));

// "You have unsaved changes".
Obx(() => c.history.isDirty ? const UnsavedBadge() : const SizedBox());
```

- **One action, one step.** Everything changed in one synchronous run of code (a tap handler, a batch) is one step, over every source it touched, so "apply template" undoes as a whole, not field by field. The step ends with the microtask, so writes after an `await` would start a new one. `checkpoint()` ends the step now: between typing in a row and pressing that row's +, or to mark a point the user can undo back to.
- **Async actions.** `history.group(() async { ... })` records everything the action changes, `await`s included, as one step, and returns what the action returns. What changed before it is its own step. While a group runs, every change of its sources joins the step, also one made by other code during an `await`; groups that nest or overlap share one step. Pressing undo while it runs undoes what it did so far, and the rest becomes a new step.
- **Optimistic edits.** `group(..., undoOnError: true)`: when the action throws, its changes are undone (and not offered to redo) before the error is rethrown. The screen changes at once, and a refused request puts it back.
- **Typing.** The sources listed in `coalesce:` (text fields) join writes closer together than `coalesceWithin` (500 ms) into one step, so a typed word is one step, not one per letter. The other sources keep one step per action: two quick taps on "Add line" stay two steps. A change to another source ends the typing step, typing in another coalesced field starts its own step, and one action that writes the field and other values together stays one step. For a single Rx: `note.withHistory(coalesce: true)`. A step whose values end as they began (typed, then deleted) is dropped.
- **Text fields.** A `TextEditingController` does not follow an Rx by itself, so an undo would not show in the field. `rx.bindText(controller)` keeps the two in step both ways; give it `format:` / `parse:` for numbers (`parse` throws while the text is not a value yet, and text that already means the value, "1,000" for 1000, is left alone with its cursor). A field is rewritten only when its value changes, so text still being typed stays when something else does. `TextBinding(controller, read: ..., write: ...)` binds anything else.
- **Fields of list rows.** Bind them by the row's key, not its index: rows removed or added above it (by the user or an undo) would move an index binding to another row. `lines.bindRowText(field, key: line.id, keyOf: (l) => l.id, read: (l) => l.qty, update: (l, q) => l.copyWith(qty: q), parse: ...)` stores the new row where the row is now; `write: (l, q) { ... }` instead stores it yourself (to recalculate totals too), and with neither the field only shows the row and keeps its own `onChanged`. An edit of another row, or of another field of this row, leaves the field's text alone (a search half typed in it stays). While the row is removed the binding does nothing, and an undo that brings the row back shows its value again, so a binding per row can live as long as the controller. The bindings of one list share one listener, and an edit wakes only the bindings of the row it replaced, so typing in a 400-row list costs about what it does in a 20-row one. Give the row widgets a key too (`key: ValueKey(line.id)` in a `ListView.builder`): without one, Flutter draws the next row in a deleted row's widgets, cursor included, and typing or Ctrl+Z goes to the wrong row.
- **After an undo.** `onRestore: (changed) { ... }` runs after `undo`, `redo`, `revert` and an `undoOnError` rollback, with the sources they wrote back: re-sync what follows from them (stock entries, a total kept elsewhere). Use it instead of wrapping `undo` in a method of your own, so `onPressed: history.undo` and keyboard shortcuts still do everything. A source written from it is not a new step.
- **Async work after an undo.** `onRestore` may be `async` (a database to write back). While its work runs `isRestoring` is true (reactive: disable Save meanwhile), and `await history.restoring` waits until every restore's work is done (a test, an action that needs the result). Only the part before its first `await` is untracked: wrap a source written after it in `history.untracked`. Work that may finish after the next undo compares `history.restoreCount` before and after its `await` and drops an out-of-date result. An error after an `await` is reported with `FlutterError.reportError`.
- **Writes that are not edits.** `history.untracked(() { ... })` writes without recording: a value that follows from others, or data that arrived from the server while editing. Nothing becomes a step and redo stays; an undo of an earlier step still puts back what that step changed. Loading a whole document is simpler: write it, then `clear()`.
- **Undo and redo.** `undo()` and `redo()` return false when there is nothing to do. They write every source of the step as one change, so `Computed`s, effects and `Obx` never see half of it, and they are not recorded themselves. A new change after an undo drops the steps that could have been redone, as in every editor. `limit:` (100) caps the steps kept.
- **Reactive.** `canUndo`, `canRedo`, `undoCount`, `redoCount` and `isDirty` subscribe the `Obx` or `Computed` that reads them.
- **Unsaved changes.** `markClean()` after a save. `isDirty` is true once the sources move away from that point, and false again when undo or redo brings them back. It sees only the history's sources: state kept elsewhere needs its own flag. `revert()` undoes (or redoes) back to it as steps that can be redone, and returns false when the point is more than `limit` steps away. `clear()` forgets every step.
- **Values.** A step keeps the values the sources held, and Brook notifies only for new values (`invoice.value = invoice.value.copyWith(...)`, `patch`, `setIn`), so a step is never recorded half-changed. `RxList`, `RxMap` and `RxSet` edit in place by design (`add`, `[]=`, `remove`), so their history keeps shallow copies: one copy of the collection per change, the items shared.
- **Derived data in its own Rx.** Don't store a source back as a copy only to redraw something that follows from it (a warning badge, a check result): that copy is a new value, so it becomes an undo step and drops redo. Give the derived data its own Rx (`final stockWarnings = <int, String>{}.obs;`) and leave it out of the history.
- **What it cannot undo.** It restores local state. A change the server or database already accepted is put back on screen, not there: re-sync it in `onRestore`, delay the request until the snackbar closes, or send the reverse request yourself. (A request that fails is covered by `undoOnError`.)
- **Lifetime.** A history only listens to its sources. Made in a controller's `onInit` it is disposed with the controller. As a field, wrap it in `own(...)` (as above): a `late final` field first read outside `onInit`, or in a test that builds the controller without a `Dep`, is otherwise not owned. Elsewhere, call `dispose()`. A `TextBinding` follows the same rules.

## Async data

Three tools, from simplest to most capable:

- `RxFuture(() => api.rooms())`: one load, `reload()` again, newest answer wins.
- `RxCommand(() => api.save(form), mode: ...)`: an action (submit, delete) with a rule for overlapping calls.
- `AsyncComputed` and `AsyncFamily`: data that depends on other state and is shared, cached and refreshed (what Riverpod's `FutureProvider`, its families and `autoDispose` do).

```dart
class UserController extends BrookController {
  final userId = 1.obs;

  // Reloads by itself when userId changes; the newest load wins.
  late final user = AsyncComputed((ref) async {
    final id = userId.value; // read sources before the first await
    return api.user(id);
  });
}

// Cached per key; an entry nothing shows is dropped 5 minutes later.
final posts = AsyncFamily<(int, int), List<Post>>(
  (key, ref) => api.posts(user: key.$1, page: key.$2),
  staleTime: const Duration(seconds: 30), // refetch when coming back after 30 s
  retries: 2,
);

Obx(() => posts((userId.value, page)).when(
  loading: () => const Spinner(),
  success: (list) => PostList(list),
  error: (e) => ErrorView(e),
));

RefreshIndicator(onRefresh: () => posts.reload((userId.value, page)), child: ...);
await save.run(); // an RxCommand
posts.invalidateWhere((key) => key.$1 == userId.value); // after a mutation
```

- **Lazy, tracked, newest wins.** Nothing loads until it is read or shown. The Rx values, `Computed`s and other `AsyncComputed`s (`other.future`) the loader reads before its first `await` are tracked: a change loads again (after `debounce:`, if given). A replaced load is cancelled: `ref.onCancel(token.cancel)` stops its request, and its result is ignored.
- **Status.** The value is a `BrookStatus`. `reload()` and `invalidate()` keep the old data while loading and when they fail (`isRefreshing`, `data`). A reload because a source changed starts from plain loading (the data was for other inputs) unless `keepPreviousData: true` (search results). `when` keeps showing data during a refresh unless `skipLoadingOnRefresh: false`; `skipError: true` shows the old data instead of a failed refresh's error. `maybeWhen`, `whenData`, `requireData` and `BrookStatus.guard` work on any status.
- **Caching.** With nothing listening an `AsyncComputed` holds no subscriptions but keeps its data; it loads again on the next read only if a source changed, it was invalidated, or its data is older than `staleTime`. An `AsyncFamily` entry with no listener and no load in flight is evicted after `cacheTime` (5 minutes); `maxSize` caps the number of entries (least recently used unused ones go first). Call `family(key)` each time instead of keeping an entry: an evicted one is closed.
- **Writes.** `setData(x)` sets the data without loading (an optimistic update, or a detail page seeded from a list: `posts.setData(key, list)`); follow with `invalidate()` to confirm from the server. Data set before the first load is shown at once and confirmed by one load in the background when it is first shown, because only running the loader tells what it depends on. `await user.future` gives the data once the current load is done, or the coming one while a change waits out its `debounce`.
- **Errors.** `retries: n` tries a failed load again (200 ms, doubling, at most 10 s; `retryDelay:` to change it) before the error shows. Coming back to a screen that showed an error tries once more; a plain read shows the error until `staleTime` has passed.
- Made in a controller's `onInit` (or as its `late final` field, first read there), an `AsyncComputed` or `AsyncFamily` is closed with the controller; elsewhere, `own(...)` it or call `close()` / `dispose()`.

Depends on: brook_core.

Part of [Brook](../../BROOK.md), a fork of GetX (MIT, © Jonny Borges).
