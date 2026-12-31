# Brook examples

One app, eight small demos, each a few files you can copy from. Every demo has widget tests in [test/](test/), with the backends swapped through `Dep.overrideWith`.

```bash
cd packages/brook/example
flutter run -d macos   # or chrome, an emulator, a device
flutter test
```

| Demo | Shows | Files |
|---|---|---|
| Counter | `.obs`, `Computed`, `Obx`; a page-owned controller (a new visit starts at 0) | [counter/](lib/demos/counter/) |
| Todos | immutable rows in an `RxList`, `Computed` filters, a `debounce` worker for search, `trCount` | [todos/](lib/demos/todos/) |
| Shop | a typed route `BrookRoute<Product>('/shop/product/:id')`, a controller built from the route's arguments, an app-wide cart, checkout as an `RxCommand`, `RxFuture` for the catalog, an `RxListener` that shows a snackbar when the checkout fails | [shop/](lib/demos/shop/) |
| Weather | `RxFuture`: loading, success, error and retry; switching cities fast keeps only the newest answer | [weather/](lib/demos/weather/) |
| Account | a page `redirect` that sends signed-out visitors to the login page and back, sign-in as an `RxCommand` | [account/](lib/demos/account/) |
| Language and theme | `Brook.updateLocale`, CLDR plurals, native digits, right-to-left chosen by the app (`directionFor`), `Brook.changeThemeMode` | [settings/](lib/demos/settings/) |
| Page transitions | every `Transition` to tap through, at normal speed or in slow motion, with the swipe back | [transitions/](lib/demos/transitions/) |
| Snackbars and dialogs | one `SnackbarStyle` for the app, changed while it runs; an `RxListener`; a long text in a `defaultDialog` and a long form in a snackbar, which scroll; a sheet that follows the theme | [messages/](lib/demos/messages/) |

The app itself is in [lib/app/](lib/app/): the pages and their bindings ([app.dart](lib/app/app.dart)), the addresses ([routes.dart](lib/app/routes.dart)), the dictionaries in English, German and Persian ([translations.dart](lib/app/translations.dart)), and a home grid that adapts to the window ([home_page.dart](lib/app/home_page.dart), `context.responsive`).

The rules the demos follow:

- Every dependency is a top-level `Dep`. App-wide ones (`cart`, `auth`, `settings`) are built on first use; page-owned ones (`counterController`, `productController`…) are registered by their page's `Binding` and closed with the page.
- Widgets are plain `StatelessWidget` / `StatefulWidget` and read dependencies with `handle.of(context)`.
- `Computed`s and workers made in `onInit` are disposed with their controller.
- Rows are replaced, never edited in place, so lists notify (`todos[i] = todo.copyWith(done: true)`).

`analysis_options.yaml` enables [brook_lints](../packages/brook_lints) from this checkout.
