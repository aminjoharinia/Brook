# Changelog

All Brook packages share one version and one release history: [BROOK.md](https://github.com/aminjoharinia/Brook/blob/main/BROOK.md#changes-from-upstream). Brook was named Fluxy up to v2.2.0; [MIGRATING.md](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md) moves an app from Fluxy or GetX.

## 3.8.0

- Released with brook_state and brook_nav 3.8.0, so that all Brook packages have one version again; no change in this package.

## 3.5.1

- Fix: `isSHA1` and `isSHA256` check the whole string. Text around a hash was accepted, and a SHA-256 passed as a SHA-1.
- Fix: `camelCase` of separators only (`'!!!'`) is an empty string. It threw a `RangeError`.

## 3.5.0

- Released with brook_state, brook_nav, brook_i18n and brook_lints 3.5.0 (fixes); no change in this package.

## 3.4.0

- Released with brook_state 3.4.0 (why a widget rebuilt); no change in this package.

## 3.3.0

- Released with brook_state 3.3.0 (an Rx notifies only for a new value, undo and redo); no change in this package.

## 3.1.0

- Released with brook_state 3.1.0 (async data); no change in this package.

## 3.0.1

- First release on pub.dev. Same code as 3.0.0 (the Fluxy → Brook rename); the packages now depend on each other by version.
