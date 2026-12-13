# Brook

Reactive state, dependency injection, typed navigation and translations for Flutter, in small packages: depend on the ones you use.

Brook keeps the short API that made [GetX](https://github.com/jonataslaw/getx) popular (`.obs`, `Obx`, `Brook.to`), but almost everything underneath has been re-engineered: a glitch-free reactive core, dependency injection that follows the widget tree, a new router with typed routes, a new translation layer, and an analyzer plugin that catches mistakes the compiler can't. In release benchmarks it is the fastest of five libraries in 10 of 12 scenarios, against GetX 5, Riverpod, BLoC and Signals, and as correct as Riverpod and Signals.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/aminjoharinia/Brook/main/benchmark/results/chart-dark.svg">
  <img alt="Benchmark: Brook is the fastest in 10 of 12 scenarios against GetX 5, Riverpod, BLoC and Signals" src="https://raw.githubusercontent.com/aminjoharinia/Brook/main/benchmark/results/chart-light.svg">
</picture>

Each panel is scaled to its fastest library; shorter is faster. [How it is measured](#benchmark).

## Why Brook

| | Brook | Riverpod | BLoC | Signals | GetX 5 |
|---|---|---|---|---|---|
| In the box | state, DI, navigation, translations, lints | state, DI | state | state | state, DI, navigation, translations |
| Code generation | none | optional (`riverpod_generator`) | none | none | none |
| Boilerplate per feature | a controller with `.obs` fields | a provider (or notifier class) | events, states and a bloc | signals | a controller with `.obs` fields |
| Derived values without glitches | yes | yes | yes (recomputes twice in a diamond) | yes | no: 2 listener calls and 1 glitch per write in a diamond |
| One notification per batch | yes | yes | yes | yes | no: 100 per round |
| Dependency injection | typed `Dep` handles, looked up through the widget tree, closed with their page | providers, overridden in a `ProviderScope` | `BlocProvider` widgets | — | one global registry keyed by type |
| Typed route arguments | `BrookRoute<A>` | — (go_router etc.) | — (go_router etc.) | — | — (`arguments` is `dynamic`) |
| Fastest of the five in ([benchmark](#benchmark)) | **10 of 12** scenarios | 0 | 0 | 1 | 1 |

A few numbers from the [results](https://github.com/aminjoharinia/Brook/blob/main/benchmark/results/RESULTS.md): a batch of updates in 102 µs (Riverpod 5.49 ms, GetX 5 5.39 ms); one value derived from 1,000 sources in 1.65 ms (BLoC 4.84 ms, Riverpod 2.32 s); 1,000 listeners subscribing to and leaving one value in 27 µs (GetX 5 9.76 ms).

Where the others are ahead: Riverpod and BLoC have years of production use, DevTools extensions and large communities, and BLoC and GetX use less memory per value (133 and 168 bytes against Brook's 185).

## Packages

| Package | What it holds |
|---|---|
| `brook_core` | `Brook` object, logging, `Brook.asap`, `Equality`, `BrookQueue` |
| `brook_state` | `.obs` / `Rx*`, `Obx`, glitch-free `Computed`, `effect`, async data (`AsyncComputed`, cached `AsyncFamily`, `RxFuture`, `RxCommand`), controllers, workers, DI, `Brook.batch`, `peek`, copy-on-write edits |
| `brook_i18n` | `Translations`, reactive `.tr`, `.trParams`, CLDR plurals (`trCount`), native digits |
| `brook_utils` | `BrookPlatform`, validators, extensions |
| `brook_nav` | `BrookApp` / `BrookCupertinoApp`, router, typed routes (`BrookRoute<A>`), `Brook.to` / `back`, dialogs, sheets, snackbars; needs only `brook_core` and `brook_state` |
| `brook_ui` | responsive layout: `context.screenType`, `context.responsive(...)`, `ScreenTypeBuilder`, `context.hp` / `wp` |
| `brook_lints` | analyzer plugin: undisposed workers, state made on every build, in-place edits an Rx never hears about |

The umbrella package `brook` ([packages/brook](https://github.com/aminjoharinia/Brook/tree/main/packages/brook)) re-exports everything (`import 'package:brook/brook.dart'`) except `brook_lints`, which apps enable in `analysis_options.yaml`. It was named `get`, with GetX's names, up to v0.7.3 and `fluxy` up to v2.2.0; see [Coming from GetX](#coming-from-getx) and [From Fluxy](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md#from-fluxy).

New to Brook? [GETTING-STARTED.md](https://github.com/aminjoharinia/Brook/blob/main/GETTING-STARTED.md) builds a small app step by step: routes with typed arguments, controllers, dependencies, translations and tests.

## Install

```yaml
dependencies:
  brook: ^3.3.0            # everything
  # or only the packages you use:
  brook_state: ^3.3.0
  brook_nav: ^3.3.0
```

Every package is on [pub.dev](https://pub.dev/packages/brook). To follow the repository instead, use a git dependency with `path:` (the packages live under `packages/`):

```yaml
  brook:
    git:
      url: https://github.com/aminjoharinia/Brook.git
      ref: v3.3.0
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

- **State:** an `Obx` subscribes to exactly the Rx values its last build read. `Computed` derives values without glitches, `effect` reacts to them, and effects, `Computed`s and workers made in a controller's `onInit` are disposed with it. Write new values instead of editing in place (`mapWith`, `listWith`, `setIn`, `patch`); `rx.peek` reads without subscribing. Because old values stay intact, undo is built in: `rx.withHistory()` or `RxHistory([a, b])` give `undo()` / `redo()`, one step per user action (`history.group(...)` for one with `await`s, `undoOnError: true` to roll back a refused request), a reactive `canUndo`, and `isDirty` for unsaved changes ([Undo and redo](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_state/README.md#undo-and-redo)).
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

[`packages/brook/example/`](https://github.com/aminjoharinia/Brook/tree/main/packages/brook/example) is one app with six demos, each a few files with widget tests:

| Demo | Shows |
|---|---|
| Counter | `.obs`, `Computed`, `Obx`, a page-owned controller |
| Todos | immutable rows in an `RxList`, `Computed` filters, a `debounce` search |
| Shop | typed routes (`BrookRoute<Product>`), an app-wide cart, checkout as an `RxCommand` |
| Weather | `RxFuture` loading / success / error, newest answer wins |
| Account | a page `redirect` to sign in first, and back |
| Language and theme | `updateLocale`, plurals, native digits, right-to-left, dark mode |

```bash
cd packages/brook/example && flutter run -d macos
```

## Benchmark

The chart at the [top](#brook) compares release (AOT) builds of the same scenarios in Brook, upstream GetX 5, Riverpod, BLoC and Signals.

Every number, the correctness checks (glitches, notifications per batch) and memory per value: [benchmark/results/RESULTS.md](https://github.com/aminjoharinia/Brook/blob/main/benchmark/results/RESULTS.md). Method and how to run it: [benchmark/README.md](https://github.com/aminjoharinia/Brook/blob/main/benchmark/README.md).
