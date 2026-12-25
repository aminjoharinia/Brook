# Migrating to Brook

From Fluxy (Brook's name up to v2.2.0), from GetX, or from Fluxy before 2.1.0. Since 2.1.0 there is one way to do dependency injection, `Dep` handles, and no compatibility layer: what GetX did another way is removed, and this page says what replaces it.

## From Fluxy

Up to v2.2.0 this project was named Fluxy. v3.0.0 renamed it to Brook and changed nothing else: every `fluxy` became `brook` and every `Fluxy` became `Brook`.

| Fluxy 2.x | Brook 3.0 |
|---|---|
| package `fluxy`, `package:fluxy/fluxy.dart` | package `brook`, `package:brook/brook.dart` |
| packages `fluxy_core`, `fluxy_state`, `fluxy_nav`, `fluxy_i18n`, `fluxy_ui`, `fluxy_utils`, `fluxy_lints` | `brook_core`, `brook_state`, `brook_nav`, `brook_i18n`, `brook_ui`, `brook_utils`, `brook_lints` |
| `Fluxy` (`Fluxy.to`, `Fluxy.back`, …) | `Brook` (`Brook.to`, `Brook.back`, …) |
| `FluxyApp`, `FluxyPage`, `FluxyController`, `FluxyRoute`, every `Fluxy…` type | `BrookApp`, `BrookPage`, `BrookController`, `BrookRoute`, `Brook…` |
| lint rules `fluxy_rx_in_build`, `fluxy_worker_not_disposed`, `fluxy_in_place_edit`, `fluxy_own_unsupported`, `fluxy_discarded_worker` | `brook_rx_in_build`, `brook_worker_not_disposed`, `brook_in_place_edit`, `brook_own_unsupported`, `brook_discarded_worker` |
| `https://github.com/aminjoharinia/Fluxy.git` | `https://github.com/aminjoharinia/Brook.git` (the old address redirects) |

To move an app:

1. In `pubspec.yaml`, rename the `fluxy:` (or `fluxy_…:`) dependency to `brook:` (`brook_…:`), now from pub.dev (`brook: ^3.5.0`); from git, `ref: v3.5.0` and `path: packages/brook` (or `packages/brook_…`).
2. Run the codemod from a Brook checkout: `dart run tool/migrate.dart <app>`. It rewrites the imports, `Fluxy` and every `Fluxy…` type. Or rewrite the imports (`package:fluxy` → `package:brook`) and run `dart fix --apply` (`packages/brook/lib/fix_data.yaml` has the type renames).
3. In `analysis_options.yaml`, rename the plugin (`fluxy_lints:` → `brook_lints:` with `version: ^3.5.0`) and any rule names you set under `diagnostics:`.

Names you chose yourself that contain `Fluxy` (a `FluxyHelpers` class of the app's own) are left alone; the analyzer is the check.

## Dependencies and widgets

Every dependency is a top-level `Dep`. Widgets are plain `StatelessWidget` / `StatefulWidget` and read it with `.of(context)`. A page that owns a controller registers it in its `Binding`; it is closed with the page.

```dart
// before (GetX, or Fluxy < 2.1.0)
class ProductBinding extends Bindings {
  @override
  void dependencies() => Get.lazyPut(() => ProductController());
}

class ProductView extends GetView<ProductController> {
  @override
  Widget build(BuildContext context) => Obx(() => Text(controller.title.value));
}

// after
final product = Dep(() => ProductController());

class ProductBinding extends Binding {
  @override
  void dependencies() => product.register();
}

class ProductView extends StatelessWidget {
  const ProductView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = product.of(context);
    return Obx(() => Text(controller.title.value));
  }
}
```


`of(context)` looks from the widget's place in the tree: its page's scope, the enclosing `DependencyScope`s, the root. Two pages of the same type on the stack (`/product/1` under `/product/2`) each read their own controller. `Get.find` had no context and returned the newest registration, which on such a stack is the top page's, whoever asked.

| Before | After |
|---|---|
| `Get.put(C())` / `Fluxy.put(C())` in `main()` or anywhere | `final c = Dep(() => C());` at the top level; built on first use, kept. `c.put(instance)` to register a ready one |
| `Get.lazyPut(() => C())` in a binding | `c.register()` in the `Binding` (that page's own instance) |
| `Get.find<C>()` in a widget | `c.of(context)` |
| `Get.find<C>()` elsewhere (a service, a redirect, a test) | `c()` |
| `Get.put(C(), tag: 'a')`, `find(tag: 'a')` | a second handle: `final a = Dep(() => C());` |
| `Get.put(C(), permanent: true)` | `Dep(() => C(), permanent: true)` |
| `Get.spawn(() => C())` (a new one per find) | a plain factory function, `C()` |
| `Get.delete<C>()`, `Get.reload<C>()` | `c.delete()` (the builder stays; the next read builds a new one); `c.delete(force: true)` removes it |
| `Get.isRegistered<C>()` | `c.isRegistered` |
| `Get.replace<C>(x)`, `lazyReplace` | `c.put(x)` (replaces and closes the old one) |
| `Get.putOrFind`, `Get.findOrNull` | `c()` / `c.isRegistered` |
| `Get.reset()`, `Get.resetInstance()` | `Brook.reset()` / `Brook.resetInstance()` (tests) |
| a fake in a test: `Get.put<Api>(FakeApi())` before the code under test | `api.overrideWith(FakeApi())`, until `Brook.reset()` / `Brook.clearOverrides()` |
| `Bindings` / `Binding` returning `[Bind.lazyPut(...)]` | `Binding` with `void dependencies() => c.register();` |
| `GetMaterialApp(binds: [Bind.put(Service())])`, `initialBinding` | an app-wide `Dep`, built on first use (or read once in `main()`) |
| `Binds`, `Binder`, `Bind.put` / `lazyPut` / `create` / `find` in the tree | `DependencyScope(dependencies: () => c.register(), child: ...)` |
| `context.get<C>()`, `context.listen<C>()`, `context.find<C>()` | `c.of(context)` (inside an `Obx` to rebuild on its Rx values) |
| `Module` with `dependencies(Dependencies i)`, `RouteReport(dependencies:)` | `DependencyScope` |
| `GetView<C>` / `FluxyView<C>`, `GetWidget` | a `StatelessWidget` that reads `final controller = c.of(context);` in `build` |
| `GetX<C>(init: C(), builder: (c) => ...)` / `FluxyX` | `Obx(() => ...)` reading a `Dep` |
| `GetBuilder<C>(builder: (c) => ...)` / `FluxyBuilder` with `update()` | `ListenableBuilder(listenable: c.of(context), builder: ...)`; better, Rx fields and `Obx` |
| `update(['id'])` with `GetBuilder(id: 'id')` | split the state: Rx fields read in their own `Obx`; `update()` takes no arguments |
| `update(condition)` | `if (condition) update();` |
| `GetBuilder(init: C(), global: false)` (a widget's own controller) | a `StatefulWidget` that makes it in `initState` and calls `onDelete()` in `dispose`, or a `DependencyScope` around the subtree |

## Changing state

A Brook Rx notifies only when it is given a new value. GetX's `refresh()` and `trigger()` are gone, and so is every other way to announce an object edited in place: storing the same object back notifies nothing (debug builds log a warning). Apps on an earlier Brook (3.1 and before) need the same changes, since there `refresh()` was only `@protected` and `items[i] = item` with the same object still notified.

| GetX (or Brook 3.1) | Brook |
|---|---|
| `list.refresh()` right after `list.add` / `remove` / `removeWhere` / `clear` … | nothing: those notify (the codemod drops these) |
| an item edited in place, then `items[i] = item` or `items.refresh()` | a new item: `items[i] = item.copyWith(price: 3)`; map rows: `items.patch(i, {'price': 3})` |
| `doc['a']['b'] = v; doc.refresh()` | `doc.setIn(['a', 'b'], v)` |
| `person.update((p) { p.name = 'x'; })` | `person.update((p) => p.copyWith(name: 'x'))` (the callback returns the new value) |
| `rx.value.field = x; rx.refresh()` | `rx.value = rx.value.copyWith(field: x)` |
| `RxSet.update((s) => ...)` | `set.add` / `set.remove`, or `set.value = {...set, x}` |
| `change(sameList, status: RxStatus.success())` / `setSuccess(sameList)` after editing it | pass a new list: `setSuccess([...list, x])` |
| a third-party object that changed inside, then `refresh()` | a version Rx read with it: `mapVersion.value++` |
| `list.refresh()` (or storing a copy of the list back) only to redraw something derived from it, such as a warning badge | give the derived data its own Rx (`final warnings = <int, String>{}.obs;`) and write that; a copy of the list is a new value, so it rebuilds everything that reads the list and becomes an undo step |
| `rx.trigger(sameValue)` to fire an event again | a new value each time: a counter (`scrollToTop.value++`) or a new event object |

## Names and behaviour

Brook keeps GetX's API under its own names (no deprecated aliases): every `Get` prefix became `Brook`. Member names did not change (`Brook.to`, `Brook.back`, `getPages:` …), nor did the short idioms: `.obs`, `Rx…`, `Obx`, `ObxValue`, `StateMixin`, `.tr`, the `BrookStatus` cases (`LoadingStatus`, `SuccessStatus`, `ErrorStatus`, `EmptyStatus`).

To move an app: in `pubspec.yaml`, rename the `get:` dependency to `brook:`, then run the codemod from a Brook checkout (`dart run tool/migrate.dart <app>`, see [tool/README.md](tool/README.md)). Or rewrite the imports (`package:get/` → `package:brook/`) and run `dart fix --apply`: the `brook` package ships the type renames in `packages/brook/lib/fix_data.yaml` (`dart fix` cannot rename GetX 4's upper-case enum values such as `SnackPosition.BOTTOM`; the codemod does). The codemod also drops `refresh()` calls that follow a write that already notifies (`refresh()` is `@protected` in Brook), fixes deep `package:get/<path>` imports, and lists what to review: the other `refresh()` calls and strings that still name GetX. Neither tool rewrites dependency injection (`Get.put` / `find`, `GetView`, `GetBuilder`, `GetX`, `Bind`): the compiler then points at each use, and [Dependencies and widgets](#dependencies-and-widgets) says what replaces it.

Behaviour to know: as in GetX 4, app-wide dependencies and translations set up in `main()` survive the `BrookApp` being disposed and mounted again (since v1.6.0); only a page's own `bindings` close with it. `Brook.reset()` clears everything, for tests.

Since v1.7.0 a language never turns the app right-to-left by itself (GetX flipped it for `fa`, `ar`, `he`, `ps`, `ur`): an app that wants that passes `BrookApp(directionFor: (l) => rtlLanguages.contains(l.languageCode) ? TextDirection.rtl : TextDirection.ltr)`. Apps that used `Locale('persian', 'US')` to avoid the flip can use `Locale('fa', 'IR')`. Other translation changes: [brook_i18n, Coming from GetX](packages/brook_i18n/README.md#coming-from-getx).

| GetX | Brook |
|---|---|
| `package:get/get.dart` (package `get`) | `package:brook/brook.dart` (package `brook`) |
| `Get` (`Get.to`, `Get.back`, …) | `Brook` (`Brook.to`, `Brook.back`, …); not the DI calls, see below |
| `GetInterface` | `BrookInterface` |
| `GetMaterialApp` | `BrookApp` |
| `GetCupertinoApp` | `BrookCupertinoApp` |
| `GetPage` | `BrookPage` |
| `GetPageBuilder` | `BrookPageBuilder` |
| `GetRouteAwarePageBuilder` | `BrookRouteAwarePageBuilder` |
| `GetMiddleware` | `BrookPage(redirect:)` / `BrookApp(redirect:)` (`FluxyMiddleware` until v1.2.0) |
| `GetDelegate` | `BrookDelegate` |
| `GetInformationParser` | `BrookInformationParser` |
| `GetNavigator` | `BrookNavigator` |
| `GetObserver` | `BrookObserver` |
| `GetRouterOutlet` | `BrookRouterOutlet` (`parent:` instead of `anchorRoute:` since v1.2.0) |
| `IGetNavigation` | `BrookNavigation` (since v1.3.0) |
| `SmartManagement`, `Get.smartManagement` | removed in v1.4.0: app-wide `Dep`s live until `delete`; page `bindings` / `DependencyScope` give a page's lifetime |
| `lazyPut(fenix: true)` | a `Dep` (its builder stays after `delete`) |
| `RouterReportManager`, `RouteReportMixin` | page scopes; `DependencyScope` |
| `GetPageRoute` | `BrookPageRoute` |
| `GetModalBottomSheetRoute` | `BrookModalBottomSheetRoute` |
| `GetPageRouteTransitionMixin` | `BrookPageRouteTransitionMixin` |
| `GetSnackBar` | `BrookSnackBar` |
| `GetSnackBarState` | `BrookSnackBarState` |
| `SnackPosition.BOTTOM`, `SnackStyle.FLOATING`, `SnackbarStatus.OPEN` … (GetX 4) | lower case: `SnackPosition.bottom`, `SnackStyle.floating`, `SnackbarStatus.open` … (codemod only: `dart fix` has no fix for enum values) |
| `GetHeroScope` | `BrookHeroScope` |
| `GetBackGestureController` | `BrookBackGestureController` |
| `GetBackGestureDetector` | `BrookBackGestureDetector` |
| `GetBackGestureDetectorState` | `BrookBackGestureDetectorState` |
| `GetNavigationExt` | `BrookNavigationExt` |
| `GetResetExt` | `BrookResetExt` |
| `GetxController` | `BrookController` |
| `GetxService` | `BrookService` |
| `GetxServiceMixin` | `BrookServiceMixin` |
| `GetLifeCycleMixin` | `BrookLifeCycleMixin` |
| `GetView`, `GetWidget` | removed: a `StatelessWidget`, see below |
| `Bindings` | `Binding` with `void dependencies()` that calls `handle.register()` |
| `GetBuilder`, `GetX` | removed: `Obx`, or Flutter's `ListenableBuilder`, see below |
| `GetStatus` | `BrookStatus` |
| `GetListenable` | `BrookListenable` |
| `GetNotifier` | `BrookNotifier` |
| `GetTickerProviderStateMixin` | `BrookTickerProviderStateMixin` |
| `GetSingleTickerProviderStateMixin` | `BrookSingleTickerProviderStateMixin` |
| `GetReactiveExt` | `BrookReactiveExt` |
| `GetResponsiveView` | removed in v2.0.0: `ScreenTypeBuilder` / `context.screenType` (controller through a `Dep`'s `.of(context)`) |
| `GetResponsiveWidget` | removed in v2.0.0: `ScreenTypeBuilder` |
| `GetResponsiveMixin` | removed in v2.0.0: `ScreenTypeBuilder` |
| `GetAnimatedBuilder`, `.fadeIn()` … | removed in v2.0.0: Flutter's `TweenAnimationBuilder` / implicit animations, or an animation package |
| `GetPlatform` | `BrookPlatform` |
| `GetUtils` | removed in v2.0.0: the String extensions (`s.isEmail`, `s.camelCase` …) |
| `GetStringUtils` | `BrookStringUtils` |
| `GetNumUtils` | `BrookNumUtils` |
| `GetDurationUtils` | `BrookDurationUtils` |
| `GetDynamicUtils` | `BrookDynamicUtils` |
| `GetQueue` | `BrookQueue` |
| `GetQueueCancelledException` | `BrookQueueCancelledException` |
| `Get.until((route) => route.isFirst)` | `Brook.backToFirst()` (closes dialogs and sheets too; since v1.6.0) |
| `Get.key.currentState` (null without an app) | `Brook.navigator` (null without an app; `Brook.key` throws there; since v1.6.0) |
| automatic right-to-left for `fa` / `ar` / `he` / `ps` / `ur` | `BrookApp(textDirection:)` / `directionFor:` (left-to-right otherwise; since v1.7.0) |
| `trPlural(pluralKey, n)` (`n == 1`) | same call on the CLDR `one` category; `trCount(n)` with `key.one` / `key.few` / … forms (since v1.7.0) |

## Moving an app that uses flutter/material

Brook is built on `material_ui` / `cupertino_ui`, so `BrookApp(theme:, themeMode:)` take their types, and an app importing `package:flutter/material.dart` gets `ThemeData` / `ThemeMode` type errors. Moving an app took these steps:

1. Add `material_ui` and `cupertino_ui` to `pubspec.yaml`, and rewrite the imports: `dart run tool/migrate.dart <app> --material-ui` turns `package:flutter/material.dart` into `package:material_ui/material_ui.dart` and `flutter/cupertino` into `cupertino_ui`.
2. Packages still on `flutter/material` (date pickers, `printing`, `intl_phone_field`, `flutter_slidable` …) read `flutter/material`'s `Theme`. Wrap the app in `MaterialUiCompatibilityBridge` (deprecated, but the official bridge) in `BrookApp(builder:)`, so they get the app's colours and fonts, dark mode included:

   ```dart
   builder: (context, child) =>
       // ignore: deprecated_member_use
       MaterialUiCompatibilityBridge(delegates: const [], child: child!),
   ```

3. Localizations: keep those packages' delegates as `flutter/material` ones (for example `PersianMaterialLocalizations.delegate`, and `DefaultMaterialLocalizations.delegate` imported `as legacy` from `flutter/material`), and add `material_ui`'s `GlobalMaterialLocalizations.delegate` and `cupertino_ui`'s `GlobalCupertinoLocalizations.delegate` for the app's own widgets.
4. Code that hands `MaterialLocalizations` to such a package imports that type from `flutter/material`.

Remove the bridge once those packages move to `material_ui`.

