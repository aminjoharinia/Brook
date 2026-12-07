# Fluxy

Fluxy is a private fork of [GetX](https://github.com/jonataslaw/getx) (MIT), split into small packages and fixed where GetX 5 broke. Each project depends on only the packages it uses.

| Package | What it holds |
|---|---|
| `fluxy_core` | `Fluxy` object, logging, `Fluxy.asap`, `Equality`, `FluxyQueue` |
| `fluxy_state` | `.obs` / `Rx*`, `Obx`, glitch-free `Computed`, `effect`, `RxFuture`, `RxCommand`, controllers, workers, DI, `Fluxy.batch`, `peek`, copy-on-write edits |
| `fluxy_i18n` | `Translations`, reactive `.tr`, `.trParams`, CLDR plurals (`trCount`), native digits |
| `fluxy_utils` | `FluxyPlatform`, validators, extensions |
| `fluxy_nav` | `FluxyApp` / `FluxyCupertinoApp`, router, typed routes (`FluxyRoute<A>`), `Fluxy.to` / `back`, dialogs, sheets, snackbars; needs only `fluxy_core` and `fluxy_state` |
| `fluxy_ui` | responsive layout: `context.screenType`, `context.responsive(...)`, `ScreenTypeBuilder`, `context.hp` / `wp` |
| `fluxy_lints` | analyzer plugin: undisposed workers, state made on every build, in-place edits an Rx never hears about |

The root package `fluxy` re-exports everything (`import 'package:fluxy/fluxy.dart'`) except `fluxy_lints`, which apps enable in `analysis_options.yaml`. Up to v0.7.3 it was named `get` and used GetX's names; see [Coming from GetX](#coming-from-getx).

New to Fluxy? [GETTING-STARTED.md](GETTING-STARTED.md) builds a small app step by step: routes with typed arguments, controllers, dependencies, translations and tests.

## Install

```yaml
dependencies:
  fluxy:                   # everything
    git:
      url: https://github.com/aminjoharinia/Fluxy.git
      ref: v2.2.0
  # or one package:
  fluxy_state:
    git:
      url: https://github.com/aminjoharinia/Fluxy.git
      ref: v2.2.0
      path: packages/fluxy_state
```

## Quick tour

A whole app: a page-owned controller, a typed route and a translated, reactive label.

```dart
import 'package:fluxy/fluxy.dart';
import 'package:material_ui/material_ui.dart';

class CounterController extends FluxyController {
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
const greetRoute = FluxyRoute<String>('/greet');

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

void main() => runApp(FluxyApp.router(
      getPages: [
        FluxyPage(name: '/', page: () => const CounterPage(), binding: CounterBinding()),
        FluxyPage(name: greetRoute.name, page: () => const GreetPage()),
      ],
      translationsKeys: {
        'en_US': {'clicks.zero': 'No clicks yet', 'clicks.one': '1 click', 'clicks.other': '@count clicks'},
      },
      locale: const Locale('en', 'US'),
    ));
```

- **State:** an `Obx` subscribes to exactly the Rx values its last build read. `Computed` derives values without glitches, `effect` reacts to them, and effects, `Computed`s and workers made in a controller's `onInit` are disposed with it. Write new values instead of editing in place (`mapWith`, `listWith`, `setIn`, `patch`); `rx.peek` reads without subscribing.
- **Navigation:** `FluxyApp.router(getPages: ..., redirect: ...)`. `FluxyRoute<Product>('/product/:id')` types a route's arguments (`productRoute.to(p, path: {'id': p.id})`, `productRoute.of(context)`). Pages match by segment (static before `:param` before `*`), navigations apply in call order, and `redirect` (on the app and on each page, async allowed) decides where an address goes, the first one included. `FluxyRouterOutlet(parent: ...)` shows nested pages. Web uses hash URLs unless you call `setUrlStrategy()` before `runApp`. More in [packages/fluxy_nav](packages/fluxy_nav/README.md).
- **Dependencies:** every dependency is a top-level `Dep` (`final cart = Dep(() => CartController());`), widgets (plain `StatelessWidget` / `StatefulWidget`) read it with `cart.of(context)`, and a page that owns a controller calls `cart.register()` in its `Binding`, so the page's instance closes with it. Lookups follow the widget tree: two pages of the same type on the stack each keep their own controller. Tests swap one with `cart.overrideWith(fake)`. There is no other way: GetX's `put` / `find`, `GetView`, `GetBuilder` and `Bind` are gone (see [MIGRATING.md](MIGRATING.md)). More in [packages/fluxy_state](packages/fluxy_state/README.md).
- **Translations:** `.tr` inside an `Obx` updates on a language change; `Fluxy.updateLocale(locale)` rebuilds the rest. `trCount` picks plural forms by CLDR rules, `localDigits()` writes the language's digits, and the text direction is the app's choice (`textDirection:` / `directionFor:`), never the language's. More in [packages/fluxy_i18n](packages/fluxy_i18n/README.md).
- **Lints:** `fluxy_lints` reports what the compiler cannot: workers nobody disposes, `.obs` or workers created in `build`, `rows[i]['qty'] = 3` behind an Rx's back, `own()` of a type it cannot dispose; with quick fixes (`patch`, `setIn`, the missing `dispose()`). Enable it under `plugins:` in `analysis_options.yaml`; see [packages/fluxy_lints](packages/fluxy_lints/README.md).

## Coming from GetX

Fluxy keeps GetX's navigation, state and translation API under its own names (`Get` became `Fluxy`), and replaces its dependency injection with `Dep` handles. [MIGRATING.md](MIGRATING.md) maps every GetX name and call, and covers the codemod (`dart run tool/migrate.dart <app>`), `dart fix`, and moving an app off `flutter/material`.

What changed from GetX, release by release: [FLUXY.md](FLUXY.md). GetX's guides and changelog are gone from this repo (they used GetX's names and `GetConnect`); they stay in the tag `v0.0.0-upstream-a294d2f`.

## Examples

[`example/`](example/) is one app with six demos, each a few files with widget tests:

| Demo | Shows |
|---|---|
| Counter | `.obs`, `Computed`, `Obx`, a page-owned controller |
| Todos | immutable rows in an `RxList`, `Computed` filters, a `debounce` search |
| Shop | typed routes (`FluxyRoute<Product>`), an app-wide cart, checkout as an `RxCommand` |
| Weather | `RxFuture` loading / success / error, newest answer wins |
| Account | a page `redirect` to sign in first, and back |
| Language and theme | `updateLocale`, plurals, native digits, right-to-left, dark mode |

```bash
cd example && flutter run -d macos
```

## Benchmark

Release (AOT) builds of the same scenarios in Fluxy, upstream GetX 5, Riverpod, BLoC and Signals. Each panel is scaled to its fastest library; shorter is faster.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="benchmark/results/chart-dark.svg">
  <img alt="Benchmark: Fluxy is the fastest in 10 of 12 scenarios against GetX 5, Riverpod, BLoC and Signals" src="benchmark/results/chart-light.svg">
</picture>

Every number, the correctness checks (glitches, notifications per batch) and memory per value: [benchmark/results/RESULTS.md](benchmark/results/RESULTS.md). Method and how to run it: [benchmark/README.md](benchmark/README.md).
