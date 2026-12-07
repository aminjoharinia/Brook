# Brook

Brook is a fork of [GetX](https://github.com/jonataslaw/getx) (MIT), split into small packages and fixed where GetX 5 broke. Each project depends on only the packages it uses.

| Package | What it holds |
|---|---|
| `brook_core` | `Brook` object, logging, `Brook.asap`, `Equality`, `BrookQueue` |
| `brook_state` | `.obs` / `Rx*`, `Obx`, glitch-free `Computed`, `effect`, `RxFuture`, `RxCommand`, controllers, workers, DI, `Brook.batch`, `peek`, copy-on-write edits |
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
  brook: ^3.0.1            # everything
  # or only the packages you use:
  brook_state: ^3.0.1
  brook_nav: ^3.0.1
```

Every package is on [pub.dev](https://pub.dev/packages/brook). To follow the repository instead, use a git dependency with `path:` (the packages live under `packages/`):

```yaml
  brook:
    git:
      url: https://github.com/aminjoharinia/Brook.git
      ref: v3.0.1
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

- **State:** an `Obx` subscribes to exactly the Rx values its last build read. `Computed` derives values without glitches, `effect` reacts to them, and effects, `Computed`s and workers made in a controller's `onInit` are disposed with it. Write new values instead of editing in place (`mapWith`, `listWith`, `setIn`, `patch`); `rx.peek` reads without subscribing.
- **Navigation:** `BrookApp.router(getPages: ..., redirect: ...)`. `BrookRoute<Product>('/product/:id')` types a route's arguments (`productRoute.to(p, path: {'id': p.id})`, `productRoute.of(context)`). Pages match by segment (static before `:param` before `*`), navigations apply in call order, and `redirect` (on the app and on each page, async allowed) decides where an address goes, the first one included. `BrookRouterOutlet(parent: ...)` shows nested pages. Web uses hash URLs unless you call `setUrlStrategy()` before `runApp`. More in [packages/brook_nav](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_nav/README.md).
- **Dependencies:** every dependency is a top-level `Dep` (`final cart = Dep(() => CartController());`), widgets (plain `StatelessWidget` / `StatefulWidget`) read it with `cart.of(context)`, and a page that owns a controller calls `cart.register()` in its `Binding`, so the page's instance closes with it. Lookups follow the widget tree: two pages of the same type on the stack each keep their own controller. Tests swap one with `cart.overrideWith(fake)`. There is no other way: GetX's `put` / `find`, `GetView`, `GetBuilder` and `Bind` are gone (see [MIGRATING.md](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md)). More in [packages/brook_state](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_state/README.md).
- **Translations:** `.tr` inside an `Obx` updates on a language change; `Brook.updateLocale(locale)` rebuilds the rest. `trCount` picks plural forms by CLDR rules, `localDigits()` writes the language's digits, and the text direction is the app's choice (`textDirection:` / `directionFor:`), never the language's. More in [packages/brook_i18n](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_i18n/README.md).
- **Lints:** `brook_lints` reports what the compiler cannot: workers nobody disposes, `.obs` or workers created in `build`, `rows[i]['qty'] = 3` behind an Rx's back, `own()` of a type it cannot dispose; with quick fixes (`patch`, `setIn`, the missing `dispose()`). Enable it under `plugins:` in `analysis_options.yaml`; see [packages/brook_lints](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_lints/README.md).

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

Release (AOT) builds of the same scenarios in Brook, upstream GetX 5, Riverpod, BLoC and Signals. Each panel is scaled to its fastest library; shorter is faster.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/aminjoharinia/Brook/main/benchmark/results/chart-dark.svg">
  <img alt="Benchmark: Brook is the fastest in 10 of 12 scenarios against GetX 5, Riverpod, BLoC and Signals" src="https://raw.githubusercontent.com/aminjoharinia/Brook/main/benchmark/results/chart-light.svg">
</picture>

Every number, the correctness checks (glitches, notifications per batch) and memory per value: [benchmark/results/RESULTS.md](https://github.com/aminjoharinia/Brook/blob/main/benchmark/results/RESULTS.md). Method and how to run it: [benchmark/README.md](https://github.com/aminjoharinia/Brook/blob/main/benchmark/README.md).
