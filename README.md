<img src="https://raw.githubusercontent.com/aminjoharinia/Brook/main/assets/logo/banner.svg" alt="Brook: state, dependencies, navigation and translations for Flutter" width="100%">

# Brook

Reactive state, dependency injection, typed navigation and translations for Flutter, in small packages: depend on the ones you use.

Brook keeps the short API that made [GetX](https://github.com/jonataslaw/getx) popular (`.obs`, `Obx`, `Brook.to`) on a re-engineered core.

- **Fastest in 10 of 12 benchmarks** against GetX 5, Riverpod, BLoC and Signals.
- **Undo and redo built in**: one line gives any state a history, whole forms included.
- **Tells you why a widget rebuilt**: the value that changed, and the line of code that wrote it.
- **Always correct**: derived values never show a half-updated result.
- **Everything typed**: dependencies and route arguments are checked by the compiler.
- **No code generation**, and lints with quick fixes for what the compiler can't see.

See each one in a few lines of code: [Features](#features).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/aminjoharinia/Brook/main/benchmark/results/chart-dark.svg">
  <img alt="Benchmark: Brook is the fastest in 10 of 12 scenarios against GetX 5, Riverpod, BLoC and Signals" src="https://raw.githubusercontent.com/aminjoharinia/Brook/main/benchmark/results/chart-light.svg">
</picture>

Each panel is scaled to its fastest library; shorter is faster. [How it is measured](#benchmark).

## Why Brook

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/aminjoharinia/Brook/main/benchmark/results/compare-dark.svg">
  <img alt="Brook, Riverpod, BLoC, Signals and GetX 5 compared. Undo and redo: built into Brook for many values in one history; an add-on for BLoC, one value at a time in Signals, not included in Riverpod and GetX. Correct derived values: all but GetX; BLoC computes twice. Batched updates: all but GetX. Async data: Brook, Riverpod and Signals; loading states only in GetX; not in BLoC. Dependency injection: Brook, Riverpod and BLoC; partly in Signals and GetX. Navigation: Brook with typed arguments, GetX with untyped ones. Translations: Brook and GetX. Fastest of 12 scenarios: Brook 10, Signals 1, GetX 1." src="https://raw.githubusercontent.com/aminjoharinia/Brook/main/benchmark/results/compare-light.svg">
</picture>

A few numbers from the [results](https://github.com/aminjoharinia/Brook/blob/main/benchmark/results/RESULTS.md): a batch of updates in 102 µs (Riverpod 5.49 ms, GetX 5 5.39 ms); one value derived from 1,000 sources in 1.65 ms (BLoC 4.84 ms, Riverpod 2.32 s); 1,000 listeners subscribing to and leaving one value in 27 µs (GetX 5 9.76 ms).

Where the others are ahead: Riverpod and BLoC have years of production use, DevTools extensions and large communities, and BLoC and GetX use less memory per value (133 and 168 bytes against Brook's 185).

## New in 3.8

What came since `brook` 3.5, all in `brook` 3.8.0:

- **[Your pages come back](#pages-that-come-back)** when the system closed the app in the background: one line.
- **[Snackbars when something changes](#snackbars-when-something-changes)**: `RxListener`, and one `snackbarStyle` for the whole app.
- **[Twelve more page transitions](#page-transitions)**, at the speed you choose, with a quick fade for people who reduce motion.
- **[Your own logo as a transition](#your-own-logo-as-a-transition)**, or an icon that tells where a page leads.
- Sheets and dialogs that follow a theme change, and long content that scrolls instead of overflowing.

Every change: [CHANGELOG](https://github.com/aminjoharinia/Brook/blob/main/packages/brook/CHANGELOG.md).

## Features

### State that updates the screen

Add `.obs` to a value and read it in an `Obx`. Only that widget rebuilds.

```dart
final count = 0.obs;

Obx(() => Text('${count.value}'));

count.value++; // the text updates
```

### Values that follow other values

A `Computed` is always up to date, and recalculates only when something it read changed.

```dart
final price = 20.obs;
final quantity = 3.obs;
final total = Computed(() => price.value * quantity.value);

total.value;        // 60
quantity.value = 5;
total.value;        // 100
```

### Undo and redo

Ask any value for a history.

```dart
final todos = ['Milk'].obs;
final history = todos.withHistory();

todos.add('Bread'); // [Milk, Bread]
history.undo();     // [Milk]
history.redo();     // [Milk, Bread]
```

The button enables itself when there is something to undo:

```dart
Obx(() => IconButton(
  icon: const Icon(Icons.undo),
  onPressed: history.canUndo ? history.undo : null,
));
```

A whole form can share one history, which also knows about unsaved changes:

```dart
final title = ''.obs;
final tags = <String>[].obs;
final form = RxHistory([title, tags], coalesce: [title]); // typing: one step per word, not per letter

title.value = 'Trip';
form.isDirty;     // true: "You have unsaved changes"
form.markClean(); // after saving
```

And a change the server refuses can undo itself:

```dart
await history.group(() async {
  todos.add('Eggs');      // on screen at once
  await api.save(todos);  // fails? Eggs is removed again, and the error is thrown
}, undoOnError: true);
```

More: [text fields, list rows, async work](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_state/README.md#undo-and-redo).

### Why did this rebuild?

Turn it on, and debug builds print what made each `Obx` rebuild.

```dart
Brook.traceRebuilds = .changes;
```

```
↻ Obx (lib/counter_page.dart:14:9) rebuilt
    count: 0 → 1
      written by CounterController.increment (package:app/counter_controller.dart:6:5)
    + 4 Obx below it
```

In a big app, follow one page or controller:

```dart
Brook.traceRebuildsOnly = {HomePage, CartController};
```

More: [levels, names, reading the output](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_state/README.md#why-did-this-rebuild).

### Data from a server

Loading, success and error in one place. It loads again by itself when a value it read changes.

```dart
final userId = 1.obs;
final user = AsyncComputed((ref) => api.user(userId.value));

Obx(() => user.when(
  loading: () => const CircularProgressIndicator(),
  success: (u) => Text(u.name),
  error: (e) => Text('$e'),
));

userId.value = 2; // loads user 2
```

### Dependencies

Declare once, read from any widget, replace in a test.

```dart
final cart = Dep(() => CartController());

final c = cart.of(context);      // in a widget
cart.overrideWith(FakeCart());   // in a test
```

### Snackbars when something changes

`RxListener` runs on each change of a value, and `snackbarStyle` gives all snackbars one look (3.8.0).

```dart
RxListener(
  cart.error,
  listener: (context, error) {
    if (error != null) Brook.snackbar('Cart', error);
  },
  child: const CartView(),
);

BrookApp(
  snackbarStyle: const SnackbarStyle(backgroundColor: Colors.indigo, textColor: Colors.white),
  getPages: pages,
);
```

### Typed navigation

A route knows what it carries, so a wrong argument does not compile.

```dart
const productRoute = BrookRoute<Product>('/product/:id');

productRoute.to(phone, path: {'id': phone.id}); // open the page
final product = productRoute.of(context);       // on the page: a Product, no cast
```

### Pages that come back

Android closes apps in the background when it needs memory. Give the app a `restorationScopeId`, any text, and its pages are there again, with their addresses and arguments:

```dart
BrookApp(restorationScopeId: 'app', getPages: pages);
```

An argument that is more than a text, a number or a boolean says how to save it:

```dart
BrookPage(
  name: productRoute.name,
  page: () => const ProductPage(),
  restorableArguments: RestorableArguments<Product>(
    save: (product) => product.id,
    restore: (id) => Product(id as String),
  ),
);
```

Redirects run again, so a user who was signed out meanwhile lands on your sign-in page. More: [what is saved, and what is not](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_nav/README.md#coming-back-after-the-system-closed-the-app).

### Page transitions

28 to choose from, for one page, one call or the whole app.

```dart
BrookPage(name: '/photo', page: () => const Photo(), transition: Transition.tapReveal);

Brook.to(() => const Photo(), transition: Transition.cube);

BrookApp(defaultTransition: Transition.liquid, getPages: pages);
```

| Kind | Names |
|---|---|
| Slides | `rightToLeft`, `leftToRight`, `upToDown`, `downToUp`, `rightToLeftWithFade`, `leftToRightWithFade`, `cupertino`, `cupertinoDialog` |
| Fades | `fade`, `fadeIn` |
| Growing | `zoom`, `topLevel`, `size`, `circularReveal`, `tapReveal` * |
| In depth | `depth` *, `cube` *, `swing` * |
| Through shapes | `liquid` *, `shutters` *, `mosaic` *, `bubbles` *, `drip` *, `star` *, `diaphragm` * |
| Blur | `focus` * |
| Other | `native` (Flutter's for the platform), `noTransition` |

\* New in 3.8.0 (`brook_nav` 3.6.0). `tapReveal`, `liquid`, `mosaic`, `star` and `diaphragm` start from the place that was tapped.

Or a random one for each page, never the same twice in a row:

```dart
BrookApp(randomTransitions: const [Transition.star, Transition.cube, Transition.drip], getPages: pages);

BrookApp(randomTransitions: Transition.all, getPages: pages); // any of them
```

Change it while the app runs, from a settings page for example:

```dart
Brook.defaultTransition = Transition.cube;
Brook.transitionSpeed = 1.5; // one and a half times as fast
```

When the phone is set to reduce motion, pages open with a quick fade instead (`reduceMotion:` of the app overrides it).

### Your own logo as a transition

The next page opens through your logo, growing from the tap. Copy the text in `d="..."` from the logo's SVG file:

```dart
final logoTransition = OutlineTransition.svg(
  'M50 0 L61 35 H98 L68 57 L79 91 L50 70 L21 91 L32 57 L2 35 H39 Z',
);

BrookPage(name: '/a', page: () => const A(), customTransition: logoTransition); // one page

Brook.to(() => const A(), customTransition: logoTransition); // one call

BrookApp(customTransition: logoTransition, getPages: pages); // every page
```

Any Flutter `Path` works too, and both take a size and a duration:

```dart
final logoTransition = OutlineTransition(
  logoPath,
  size: .6, // how large the logo shows before it fills the screen
  duration: const Duration(milliseconds: 400),
);
```

There are ready-made icons for common pages, so the transition tells where it leads. A stroke, a shadow and a fill color make a logo or an icon stand out; each is off unless you set it:

```dart
final toSettings = OutlineTransition.icon(
  OutlineIcon.settings,
  animated: true, // the gear turns; the hand of `timer` goes round
  color: Colors.blue, // starts blue, then clears to show the page
  stroke: const BorderSide(color: Colors.white, width: 3),
  shadow: Colors.black54,
);
```

Icons: `timer`, `settings`, `profile`, `home`, `search`, `cart`, `favorite`, `message`, `notifications`, `camera`.

More: [several paths, holes, what the SVG needs](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_nav/README.md#your-own-logo).

### Translations

Plurals included, and the language changes while the app runs.

```dart
// 'en_US': {'items.one': '1 item', 'items.other': '@count items'}
Obx(() => Text('items'.trCount(3))); // 3 items

Brook.updateLocale(const Locale('fa', 'IR'));
```

### Lints

Mistakes the compiler can't see, shown in your editor with a quick fix.

```dart
final rows = <Map<String, dynamic>>[{'name': 'Milk', 'done': false}].obs;

rows[0]['done'] = true;        // warning: the screen would not update
rows.patch(0, {'done': true}); // the quick fix
```

## Packages

| Package | What it holds |
|---|---|
| `brook_core` | `Brook` object, logging, `Brook.asap`, `Equality`, `BrookQueue` |
| `brook_state` | `.obs` / `Rx*`, `Obx`, glitch-free `Computed`, `effect`, async data (`AsyncComputed`, cached `AsyncFamily`, `RxFuture`, `RxCommand`), undo and redo (`RxHistory`, `bindText`), rebuild tracing (`Brook.traceRebuilds`), `RxListener`, controllers, workers, DI, `Brook.batch`, `peek`, copy-on-write edits |
| `brook_i18n` | `Translations`, reactive `.tr`, `.trParams`, CLDR plurals (`trCount`), native digits |
| `brook_utils` | `BrookPlatform`, validators, extensions |
| `brook_nav` | `BrookApp` / `BrookCupertinoApp`, router, typed routes (`BrookRoute<A>`), `Brook.to` / `back`, page transitions, state restoration, dialogs, sheets, snackbars (`SnackbarStyle`); needs only `brook_core` and `brook_state` |
| `brook_ui` | responsive layout: `context.screenType`, `context.responsive(...)`, `ScreenTypeBuilder`, `context.hp` / `wp` |
| `brook_lints` | analyzer plugin: undisposed workers, state made on every build, in-place edits an Rx never hears about |

The umbrella package `brook` ([packages/brook](https://github.com/aminjoharinia/Brook/tree/main/packages/brook)) re-exports everything (`import 'package:brook/brook.dart'`) except `brook_lints`, which apps enable in `analysis_options.yaml`. It was named `get`, with GetX's names, up to v0.7.3 and `fluxy` up to v2.2.0; see [Coming from GetX](#coming-from-getx) and [From Fluxy](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md#from-fluxy).

New to Brook? [GETTING-STARTED.md](https://github.com/aminjoharinia/Brook/blob/main/GETTING-STARTED.md) builds a small app step by step: routes with typed arguments, controllers, dependencies, translations and tests.

## Install

```yaml
dependencies:
  brook: ^3.8.0            # everything
  # or only the packages you use:
  brook_state: ^3.6.0
  brook_nav: ^3.8.0
```

Every package is on [pub.dev](https://pub.dev/packages/brook). To follow the repository instead, use a git dependency with `path:` (the packages live under `packages/`):

```yaml
  brook:
    git:
      url: https://github.com/aminjoharinia/Brook.git
      ref: v3.8.0
      path: packages/brook
```

## Quick tour

A whole app: a page-owned controller, a typed route and a translated, reactive label.

```dart
import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';

class CounterController extends BrookController {
  final count = 0.obs;
  late final doubled = Computed(() => count.value * 2);
  void increment() => count.value++;
}

// Registered by the page's binding, closed when the page leaves.
final counter = Dep(() => CounterController());
class CounterBinding extends Binding {
  @override
  void dependencies() => counter.register();
}

// A route whose arguments are typed: only a String compiles.
const greetRoute = BrookRoute<String>('/greet');

class CounterPage extends StatelessWidget {
  const CounterPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = counter.of(context);
    return Scaffold(
      appBar: AppBar(actions: [
        TextButton(
          onPressed: () => greetRoute.to('Hello from the counter'),
          child: const Text('Greet'),
        ),
      ]),
      body: Center(
        child: Obx(() => Text('clicks'.trCount(c.count.value))),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: c.increment,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class GreetPage extends StatelessWidget {
  const GreetPage({super.key});

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Center(child: Text(greetRoute.of(context))));
}

void main() => runApp(BrookApp.router(
      getPages: [
        BrookPage(name: '/', page: () => const CounterPage(), binding: CounterBinding()),
        BrookPage(name: greetRoute.name, page: () => const GreetPage()),
      ],
      translationsKeys: {
        'en_US': {'clicks.zero': 'No clicks yet', 'clicks.one': '1 click', 'clicks.other': '@count clicks'},
      },
      locale: const Locale('en', 'US'),
    ));
```

- **State:** an `Obx` subscribes to exactly the Rx values its last build read. `Computed` derives values without glitches, `effect` reacts to them, and effects, `Computed`s and workers made in a controller's `onInit` are disposed with it. Write new values instead of editing in place (`mapWith`, `listWith`, `setIn`, `patch`); `rx.peek` reads without subscribing. Undo and redo are [built in](#undo-and-redo).
- **Navigation:** `BrookApp.router(getPages: ..., redirect: ...)`. `BrookRoute<Product>('/product/:id')` types a route's arguments (`productRoute.to(p, path: {'id': p.id})`, `productRoute.of(context)`). Pages match by segment (static before `:param` before `*`), navigations apply in call order, and `redirect` (on the app and on each page, async allowed) decides where an address goes, the first one included. `BrookRouterOutlet(parent: ...)` shows nested pages. Web uses hash URLs unless you call `setUrlStrategy()` before `runApp`. More in [packages/brook_nav](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_nav/README.md).
- **Dependencies:** every dependency is a top-level `Dep` (`final cart = Dep(() => CartController());`), widgets (plain `StatelessWidget` / `StatefulWidget`) read it with `cart.of(context)`, and a page that owns a controller calls `cart.register()` in its `Binding`, so the page's instance closes with it. Lookups follow the widget tree: two pages of the same type on the stack each keep their own controller. Tests swap one with `cart.overrideWith(fake)`. There is no other way: GetX's `put` / `find`, `GetView`, `GetBuilder` and `Bind` are gone (see [MIGRATING.md](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md)). More in [packages/brook_state](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_state/README.md).
- **Translations:** `.tr` inside an `Obx` updates on a language change; `Brook.updateLocale(locale)` rebuilds the rest. `trCount` picks plural forms by CLDR rules, `localDigits()` writes the language's digits, and the text direction is the app's choice (`textDirection:` / `directionFor:`), never the language's. More in [packages/brook_i18n](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_i18n/README.md).
- **Lints:** `brook_lints` reports what the compiler cannot: workers nobody disposes, `.obs` or workers created in `build`, `rows[i]['qty'] = 3` behind an Rx's back, `own()` of a type it cannot dispose; with quick fixes (`patch`, `setIn`, the missing `dispose()`). Enable it under `plugins:` in `analysis_options.yaml`; see [packages/brook_lints](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_lints/README.md).

## Architecture

```
                 brook  (umbrella: re-exports all but the lints)
        ┌─────────────┬─────┴──────┬────────────┬────────────┐
    brook_nav     brook_i18n   brook_ui     brook_utils   brook_lints
        │             │        (flutter)    (flutter)     (analyzer plugin,
        └──────┬──────┘                                     not a dependency)
          brook_state
               │
          brook_core
```

Each package depends only on what is below it, and CI analyzes and tests each one on its own, so none can reach outside its listed dependencies. An app that only wants state management depends on `brook_state` (and `brook_core`) and nothing else.

**Reactive core (`brook_state`).** Writes are pushed, derived values are pulled:

- An Rx write bumps the value's version, notifies its listeners once, in order, and only *marks* the `Computed`s that read it as stale; nothing recomputes yet.
- A `Computed` recomputes when it is read, after bringing its own stale sources up to date, and only if one of their versions really changed. So in a diamond (`d = b + c`, both from `a`) `d` never sees a new `b` with an old `c`, and recomputes once. A `Computed` nobody listens to holds no subscriptions, so it cannot leak: it checks versions on the next read.
- `Obx` tracks exactly what its last build read, by position, and drops what it stopped reading; a write outside the build phase marks the element directly, without an extra microtask.
- `Brook.batch(() => ...)` turns any number of writes into one notification per changed value, with its final value.
- Listener lists are built for many widgets on one value: removing a listener is O(1) (each entry knows its slot; holes are compacted later), and a notification walks the list without copying it.
- Effects, `Computed`s and workers made in a controller's `onInit` belong to it and are disposed with it.

**Dependencies (`brook_state`).** No global registry keyed by type. Every dependency is a typed, top-level handle, `final cart = Dep(() => CartController());`. `cart.of(context)` looks from the widget's place in the tree: its page's scope, any `DependencyScope` above it, then the app's root. A page's `Binding` registers its own instance, and that instance closes with the page, so two pages of the same type on the stack each keep their own controller. Tests swap any handle with `cart.overrideWith(fake)`.

**Navigation (`brook_nav`).** Built on Flutter's `Router`:

- Addresses are matched in a route table by segment, static before `:param` before `*`, so registration order never decides which page wins.
- The page stack is an immutable value, and every navigation goes through one serial queue: calls apply in the order they were made, even when a redirect is async.
- One `redirect` pipeline, on the app and on each page, sees every address, the first one and unknown ones included, and can send it elsewhere or stop it.
- `BrookRoute<A>` gives a route a type: `to`, `off` and `offAll` accept only an `A`, `of(context)` returns one, and `:param` segments are filled in for you.
- Nested `BrookRouterOutlet`s read the same stack; browser back and forward map to stack entries.

**Translations (`brook_i18n`).** The language is reactive state (in `brook_state`), so `.tr` inside an `Obx` updates on a language change without rebuilding the app. Lookups follow one chain (the exact locale, the bare language, the language's other dictionaries, then the fallback), worked out once per change of language or dictionaries instead of on every `.tr`. Plural forms follow the CLDR rules (`trCount`), digits can be written in the language's own script, and text direction is always the app's choice, never inferred from the language.

**Lints (`brook_lints`).** An analyzer plugin that runs in the IDE and in `dart analyze`: workers nobody disposes, `.obs` or workers created in `build`, in-place edits (`rows[i]['qty'] = 3`) an Rx never hears about, with quick fixes.

## Coming from GetX

Brook keeps GetX's navigation, state and translation API under its own names (`Get` became `Brook`), and replaces its dependency injection with `Dep` handles. [MIGRATING.md](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md) maps every GetX name and call, and covers the codemod (`dart run tool/migrate.dart <app>`), `dart fix`, and moving an app off `flutter/material`.

What changed from GetX, release by release: [BROOK.md](https://github.com/aminjoharinia/Brook/blob/main/BROOK.md). GetX's guides and changelog are gone from this repo (they used GetX's names and `GetConnect`); they stay in the tag `v0.0.0-upstream-a294d2f`.

## Examples

[`packages/brook/example/`](https://github.com/aminjoharinia/Brook/tree/main/packages/brook/example) is one app with eight demos, each a few files with widget tests:

| Demo | Shows |
|---|---|
| Counter | `.obs`, `Computed`, `Obx`, a page-owned controller |
| Todos | immutable rows in an `RxList`, `Computed` filters, a `debounce` search |
| Shop | typed routes (`BrookRoute<Product>`), an app-wide cart, checkout as an `RxCommand` |
| Weather | `RxFuture` loading / success / error, newest answer wins |
| Account | a page `redirect` to sign in first, and back |
| Language and theme | `updateLocale`, plurals, native digits, right-to-left, dark mode |
| Page transitions | every `Transition`, also in slow motion |
| Snackbars and dialogs | one `SnackbarStyle` for the app, `RxListener`, long content, a sheet that follows the theme |

```bash
cd packages/brook/example && flutter run -d macos
```

## Benchmark

The chart at the top of this page compares release (AOT) builds of the same scenarios in Brook, upstream GetX 5, Riverpod, BLoC and Signals.

Every number, the correctness checks (glitches, notifications per batch) and memory per value: [benchmark/results/RESULTS.md](https://github.com/aminjoharinia/Brook/blob/main/benchmark/results/RESULTS.md). Method and how to run it: [benchmark/README.md](https://github.com/aminjoharinia/Brook/blob/main/benchmark/README.md).
