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

## Coming back after the system closed the app

Android closes apps in the background when it needs memory. Give the app a `restorationScopeId`, any text, and its pages are there again when the user returns:

```dart
BrookApp(restorationScopeId: 'app', getPages: pages);
```

- **Pages opened by name come back**, in order, with their address and arguments. The redirects run for each again: a user who was signed out meanwhile lands on your sign-in page.
- **Arguments.** Text, numbers and booleans are saved as they are. For anything else, a map or a list too, say how. Save an id rather than all of the data, since the system limits the size:

  ```dart
  BrookPage(
    name: productRoute.name,
    page: () => const ProductView(),
    restorableArguments: RestorableArguments<Product>(
      save: (product) => product.toJson(),
      restore: (saved) => Product.fromJson(saved),
    ),
  );
  ```

- **What cannot be built again is left out**, with the pages above it: `Brook.to(() => Page())`, and arguments nobody can save. Debug builds log which page and why. With no page left, the app starts at its `initialRoute`.
- **Inside a page**, Flutter's own restoration works: `ListView(restorationId: 'list')` keeps its scroll position, `TextField(restorationId: 'name')` its text. In nested pages, give the `BrookRouterOutlet` a `restorationScopeId` too.
- **Not saved:** your controllers and Rx values, open dialogs, and the results pages were going to return (`await Brook.toNamed(...)` belongs to the closed app).

