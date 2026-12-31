# Changelog

All Brook packages share one version and one release history: [BROOK.md](https://github.com/aminjoharinia/Brook/blob/main/BROOK.md#changes-from-upstream). Brook was named Fluxy up to v2.2.0; [MIGRATING.md](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md) moves an app from Fluxy or GetX.

## 3.8.0

(There was no `brook_state` 3.6 or 3.7: all Brook packages have one version again.)

- New: `RxListener` runs a function when a value changes, to show a snackbar or a dialog or to open a page, without a `StatefulWidget`. It takes an Rx, a `Computed`, async data or any `ValueListenable`, never rebuilds its child, and stops when it leaves the tree. `when:` picks the changes, with the value before and the new one. For a change made during a build it waits for the end of the frame.

## 3.5.2

- Fix: data kept by a failed reload of an `AsyncComputed` or `AsyncFamily` entry still goes stale after `staleTime`. One failed reload turned `staleTime` off.
- Fix: a failed load is tried again when something listens after a time without listeners, such as coming back to the screen, and by a read after `staleTime`. The error stayed until a source changed or `reload()` or `invalidate()` was called.
- Fix: `future` of an `AsyncComputed` waits for the new load while a changed source waits out its `debounce`. It gave the data of the old value.

## 3.5.1

- Fix: `RxMap.assignAll` copies the map it is given. Editing the `RxMap` afterwards changed that map too, or threw when it was `const`.
- Fix: an edit of an `RxList`, `RxMap` or `RxSet` that changes nothing (removing an item that is not there, `addAll([])`, clearing an empty one) no longer notifies. It rebuilt widgets, and an `RxHistory` dropped its redo steps.
- Fix: `ScrollMixin` loads again after an `onEndScroll` or `onTopScroll` that threw. One failed load stopped it for good.
- Fix: closing a scope (or `Brook.reset()`) closes everything in it even if one `onClose` throws. The others stayed open. The error is still thrown, at the end.
- Fix: an `RxMap` read with a key it cannot hold (null, or of another type) gives null, as a `Map` does. It threw.
- Fix: `toJson()` of an Rx holding a number, string, bool, list or map returns that value. It threw, so `jsonEncode` of `3.obs` did too.
- Fix: `addAll`, `insertAll` or `setAll` given an iterable that throws part-way notifies about the items it did store. The screen kept showing the old ones.
- Fix: removing a listener from a closed Rx or a disposed `Computed` does nothing, as with Flutter's `ChangeNotifier`. In debug builds it threw when a `ValueListenableBuilder` went away after the value it showed.
- Fix: `RxList.reorder` with an index out of range throws before it changes the list (it lost the item), and one that moves nothing no longer notifies.

## 3.5.0

- Fix: an `RxCommand` run after `cancel()` settles when it is done. While the cancelled action was still running, the status stayed loading (`droppable` and `concurrent`).
- Fix: an `AsyncComputed` / `AsyncFamily` entry given data by `setData` before its first load follows its sources. It never loaded again by itself, since only running the loader tells what it depends on. The data is shown at once, as before, and now confirmed by one load in the background when it is first listened to. A plain read still loads nothing. If that load fails, `when` builds `error` unless `skipError: true`.

## 3.4.0

- `Brook.traceRebuilds = .changes` (debug builds; `.off`, `.changes`, `.all`): prints why each `Obx` rebuilds: the value that changed, what it was before, and the code that wrote it, through `Computed`s too. `rx.named('count')` names a value in that output. `.changes` counts what only rebuilt along, equal rebuilds and fast repeats instead of listing them. `Brook.traceRebuildsOnly = {HomePage, CartController}` limits it to pages and controllers.
- Fix: a controller first made inside an `Obx` or a `Computed` no longer subscribes it to what the controller's constructor, `onInit` and `onClose` read. The widget could build twice at first when `onInit` wrote a value it had read, and a stream bound with `bindStream` in `onInit` was cancelled when that widget went away. An `Obx` that itself reads no Rx, and only worked because of those reads, now throws `ObxError` on its first build (it did on its second).

## 3.3.0

- **Breaking: an Rx notifies only when it is given a new value.** `refresh()` is gone (the library's own notify call is the protected `notifyChange()`), and so is every way to announce an object edited in place: `list[i] = item` and `map[k] = v` with the object already there, `rx.update(fn)` returning the object it was given, and `setSuccess` / `status = success` with the data already shown no longer notify (debug builds log a warning); `RxSet.update` and `Rx.trigger` are removed (an event uses a new value each time: a counter, a new event object). `rx.update` takes `T Function(T value)`. Give a new value instead: `copyWith`, `patch`, `setIn`. See MIGRATING.md, "Changing state".
- Undo and redo: `rx.withHistory()` and `RxHistory([a, b, ...])` record the changes of one or more Rx values on one timeline. One synchronous run of changes is one step (the sources in `coalesce:` join quick writes such as typing, the others keep one step per action), `undo` / `redo` restore every source at once, and `canUndo`, `canRedo` and `isDirty` are reactive. `markClean` / `revert` track unsaved changes. `onRestore: (changed) {...}` re-syncs what follows from restored values (it runs untracked), `untracked(() {...})` writes without recording, `checkpoint()` ends the current step. `rx.bindText(controller)` / `TextBinding(controller, read:, write:, format:, parse:)` keep a `TextEditingController` and a value in step both ways, so an undo shows in the field. `history.group(() async { ... })` makes an action with `await`s one step, and with `undoOnError: true` a failed action undoes itself. `RxList`, `RxMap` and `RxSet` are undoable too (the history keeps shallow copies, through the new protected `copyValue`).
- Undo and redo: `onRestore` may be async; `isRestoring` (reactive) and `restoring` (a Future) follow its work, and `restoreCount` tells async work that an undo came after it. `rows.bindRowText(controller, key:, keyOf:, read:, update: / write:)` binds a field of a list row by its key, so rows added or removed above it do not move it; with neither `update` nor `write` it only shows the row. The row bindings of one list share one listener and an edit wakes only the changed row's bindings. A `TextBinding` rewrites its field only when its value changes, so text still being typed stays when something else changes.
- Fix: an Rx equals itself. `RxList`, `RxMap` and `RxSet` did not (`items == items` was false, since an RxList is itself a List and was compared with its own value), so `[items].contains(items)` and `onRestore`'s `changed.contains(items)` were false.

## 3.1.0

- Async data: `AsyncComputed` (an async value over Rx sources: lazy, reloads when what it read changes, newest load wins, cancellation, `reload` / `invalidate` keep the data, `staleTime`, `retries`, `setData`) and `AsyncFamily` (cached by key, evicted after `cacheTime` without listeners, `maxSize`, `invalidateWhere`). `BrookStatus` gains `when`, `maybeWhen`, `whenData`, `requireData` and `BrookStatus.guard`; `RxFuture.when` takes `empty`, `skipLoadingOnRefresh` and `skipError`.

## 3.0.1

- First release on pub.dev. Same code as 3.0.0 (the Fluxy → Brook rename); the packages now depend on each other by version.
