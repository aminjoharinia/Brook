# Changelog

All Brook packages share one version and one release history: [BROOK.md](https://github.com/aminjoharinia/Brook/blob/main/BROOK.md#changes-from-upstream). Brook was named Fluxy up to v2.2.0; [MIGRATING.md](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md) moves an app from Fluxy or GetX.

## 3.8.0

- Released with brook_state and brook_nav 3.8.0, so that all Brook packages have one version again; no change in this package.

## 3.5.1

- Fix: `trCount` uses the current language's text for the key when that language has no plural forms. It took the forms of the fallback language first, so a French app could show "3 items".

## 3.5.0

- Fix: plural forms of numbers Dart prints with an exponent (`1.5e-7`, `1.5e21`) threw a `FormatException`.
- Slovenian has its own plural rules (`one`, `two`, `few`, `other`); it followed the English ones.

## 3.4.0

- Released with brook_state 3.4.0 (why a widget rebuilt); no change in this package.

## 3.3.0

- Released with brook_state 3.3.0 (an Rx notifies only for a new value, undo and redo); no change in this package.

## 3.1.0

- Released with brook_state 3.1.0 (async data); no change in this package.

## 3.0.1

- First release on pub.dev. Same code as 3.0.0 (the Fluxy → Brook rename); the packages now depend on each other by version.
