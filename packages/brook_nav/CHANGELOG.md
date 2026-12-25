# Changelog

All Brook packages share one version and one release history: [BROOK.md](https://github.com/aminjoharinia/Brook/blob/main/BROOK.md#changes-from-upstream). Brook was named Fluxy up to v2.2.0; [MIGRATING.md](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md) moves an app from Fluxy or GetX.

## 3.5.1

- Fix: `SnackbarController.close` threw for a snackbar still waiting for its turn (now never shown), for one already closed (now does nothing), and later on after `close(withAnimations: false)`, when the snackbar's timer ran out.
- Fix: removing (or replacing) a `BrookApp` while a snackbar shows no longer throws. The snackbar was disposed twice, and the app's own cleanup did not finish.
- Fix: `cancelAllSnackbars` completes the `future` of the snackbars still waiting, and one shown while the current one slides out stays known to `isSnackbarOpen` and `closeCurrentSnackbar`.
- Fix: `parameters:` added to an address keep its repeated query values (`/s?tag=a&tag=b` lost `tag=a`).

## 3.5.0

- Fix: the system back button asks the `PopScope` (or `Form`) of the page it would close, nested pages included. It closed the page anyway; only dialogs and sheets could refuse. `Brook.back()` still closes without asking.
- Fix: the system back button closes an open drawer (or anything else with a `LocalHistoryEntry`, such as `Scaffold.showBottomSheet`) before it pops the page. It closed the page with it.
- Fix: on Android 13 and later, back closed the whole app when a drawer was open on the first page, or when nested pages in one shell had a page to go back to. The system was not told that the app wants the press.
- Fix: a slow async redirect no longer blocks the way out. `Brook.back()`, the back button and the browser's back cancel a navigation still waiting for its redirect, and `offAll` / `offAllNamed` apply at once instead of after it. The future of a cancelled navigation completes with null at once. Other navigations still wait, in call order.
- Fix: an address that cannot be decoded (`/item?q=%FF`) opens the unknown page. It threw a `FormatException`.
- Fix: going up a level (`PopMode.page`, a pop inside a `BrookRouterOutlet`) keeps parameters with special characters. The parent's address was rebuilt from the decoded one: the id `a?b` became `a`, `x/y` crashed, and a shell at `/user/a%20b` lost its state. `RouteMatch.paths` has the encoded address of each page; a page's `name` stays the decoded one.
- Changed: going back while a page waits for its redirect stays on the current page and cancels the waiting one; before, the press took effect after the redirect. Nested pages are keyed by their encoded address.

## 3.4.0

- Released with brook_state 3.4.0 (why a widget rebuilt); no change in this package.

## 3.3.0

- Released with brook_state 3.3.0 (an Rx notifies only for a new value, undo and redo); no change in this package.

## 3.1.0

- Released with brook_state 3.1.0 (async data); no change in this package.

## 3.0.1

- First release on pub.dev. Same code as 3.0.0 (the Fluxy → Brook rename); the packages now depend on each other by version.
