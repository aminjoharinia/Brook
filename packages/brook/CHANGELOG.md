# Changelog

All Brook packages share one version and one release history: [BROOK.md](https://github.com/aminjoharinia/Brook/blob/main/BROOK.md#changes-from-upstream). Brook was named Fluxy up to v2.2.0; [MIGRATING.md](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md) moves an app from Fluxy or GetX.

## 3.8.0

The main changes since 3.5.0, with brook_nav 3.8.0, brook_state 3.6.0, brook_i18n 3.5.1 and brook_utils 3.5.1. (There was no `brook` 3.6 or 3.7.)

From 3.8:

- New: `RxListener` shows a snackbar or a dialog, or opens a page, when a value changes, without a `StatefulWidget`.
- New: `snackbarStyle:` of the app gives all snackbars one look; `Brook.snackbarStyle` changes it while the app runs.
- Changed: `Brook.changeTheme` shows the theme it is given, also a light one while the app is dark. `switchMode: false` keeps the mode.
- Fix: open sheets and dialogs follow a theme change. Long texts and forms scroll in `Brook.defaultDialog` and in snackbars. A snackbar no longer blocks taps around it, fits after the screen turns, and is announced by screen readers.

From 3.7:

- New: with `restorationScopeId:` of the app, its pages come back when the system closed it in the background.
- Fix: a failed load of an `AsyncComputed` or `AsyncFamily` is tried again when its screen is shown again.

From 3.6:

- New: twelve page transitions (`tapReveal`, `liquid`, `cube`, `star` and more), `OutlineTransition` through your own logo or an icon, and `randomTransitions:`. `Brook.defaultTransition` and `Brook.transitionSpeed` change them while the app runs.
- Changed: when the phone is set to reduce motion, pages open with a quick fade. `reduceMotion:` of the app overrides it. A `switch` over all values of `Transition` needs the new ones, or a default.

Every change, with the fixes of 3.5.1: the changelogs of [brook_nav](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_nav/CHANGELOG.md), [brook_state](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_state/CHANGELOG.md), [brook_i18n](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_i18n/CHANGELOG.md) and [brook_utils](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_utils/CHANGELOG.md).

## 3.5.0

- Navigation: the system back button asks a page's `PopScope`, closes an open drawer first, and no longer closes the app while a drawer is open on the first page. A slow async redirect does not block going back or `offAll`. Addresses that cannot be decoded open the unknown page, and parameters with special characters survive going up a level. See the [brook_nav changelog](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_nav/CHANGELOG.md).
- State: an `RxCommand` run after `cancel()` settles, and data given by `setData` before the first load follows its sources; it is now confirmed by one load when first shown. See the [brook_state changelog](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_state/CHANGELOG.md).
- Translations: plurals of very small and very large numbers no longer throw; Slovenian plural rules.
- `brook_lints` has a command that checks a whole project: see its [README](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_lints/README.md#checking-a-whole-project-ci).

## 3.4.0

- Re-exports brook_state 3.4.0: `Brook.traceRebuilds = .changes` prints why a widget rebuilt (debug builds), and a controller first made inside an `Obx` no longer subscribes it to what the controller's `onInit` reads. An `Obx` that itself reads no Rx, and only worked because of that, now throws `ObxError` on its first build: see the [brook_state changelog](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_state/CHANGELOG.md).
- README: the main features first, each with a short example (undo and redo included), and the "Why Brook" comparison as an image.
- Requires brook_i18n 3.4.0 like the other packages (it allowed 3.0.0).

## 3.3.1

- README: the benchmark chart comes right after the introduction. No code change; the other packages stay at 3.3.0.

## 3.3.0

- Re-exports brook_state 3.3.0. **Breaking:** an Rx notifies only when it is given a new value; `refresh()`, `trigger()` and `RxSet.update` are removed (MIGRATING.md, "Changing state").
- New: undo and redo (`RxHistory`, `rx.withHistory()`), text fields bound to values (`bindText`, `bindRowText`, `TextBinding`).

## 3.1.0

- Re-exports the new async data API of brook_state 3.1.0: `AsyncComputed`, `AsyncFamily`, `BrookStatus.when` / `maybeWhen` / `whenData` / `requireData` / `guard`.

## 3.0.1

- First release on pub.dev. Same code as 3.0.0 (the Fluxy → Brook rename); the packages now depend on each other by version.
