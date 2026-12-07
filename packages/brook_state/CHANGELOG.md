# Changelog

All Brook packages share one version and one release history: [BROOK.md](https://github.com/aminjoharinia/Brook/blob/main/BROOK.md#changes-from-upstream). Brook was named Fluxy up to v2.2.0; [MIGRATING.md](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md) moves an app from Fluxy or GetX.

## 3.1.0

- Async data: `AsyncComputed` (an async value over Rx sources: lazy, reloads when what it read changes, newest load wins, cancellation, `reload` / `invalidate` keep the data, `staleTime`, `retries`, `setData`) and `AsyncFamily` (cached by key, evicted after `cacheTime` without listeners, `maxSize`, `invalidateWhere`). `BrookStatus` gains `when`, `maybeWhen`, `whenData`, `requireData` and `BrookStatus.guard`; `RxFuture.when` takes `empty`, `skipLoadingOnRefresh` and `skipError`.

## 3.0.1

- First release on pub.dev. Same code as 3.0.0 (the Fluxy → Brook rename); the packages now depend on each other by version.