On iOS, restoration also has to be [turned on in the Xcode project](https://api.flutter.dev/flutter/services/RestorationManager-class.html). The web needs none of this, since the browser keeps the address. To try it on Android, turn on "Don't keep activities" in the developer options.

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
- `cube`, `swing` (a door): the page turns in depth.
- `shutters`, `mosaic` (from the tap), `bubbles`, `drip`, `star` and `diaphragm` (a camera's blades; both from the tap): the page shows through a growing shape.
- `focus`: one page blurs into the other. Try it on an old phone first; blurring is the costly one.
- `native` (Flutter's for the platform), `noTransition`.

`tapReveal`, `liquid`, `mosaic`, `star` and `diaphragm` start from the page's `alignment:` instead, when it has one. For one of your own, extend `CustomTransition` and pass it as `customTransition:`.

### A random one each time

`randomTransitions:` of the app opens each page with another transition, never the same twice in a row. Name the ones you want, or take them all:

```dart
BrookApp(
  randomTransitions: const [Transition.star, Transition.cube, Transition.liquid],
  getPages: pages,
)

BrookApp(randomTransitions: Transition.all, getPages: pages)
```

- A page goes back with the transition it came with.
- A page (or `Brook.to`) with a `transition:` or `customTransition:` of its own keeps it, and so does a `fullscreenDialog`. `randomTransitions` wins over the app's `defaultTransition:` and `customTransition:`.
- `Transition.all` leaves out `noTransition`, `native` and `cupertinoDialog`. An `OutlineTransition` can't be in the list.
- With names from a server or a setting: `Transition.values.byName('star')`.

### Changing it while the app runs

For a choice in the app's settings, set the default; the next page uses it:

```dart
Brook.defaultTransition = Transition.cube;    // null: the theme's
Brook.randomTransitions = Transition.all;     // or a random one each time
Brook.transitionSpeed = 1.5;                  // one and a half times as fast; .5: half as fast
```

The transition set last is used. The speed is for every page, also one with a duration of its own. A page that is open already goes back the way it came, at the new speed. Saving the choice is up to the app: read it back into `defaultTransition:` when it starts. A `BrookApp` rebuilt with another `defaultTransition:`, `randomTransitions:`, `transitionDuration:`, `transitionSpeed:` or `reduceMotion:` changes it too.

### Reduced motion

When the phone is set to reduce motion, pages open with a fade of 150 ms, whatever transition they have, and the page under them stays still. Only `noTransition` keeps having none.

```dart
Brook.reduceMotion = true;  // a switch of your own; false: never, null: ask the phone
if (Brook.reduceMotion) ... // whether pages only fade now
```

`BrookApp(reduceMotion: ...)` sets it from the start. Dialogs, sheets and snackbars are not changed.

### Your own logo

`OutlineTransition` opens the page through any shape, such as your logo. It grows from the tap, or from the page's `alignment:`, until the page is all there.

1. Open the logo's SVG file in a text editor and find its path: `<path d="M50 0 L61 35 ..." />`.
2. Copy the text in `d="..."` and give it to `OutlineTransition.svg`:

```dart
// Keep it in a final: it measures the shape once.
final logoTransition = OutlineTransition.svg(
  'M50 0 L61 35 H98 L68 57 L79 91 L50 70 L21 91 L32 57 L2 35 H39 Z',
);
```

3. Use it for one page, or for every page of the app:

```dart
BrookPage(name: '/a', page: () => const A(), customTransition: logoTransition)

BrookApp(customTransition: logoTransition, getPages: pages)
```

`Brook.to`, `off` and `offAll` take it too: `Brook.to(() => const A(), customTransition: logoTransition)`.

| Option | Default | |
| --- | --- | --- |
| `size` | `.5` | How large the logo shows before it fills the screen, as a part of the page's shorter side (up to 1). |
| `duration` | 500 ms | Used when neither the page nor the app has a `transitionDuration`. |
| `stroke` | none | A line around the shape: `BorderSide(color: Colors.white, width: 3)`. |
| `shadow` | none | The color of a soft shadow around the shape. |
| `color` | none | The shape starts filled with this color, which then clears to show the page. |
| `spin` | `0` | Turns the shape makes while it is small, clockwise; below 0 the other way. For round logos. |
| `evenOdd` | `false` | `true` for an SVG with `fill-rule="evenodd"`. Try it too when holes, such as eyes, come out filled. |

- Several `<path>`s: join their texts with a space, `'M10 10 ... Z M40 40 ... Z'`. Each has to start with a capital `M`.
- The SVG has to have filled shapes. For a logo drawn with lines, use "outline stroke" (or "expand") in the design tool first; a shape without an inside throws a `FlutterError`.
- Only `<path>`s work: convert circles, rectangles and text to paths, and flatten any `transform`, when you export.
- The colors of the SVG are not used: the new page shows through the shape. A PNG or JPG does not work.

With a Flutter `Path` instead of the text of an SVG, use `OutlineTransition` itself. The path can be one you draw, or come from a package such as [path_drawing](https://pub.dev/packages/path_drawing), which your app then has to depend on:

```dart
import 'package:brook_nav/brook_nav.dart';
import 'package:path_drawing/path_drawing.dart';

final logoTransition = OutlineTransition(
  parseSvgPathData('M50 0 L100 100 H0 Z'),
);
```

Both take the options above; `evenOdd` is only for `.svg`, as a `Path` has its own `fillType`:

```dart
final logoTransition = OutlineTransition(
  logoPath,
  size: .6, // how large the logo shows before it fills the screen
  duration: const Duration(milliseconds: 400),
);
```

### Icons that tell where a page leads

`OutlineTransition.icon` has shapes for common pages, so the next page opens through a gear, a stopwatch or a person:

```dart
final toSettings = OutlineTransition.icon(
  OutlineIcon.settings,
  color: Colors.blue, // each of these three is off without it
  stroke: const BorderSide(color: Colors.white, width: 3),
  shadow: Colors.black54,
);

BrookPage(name: '/settings', page: () => const Settings(), customTransition: toSettings)
```

`OutlineIcon` has `timer`, `settings`, `profile`, `home`, `search`, `cart`, `favorite`, `message`, `notifications` and `camera`. For any other, pass the path of an SVG icon to `OutlineTransition.svg`; an `IconData` such as `Icons.star` does not work, as Flutter gives no path for it.

With `animated: true` the gear turns and the hand of the stopwatch goes round while they grow; the other icons have no motion.

A page in nearly the color of the one before hardly shows its shape: `color` helps most then, `stroke` and `shadow` set it apart from the page below. None of them blurs. Keep icons for a few main pages; on every page they get tiring.

## Overlays

`Brook.dialog`, `defaultDialog`, `generalDialog`, `bottomSheet`, `snackbar` / `rawSnackbar`, `showOverlay`. `Brook.back()` and the system back button close a snackbar, then a dialog or sheet (on the root navigator, then on an outlet's), then the page; the last page stays. `back(times: n)` counts each dialog or sheet as a step. `Brook.isDialogOpen` / `isBottomSheetOpen` count the open ones on any navigator; `closeDialog` / `closeBottomSheet` close the newest one and `closeAllDialogs` / `closeAllBottomSheets` all of them, whatever is above; those under a page opened later stay.

### One look for all snackbars

```dart
BrookApp(
  snackbarStyle: const SnackbarStyle(
    backgroundColor: Colors.indigo,
    textColor: Colors.white,
    borderRadius: 12,
    position: SnackPosition.bottom,
  ),
  getPages: pages,
);

Brook.snackbar('Saved', 'Your changes are safe'); // in that style
Brook.snackbar('Oops', 'No network', backgroundColor: Colors.red); // a call wins
Brook.snackbarStyle = otherStyle; // the next ones, while the app runs
```

It is for `Brook.snackbar` and `Brook.rawSnackbar`; a `BrookSnackBar` you make yourself keeps its own look. How long one stays (`duration:`) is up to each call. To show one when a value changes, see `RxListener` in [brook_state](https://github.com/aminjoharinia/Brook/blob/main/packages/brook_state/README.md#showing-a-snackbar-when-a-value-changes).

## Tests

`BrookTestMode.active = true` with `BrookTestMode.setTestArguments(...)` / `setTestParameters(...)` gives `Brook.arguments` / `Brook.parameters` without an app.

Part of [Brook](../../BROOK.md), a fork of GetX (MIT, © Jonny Borges).
