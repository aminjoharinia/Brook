# fluxy_utils

Small helpers:

- **Strings:** `s.isEmail`, `isURL`, `isNum`, `isNumericOnly`, `isPhoneNumber`, `isDateTime` (ISO 8601, real dates only), `isIPv4` / `isIPv6`, `isHexadecimal`, `isMD5` / `isSHA1` / `isSHA256`, `isBool`, `isBinary`; `capitalize`, `capitalizeFirst`, `camelCase`, `snakeCase`, `paramCase`, `numericOnly()`, `removeAllWhitespace`, `isCaseInsensitiveContains(...)`.
- **Durations:** `2.seconds`, `1.5.minutes`, `300.ms`, `await 2.delay()`, `duration.delay()`; `3.14159.toPrecision(2)`.
- **Widgets:** `paddingAll(8)`, `paddingSymmetric(...)`, `marginAll(8)` ….
- **BuildContext:** `context.width` / `height`, `theme`, `textTheme`, `isDarkMode`, `orientation`, `mediaQueryPadding` …. For layout by screen size, use fluxy_ui (`context.screenType`, `context.responsive(...)`).
- **`FluxyPlatform`:** `isWeb`, `isAndroid`, `isIOS`, `isMobile`, `isDesktop` …, from Flutter's `kIsWeb` / `defaultTargetPlatform`.
- **`FluxyQueue`:** runs async jobs one at a time (snackbars use it).

Depends on Flutter and material_ui (for `context.theme`).

Part of [Fluxy](../../FLUXY.md), a fork of GetX (MIT, © Jonny Borges).
