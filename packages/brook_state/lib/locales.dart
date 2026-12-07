/// The app's language state (`Brook.locale`, `Brook.fallbackLocale`,
/// `Brook.textDirection`, the dictionaries) without the translation helpers.
/// brook_nav's `BrookApp` sets it; brook_i18n (`.tr`, `trCount`…) reads it
/// and re-exports this library.
library;

export 'src/locale/locale_state.dart';
