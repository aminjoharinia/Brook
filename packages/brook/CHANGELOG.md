# Changelog

All Brook packages share one version and one release history: [BROOK.md](https://github.com/aminjoharinia/Brook/blob/main/BROOK.md#changes-from-upstream). Brook was named Fluxy up to v2.2.0; [MIGRATING.md](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md) moves an app from Fluxy or GetX.

## 3.3.1

- README: the benchmark chart comes right after the introduction. No code change; the other packages stay at 3.3.0.

## 3.3.0

- Re-exports brook_state 3.3.0. **Breaking:** an Rx notifies only when it is given a new value; `refresh()`, `trigger()` and `RxSet.update` are removed (MIGRATING.md, "Changing state").
- New: undo and redo (`RxHistory`, `rx.withHistory()`), text fields bound to values (`bindText`, `bindRowText`, `TextBinding`).

## 3.1.0

- Re-exports the new async data API of brook_state 3.1.0: `AsyncComputed`, `AsyncFamily`, `BrookStatus.when` / `maybeWhen` / `whenData` / `requireData` / `guard`.

## 3.0.1

- First release on pub.dev. Same code as 3.0.0 (the Fluxy → Brook rename); the packages now depend on each other by version.
