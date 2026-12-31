# Changelog

All Brook packages share one version and one release history: [BROOK.md](https://github.com/aminjoharinia/Brook/blob/main/BROOK.md#changes-from-upstream). Brook was named Fluxy up to v2.2.0; [MIGRATING.md](https://github.com/aminjoharinia/Brook/blob/main/MIGRATING.md) moves an app from Fluxy or GetX.

## 3.8.0

- Released with brook_state and brook_nav 3.8.0, so that all Brook packages have one version again; no change in this package.

## 3.5.0

- New command `brook_lints [directory]`: checks a whole project without the analysis server, waits for every file and fails when one could not be checked. `dart analyze` can miss a plugin's findings and print "No issues found!" when the project contains a nested package; see "Checking a whole project" in the README.

## 3.4.0

- Released with brook_state 3.4.0 (why a widget rebuilt); no change in this package.

## 3.3.0

- `brook_in_place_edit`: nothing after an in-place edit excuses it any more. It accepted a later `refresh()` or `trigger()`, which Brook no longer has; storing the item back (`rows[i] = row`) does not count either.

## 3.1.0

- Released with brook_state 3.1.0 (async data); no change in this package.

## 3.0.1

- First release on pub.dev. Same code as 3.0.0 (the Fluxy → Brook rename); the packages now depend on each other by version.
