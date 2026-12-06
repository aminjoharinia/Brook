/// The app's language state (`Fluxy.locale`, `Fluxy.fallbackLocale`,
/// `Fluxy.textDirection`, the dictionaries) without the translation helpers.
/// fluxy_nav's `FluxyApp` sets it; fluxy_i18n (`.tr`, `trCount`…) reads it
/// and re-exports this library.
library;

export 'src/locale/locale_state.dart';
