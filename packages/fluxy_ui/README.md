# fluxy_ui

Responsive layout by window size class. Everything reads the window through `MediaQuery`, so a widget using it rebuilds when the window is resized or split.

```dart
// The window's size class: watch, phone, tablet or desktop.
if (context.screenType == ScreenType.desktop) ...

// A value per size class. A missing one falls back to the nearest smaller
// size class, then the nearest larger.
final columns = context.responsive(phone: 1, tablet: 2, desktop: 4);

// A widget per size class, with the same fallback.
ScreenTypeBuilder(
  phone: (context) => const ListPage(),
  desktop: (context) => const ListAndDetailPage(),
);

// Percent of the window.
SizedBox(height: context.hp(50), width: context.wp(30));
```

The size class comes from the window width: below 300 a watch, from 300 a phone, from 600 a tablet, from 1200 a desktop. Other breakpoints for a subtree: `ScreenBreakpointsScope(breakpoints: const ScreenBreakpoints(tablet: 720), child: ...)`.

Depends on Flutter only.

Part of [Fluxy](../../FLUXY.md), a fork of GetX (MIT, © Jonny Borges).
