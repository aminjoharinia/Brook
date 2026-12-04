# fluxy_lints

An analyzer plugin that reports Fluxy mistakes the compiler cannot see: workers nobody disposes, state created on every build, data changed behind an Rx's back. Its diagnostics show in the IDE and in `dart analyze` / `flutter analyze`, so CI sees them too. Most come with a quick fix.

It is not a dependency: apps enable it in `analysis_options.yaml` (the root one; nested options files cannot enable plugins). Needs Dart 3.10 / Flutter 3.38 or newer; built against Dart 3.14 (`analyzer` 14.7, `analysis_server_plugin` 0.3).

```yaml
# analysis_options.yaml, top level (not under analyzer:)
plugins:
  fluxy_lints:
    git:
      url: https://github.com/aminjoharinia/Fluxy.git
      ref: v1.8.3
      path: packages/fluxy_lints
    diagnostics:
      fluxy_discarded_worker: true   # the one opt-in rule
```

Restart the Dart analysis server (or the IDE) after changing the `plugins` section. Silence one place with the plugin prefix:

```dart
// ignore: fluxy_lints/fluxy_in_place_edit
// ignore_for_file: fluxy_lints/fluxy_discarded_worker
```

**Cost:** the plugin runs in its own process and analyzes the code again, so each `flutter analyze` from the command line takes about 6 s more, plus about 7 s per 100k lines (measured on Dart 3.14, warm). In the IDE that is paid once at startup; after that it is incremental.

## Rules

| Rule | On by default | Fix |
|---|---|---|
| `fluxy_own_unsupported` | yes (warning) | `onDispose(...)` |
| `fluxy_worker_not_disposed` | yes (warning) | add the disposal |
| `fluxy_rx_in_build` | yes (warning) | — |
| `fluxy_in_place_edit` | yes (warning) | `patch` / `setIn` |
| `fluxy_discarded_worker` | no (info) | `own(...)` |

### fluxy_own_unsupported

`own(x)` with a type `own()` cannot dispose throws when the controller starts. `own()` takes an `Effect`, `Worker`, `Workers`, Rx / `Computed`, `ChangeNotifier`, `StreamSubscription`, `StreamController` or `Timer`; a closure there was meant for `onDispose`.

```dart
own(() => socket.close());      // bad
onDispose(() => socket.close()); // good

late final box = own(Box());     // bad: Box is none of the above
```

### fluxy_worker_not_disposed

A field of a `State` or a controller / service holding a `Worker`, `Workers` or `Effect` (or a list of them) that nothing in the class disposes keeps running after the screen or controller is gone. Workers made directly in a controller's `onInit` / `onReady`, or passed to `own()`, are disposed with the controller.

```dart
class _PageState extends State<Page> {
  late final Worker _sync;
  @override
  void initState() {
    super.initState();
    _sync = ever(store.pulse, (_) => reload());
  }
  @override
  void dispose() {
    _sync.dispose(); // without this line: reported
    super.dispose();
  }
}
```

### fluxy_rx_in_build

`.obs`, an Rx / `Computed` / `Effect` constructor, `effect()` or a worker called directly in a `build` method or a builder closure (`Obx`, `FluxyX`, `FluxyBuilder`, or any closure taking a `BuildContext`, like a bottom sheet's `builder`) makes a new one on every build: its value starts over, and workers pile up. Closures that run later (`onPressed`), `x ??= 0.obs` and `ObxValue`'s initial data (the widget keeps the first one) are not reported.

```dart
Widget build(BuildContext context) {
  final open = false.obs;                    // bad: a new Rx each build
  return Obx(() => Switch(value: open.value, onChanged: (v) => open.value = v));
}
```

Create it once instead: in a controller, or a `State` field.

### fluxy_in_place_edit

An Rx notifies when it gets a new value, not when something inside its old value changes. Assignments, `++` / `--` and List / Map / Set edits on an object read out of an Rx do not notify, so nothing rebuilds.

```dart
rows[i]['qty'] = 3;            // bad
rows.patch(i, {'qty': 3});     // good (the quick fix)

doc['places'][0]['name'] = n;  // bad
doc.setIn(['places', 0, 'name'], n);

rows.value.add(row);           // bad: the raw list
rows.add(row);                 // good
```

Writes through the Rx (`rows[i] = v`, `rx.value = v`) and to an Rx inside an item (`item.count.value++`) are fine. Not reported: files under `test/`, and an edit followed in the same block by `refresh()` / `trigger()` on the same Rx. Not seen: edits through a local variable (`final row = rows[i]; row['x'] = 1;`) and stores back done inside another method.

### fluxy_discarded_worker (opt-in)

A statement that throws away the `Worker` / `Effect` of `ever`, `everAll`, `once`, `debounce`, `interval`, `effect` or `watchRx`, or the subscription of an Rx's `listen()`: nothing can stop it. Workers and effects made directly in a controller's `onInit` / `onReady` are owned and not reported; subscriptions are (`listen` is not owned). Off by default because a watcher meant to live as long as the app is a fine reason to discard one.

```dart
void start() {
  ever(session.user, (_) => reload());       // reported
}
```

## Not in this plugin

Undisposed `StreamSubscription` / `StreamController` fields: enable the SDK's `cancel_subscriptions` and `close_sinks` lints. A redundant `refresh()`: `refresh()` is `@protected`, so the analyzer already warns on each call; the migration codemod (`tool/migrate.dart`) removes the redundant ones.

## Developing

`dart test` runs the rule tests (`analyzer_testing`, with small fluxy_state / flutter stand-ins in `test/stubs.dart`). `analyzer_testing` cannot test fixes; `python3 tool/check_fixes.py <app-dir> <file>` asks the real analysis server (LSP) for the diagnostics and fixes of one file in an app that enables the plugin by `path:`. `print` does not reach the console from a plugin; crashes show on the analysis server's diagnostics page.
