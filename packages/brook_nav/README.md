# brook_nav

Navigation for Brook: `BrookApp` / `BrookCupertinoApp` (`.router`), `BrookPage`, `Brook.to / toNamed / off / back`, redirects, nested `BrookRouterOutlet`, transitions, dialogs, bottom sheets and snackbars.

Depends on: brook_core, brook_state. The language settings of `BrookApp` (`locale`, `translations`, `textDirection`…) fill the language state in `package:brook_state/locales.dart`; add brook_i18n for `.tr`, plurals and digits.

## Pages and addresses

```dart
BrookApp.router(
  getPages: [
    BrookPage(name: '/', page: () => const Home()),
    BrookPage(name: '/item/:id', page: () => const Item()),
    BrookPage(name: '/settings', page: () => const Settings()),
  ],
  unknownRoute: BrookPage(name: '/404', page: () => const NotFound()),
);

Brook.toNamed('/item/42?tab=2');   // Brook.parameters == {'id': '42', 'tab': '2'}
Brook.to(() => const Detail());    // a page outside the table, at /Detail (pass routeName: for a stable URL)
final ok = await Brook.toNamed<bool>('/settings'); // Brook.back(result: true)
```

- Segments match by priority, whatever the order the pages are listed in: static (`/settings`) before `:param` before `*wildcard`. `:name?` is optional. A trailing slash doesn't matter, case does.
- The history is an immutable `NavStack` (`Brook.rootController.rootDelegate.stack`). Navigations run one at a time in call order; with nothing pending, the stack changes before the call returns. `Brook.back()` and the back button cancel the newest navigation still waiting for an async redirect, and `offAll` / `offAllNamed` cancel all of them, so a slow redirect never blocks the way out (a cancelled one's future completes with null).
- A page's future completes when it leaves the stack, with the value it was popped with (`Brook.back(result:)`, `Navigator.pop(context, value)`, the back gesture); otherwise null.
- The system back button closes an open drawer first. Then it asks the `PopScope` of the page it would close, nested pages included; `Brook.back()` closes the page without asking.
- An unknown address opens `unknownRoute` but keeps its address (URL, `Brook.currentRoute`, query in `Brook.parameters`). So does one that cannot be decoded (`/item?q=%FF`).
- Browser back / forward and deep links: an address already on the stack is gone back to (the entries above it leave); a new one is pushed.
- Same address twice: by default the old entry moves to the top (`preventDuplicateHandlingMode` on the page: `reorderRoutes`, `recreate`, `popUntilOriginalRoute`, `doNothing`; `preventDuplicates: false` pushes a second one).

## Typed arguments

A `BrookRoute<A>` ties a route name to the type of its arguments:

```dart
const productRoute = BrookRoute<Product>('/product/:id');

BrookPage(name: productRoute.name, page: () => const ProductView());

productRoute.to(product, path: {'id': product.id}); // only a Product compiles
productRoute.off(product, path: {'id': product.id});
productRoute.offAll(product, path: {'id': product.id});

final product = productRoute.of(context);  // in a widget
final product = productRoute.current;      // in a controller (top page)
final maybe = productRoute.maybeOf(context); // null when not a Product
```

`location(path)` fills the `:param` segments (URL-encoded; a missing one throws). Arguments of another type throw a `RouteArgumentError` naming the route and both types. Use `BrookRoute<Product?>` for optional arguments. Going to an address already on the stack with other arguments builds the page again, so the screen shows the new ones.

## Redirects

```dart
BrookApp.router(
  getPages: pages,
  // Every address, the first one included.
  redirect: (r) => r.isUnknown || r.path == '/' ? startRoute() : null,
);

BrookPage(
  name: '/admin',
  page: () => const Admin(),
  // Also runs for the children, outer pages first.
  redirect: (r) async => await auth.signedIn() ? null : '/login?then=${r.location}',
  children: [BrookPage(name: '/users', page: () => const Users())],
);
```

A redirect returns null (go on), another address, or `NavRequest.stop` (cancel; the future completes with null). `NavRequest` has the match (`path`, `parameters`, `isUnknown`), the `arguments` and `isInitial`. `BrookPage(onEnter:, onLeave:)` are called when the page's entry goes on or leaves the stack.

## Nested pages

```dart
BrookPage(
  name: '/home',
  participatesInRootNavigator: true,   // the root navigator shows this shell
  page: () => const Scaffold(body: BrookRouterOutlet(parent: '/home', initialRoute: '/home/feed')),
  children: [
    BrookPage(name: '/feed', page: () => const Feed()),
    BrookPage(name: '/post/:id', page: () => const Post()),
  ],
);
```

The outlet shows the pages of the current address below `parent` (all levels, or `levels:`). A pop inside it moves the address up a level and the URL follows. `Brook.currentRoute` is the full address. `id:` / `Brook.nestedKey` are for independent navigators with their own history.

## Transitions

`transition:` on a page or in `Brook.to`, `defaultTransition:` for the whole app:

```dart
BrookPage(
  name: '/photo/:id',
  transition: Transition.tapReveal,
  page: () => const Photo(),
)
```

- Slides: `rightToLeft`, `leftToRight`, `upToDown`, `downToUp`, `rightToLeftWithFade`, `leftToRightWithFade`, `cupertino`.
- Fades: `fade` (rising), `fadeIn`.
- Growing: `zoom`, `topLevel`, `size`, `circularReveal` (from the center), `tapReveal` (from the place tapped).
- `liquid`: a wave, highest where the tap was. `depth`: a sheet rises and the page under it sinks back.
- `native` (Flutter's for the platform), `noTransition`.

`tapReveal` and `liquid` start from the page's `alignment:` instead, when it has one. For one of your own, extend `CustomTransition` and pass it as `customTransition:`.

## Overlays

`Brook.dialog`, `defaultDialog`, `generalDialog`, `bottomSheet`, `snackbar` / `rawSnackbar`, `showOverlay`. `Brook.back()` and the system back button close a snackbar, then a dialog or sheet (on the root navigator, then on an outlet's), then the page; the last page stays. `back(times: n)` counts each dialog or sheet as a step. `Brook.isDialogOpen` / `isBottomSheetOpen` count the open ones on any navigator; `closeDialog` / `closeBottomSheet` close the newest one and `closeAllDialogs` / `closeAllBottomSheets` all of them, whatever is above; those under a page opened later stay.

## Tests

`BrookTestMode.active = true` with `BrookTestMode.setTestArguments(...)` / `setTestParameters(...)` gives `Brook.arguments` / `Brook.parameters` without an app.

Part of [Brook](../../BROOK.md), a fork of GetX (MIT, © Jonny Borges).
