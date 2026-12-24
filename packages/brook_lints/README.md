# brook_lints

An analyzer plugin that reports Brook mistakes the compiler cannot see: workers nobody disposes, state created on every build, data changed behind an Rx's back. Its diagnostics show in the IDE and in `dart analyze` / `flutter analyze`, so CI sees them too. Most come with a quick fix.

It is not a dependency: apps enable it in `analysis_options.yaml` (the root one; nested options files cannot enable plugins). Needs Dart 3.10 / Flutter 3.38 or newer; built against Dart 3.14 (`analyzer` 14.7, `analysis_server_plugin` 0.3).

```yaml
# analysis_options.yaml, top level (not under analyzer:)
plugins:
  brook_lints:
    version: ^3.4.0
    diagnostics:
      brook_discarded_worker: true   # the one opt-in rule
```

Restart the Dart analysis server (or the IDE) after changing the `plugins` section. Silence one place with the plugin prefix:

```dart
// ignore: brook_lints/brook_in_place_edit
// ignore_for_file: brook_lints/brook_discarded_worker
```

**Cost:** the plugin runs in its own process and analyzes the code again, so each `flutter analyze` from the command line takes about 6 s more, plus about 7 s per 100k lines (measured on Dart 3.14, warm). In the IDE that is paid once at startup; after that it is incremental.

## Checking a whole project (CI)

`dart analyze` and `flutter analyze` can print "No issues found!" although the plugin has findings (seen with Dart 3.14). When part of the project is a context of its own (a nested package, or a folder with its own `analysis_options.yaml`), the analysis server starts a second copy of the plugin for it, and `dart analyze` stops as soon as the first copy is done. What the other one finds later is dropped. It depends on timing, so large projects are hit most. Two ways around it:

- **The `brook_lints` command** runs the same rules with the settings of your `analysis_options.yaml`, but without the analysis server. It waits for every file, and fails (exit code 2) if some file could not be checked:

  ```bash
  dart pub global activate brook_lints
  dart pub global run brook_lints path/to/app
  ```

  It exits with 1 when it finds warnings or errors.
- **Exclude the nested package**, if you don't need it analyzed, so only one copy runs:

  ```yaml
  analyzer:
    exclude:
      - lib/vendored_package/**
  ```

## Rules

| Rule | On by default | Fix |
|---|---|---|
| `brook_own_unsupported` | yes (warning) | `onDispose(...)` |
| `brook_worker_not_disposed` | yes (warning) | add the disposal |
| `brook_rx_in_build` | yes (warning) | — |
| `brook_in_place_edit` | yes (warning) | `patch` / `setIn` |
| `brook_discarded_worker` | no (info) | `own(...)` |

### brook_own_unsupported

`own(x)` with a type `own()` cannot dispose throws when the controller starts. `own()` takes an `Effect`, `Worker`, `Workers`, Rx / `Computed`, `ChangeNotifier`, `StreamSubscription`, `StreamController` or `Timer`; a closure there was meant for `onDispose`.

```dart
own(() => socket.close());      // bad
onDispose(() => socket.close()); // good

late final box = own(Box());     // bad: Box is none of the above
```

### brook_worker_not_disposed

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

### brook_rx_in_build

`.obs`, an Rx / `Computed` / `Effect` constructor, `effect()` or a worker called directly in a `build` method or a builder closure (`Obx`, `ObxValue`, or any closure taking a `BuildContext`, like a bottom sheet's `builder`) makes a new one on every build: its value starts over, and workers pile up. Closures that run later (`onPressed`), `x ??= 0.obs` and `ObxValue`'s initial data (the widget keeps the first one) are not reported.

```dart
Widget build(BuildContext context) {
  final open = false.obs;                    // bad: a new Rx each build
  return Obx(() => Switch(value: open.value, onChanged: (v) => open.value = v));
}
```

Create it once instead: in a controller, or a `State` field.

### brook_in_place_edit

An Rx notifies when it gets a new value, not when something inside its old value changes. Assignments, `++` / `--` and List / Map / Set edits on an object read out of an Rx do not notify, so nothing rebuilds.

```dart
rows[i]['qty'] = 3;            // bad
rows.patch(i, {'qty': 3});     // good (the quick fix)

doc['places'][0]['name'] = n;  // bad
doc.setIn(['places', 0, 'name'], n);

rows.value.add(row);           // bad: the raw list
rows.add(row);                 // good
```

Writes through the Rx (`rows[i] = v`, `rx.value = v`) and to an Rx inside an item (`item.count.value++`) are fine. Not reported: files under `test/`. Nothing after the edit excuses it: Brook has no `refresh()` or `trigger()`, and storing the edited item back (`rows[i] = row`) notifies nothing (brook_state logs a warning for that at run time). Not seen: edits through a local variable (`final row = rows[i]; row['x'] = 1;`) and stores back done inside another method.

### brook_discarded_worker (opt-in)

A statement that throws away the `Worker` / `Effect` of `ever`, `everAll`, `once`, `debounce`, `interval`, `effect` or `watchRx`, or the subscription of an Rx's `listen()`: nothing can stop it. Workers and effects made directly in a controller's `onInit` / `onReady` are owned and not reported; subscriptions are (`listen` is not owned). Off by default because a watcher meant to live as long as the app is a fine reason to discard one.

```dart
void start() {
  ever(session.user, (_) => reload());       // reported
}
```

## Not in this plugin

Undisposed `StreamSubscription` / `StreamController` fields: enable the SDK's `cancel_subscriptions` and `close_sinks` lints. A leftover `refresh()`: Brook has none, so it is a compile error; the migration codemod (`tool/migrate.dart`) removes the redundant ones and lists the rest.

## Developing

`dart test` runs the rule tests (`analyzer_testing`, with small brook_state / flutter stand-ins in `test/stubs.dart`). `analyzer_testing` cannot test fixes; `python3 tool/check_fixes.py <app-dir> <file>` asks the real analysis server (LSP) for the diagnostics and fixes of one file in an app that enables the plugin by `path:`. `print` does not reach the console from a plugin; crashes show on the analysis server's diagnostics page.
