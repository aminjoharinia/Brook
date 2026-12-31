# Changelog

All Brook packages share one version and one release history: [BROOK.md](https://github.com/aminjoharinia/Brook/blob/main/BROOK.md#changes-from-upstream). Brook was named Fluxy up to v2.2.0; [MIGRATING.md](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md) moves an app from Fluxy or GetX.

## 3.8.1

- Fix: a tall snackbar at the bottom, such as one with a long text or a form above the keyboard, ends below the status bar. It went under the clock and the camera cutout, which hid the top of it.

## 3.8.0

- New: `snackbarStyle:` of `BrookApp` and `BrookCupertinoApp` sets how every `Brook.snackbar` and `Brook.rawSnackbar` looks: colors, position, margins, border, blur, animation. What a call names wins over it. `Brook.snackbarStyle` changes it while the app runs.
- New: `textColor:` of `Brook.rawSnackbar` and `BrookSnackBar`, for the title and the message.
- Changed: in an app with a `darkTheme`, `Brook.changeTheme` shows the theme it is given: a light one while the app is dark switches it to light mode, and the other way round. It did nothing visible. The app then follows the device's dark mode again after `Brook.changeThemeMode(ThemeMode.system)`. To set the colors of both themes without switching, pass `switchMode: false`.
- Fix: an open `bottomSheet`, `dialog` or `defaultDialog` follows a change of the app's theme. It kept the colors it was opened with.
- Fix: taps on the margin of a snackbar, and beside one with a `maxWidth`, reach the page under it. They were blocked. `BrookSnackBar(hitTestBehavior: HitTestBehavior.opaque)` keeps them from the page, as before.
- Fix: the content of `Brook.defaultDialog` scrolls when it does not fit, such as a long text, or a form with the keyboard open. It overflowed, with the buttons off the screen.
- Fix: the blur and the `leftBarIndicatorColor` bar of a snackbar keep its size when the screen turns. They stayed as high as at first.
- Fix: a snackbar with a text too long for the screen scrolls. It overflowed. Swipe its edge to close it.
- Fix: a `userInputForm` too long for a snackbar scrolls, above the keyboard too. It overflowed. One that fits looks the same.
- Fix: screen readers announce the title and the message of a snackbar when it appears.
- Fix: a `backgroundGradient` of `Brook.snackbar` shows in its own colors. The see-through background color faded it.

## 3.7.0

- New: `restorationScopeId:` of `BrookApp` and `BrookCupertinoApp` brings the pages back when the system closed the app in the background. The history is opened again through the redirects, with its arguments, and pages keep what Flutter restores in them, such as the scroll position of a list with a `restorationId`. It is off unless set.
- New: `restorableArguments:` of `BrookPage` saves arguments that are more than a text, a number or a boolean. A page that cannot be restored, such as `Brook.to(() => Page())`, is left out with those above it.
- Fix: an `OutlineTransition` with a `size` of 1 no longer throws at some screen widths, from a rounding error.
- Fix: an `OutlineTransition` of a page without a width or a height shows nothing. It threw.

## 3.6.0

- New: twelve page transitions, for `transition:` of a page and `defaultTransition:` of the app. `Transition.tapReveal` opens the page as a circle from the place that was tapped. `Transition.liquid` lets it flow in as a wave, highest where the tap was. `Transition.depth` raises it as a sheet while the page under it sinks back.
- Also `focus` (blurs from one page to the other), `cube`, `swing` (a door), `shutters`, `mosaic` (tiles in a ripple from the tap), `bubbles`, `drip` (paint running down), `star` (spins open from the tap) and `diaphragm` (the blades of a camera, from the tap).
- They follow the swipe back, take 450 to 800 ms unless a duration is given, and ease in and out unless the page has a `curve`. `alignment:` of the page sets the place `tapReveal`, `liquid`, `mosaic`, `star` and `diaphragm` start from; without it or a tap, that is the center.
- New: `OutlineTransition`, for `customTransition:` of a page or of the app: the page opens through a shape of your own, such as a logo. It grows from the tap over the screen, in 500 ms unless a duration is given. `OutlineTransition.svg` takes the `d="..."` text of an SVG path, and `OutlineTransition.icon` one of the `OutlineIcon`s for common pages (`timer`, `settings`, `profile` and more). `stroke`, `shadow` and `color` make the shape stand out. With `animated: true` the gear turns and the stopwatch's hand goes round; `spin:` turns a shape of your own.
- New: `Brook.to`, `off` and `offAll` take a `customTransition:`.
- New: `randomTransitions:` of the app opens each page with another transition, from a list of yours or `Transition.all`.
- New: `Brook.defaultTransition` and `Brook.randomTransitions` can be set while the app runs, and a rebuilt `BrookApp` with other ones (or another `transitionDuration`) applies them. Pages that are open go back the way they came.
- New: `transitionSpeed:` of the app and `Brook.transitionSpeed` make all pages open and close faster (1.5) or slower (.5). A speed set while pages are open is for their way back too.
- Changed: when the phone is set to reduce motion, pages open with a fade of 150 ms instead of their transition. `reduceMotion:` of the app and `Brook.reduceMotion` turn that on or off.
- A `switch` over all values of `Transition` needs the new ones, or a default.

## 3.5.1

- Fix: `SnackbarController.close` threw for a snackbar still waiting for its turn (now never shown), for one already closed (now does nothing), and later on after `close(withAnimations: false)`, when the snackbar's timer ran out.
- Fix: removing (or replacing) a `BrookApp` while a snackbar shows no longer throws. The snackbar was disposed twice, and the app's own cleanup did not finish.
- Fix: `cancelAllSnackbars` completes the `future` of the snackbars still waiting, and one shown while the current one slides out stays known to `isSnackbarOpen` and `closeCurrentSnackbar`.
- Fix: `parameters:` added to an address keep its repeated query values (`/s?tag=a&tag=b` lost `tag=a`).
- Fix: `BrookRoute` fills in optional and wildcard segments. `/user/:id?` threw even with an `id`, and `/files/*path` opened the address `/files/*path`. A `*path` without a value now throws an `ArgumentError`, as `:id` does.
- Fix: `IndexedRouteBuilder` picks the longest route the address is in, by whole segments. `/` won over every route after it, and `/homework` counted as `/home`.
- Fix: a link to the root of the site with its host (`https://example.com/`) opens `initialRoute`, as `/` does.
- Fix: `Brook.defaultDialog` no longer adds its buttons to the `actions` list it is given. A list used again collected them, and a `const` one threw.
- Fix: a swipe back closes the page under the finger. With a snackbar open or a page waiting for its redirect, or in nested pages, the page could stay where the finger left it, off screen. A waiting page is cancelled. A swipe that ends after code closed the page, or opened another one over it, no longer changes that.
- Fix: a swipe back on a page in a `BrookRouterOutlet` goes to the page under it. With a page under the shell, the swipe took the whole shell away.
- Fix: a page replaced during a swipe back no longer stops later swipes from working.
- Fix: a shell page closed by its navigator (a swipe, `Navigator.pop`) takes the pages opened in it off the history.
- Fix: `borderColor:` of a snackbar without `borderWidth:` threw. The border is 1 wide.
- Fix: `Transition.circularReveal` shows the whole page on large windows. The corners stayed cut off beyond a radius of 800.
- Fix: `BrookPageRoute.previousTitle` is the title of the `BrookPage` under it. It was always null.
- Fix: `closeDialog` and `closeAllDialogs` close dialogs only, and `closeBottomSheet` and `closeAllBottomSheets` sheets only. With a sheet above a dialog, `closeDialog` closed the sheet and gave it the dialog's result.
- Fix: these, `closeOverlay` and `closeAllOverlays` without an `id` also close what is open on an outlet's navigator, as `isDialogOpen` counts it. They did nothing there.
- Fix: `Brook.close` uses its `result` (for the newest dialog or sheet it closes) and its `id`. Both were ignored. With `closeAll: false` it closes the snackbar on screen too, unless `closeSnackbar` is false; it never did.
- Fix: on iOS and macOS, pages follow the `pageTransitionsTheme` of the app's theme, also after `Brook.changeTheme`. It was always the Cupertino transition. On Windows and Linux too, where it was always the zoom.
- Fix: `Brook.dialog` and `Brook.bottomSheet` work in a `BrookCupertinoApp`. They threw "No MaterialLocalizations found". The labels are English unless the app has a Material localizations delegate.
- Fix: `transitionDuration` of the app sets how long pages take. It had no effect.
- Fix: `customTransition` of the app is used on every platform, and keeps the swipe back. Only Android used it. An app with a `defaultTransition` too keeps that one.
- Changed: a snackbar no longer disposes the `progressIndicatorController` it is given, so it can be used again. Dispose it yourself, as any controller you create.
- Deprecated: `persistent:` of `Brook.bottomSheet` and `isPersistent` of `BrookModalBottomSheetRoute`. They never had an effect.
- Deprecated: `defaultGlobalState` of `BrookApp` and `BrookCupertinoApp`. It never had an effect.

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
