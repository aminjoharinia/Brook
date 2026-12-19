import 'dart:ui';

import 'package:brook_core/brook_core.dart';
import 'package:brook_state/brook_state.dart';

/// The app's language state: the locale, the fallback locale, the
/// dictionaries and the text-direction rule, in one place. Plain Dart;
/// brook_nav wires it to the app, brook_i18n translates with it (`.tr`).
///
/// `locale` and `fallbackLocale` are reactive: an `Obx` (or `Computed`) that
/// reads them rebuilds when they change. `.tr` subscribes through [version],
/// which also moves when the dictionaries change.
class BrookLocales {
  BrookLocales._();

  static final BrookLocales instance = BrookLocales._();

  final Rxn<Locale> _locale = Rxn<Locale>();
  final Rxn<Locale> _fallbackLocale = Rxn<Locale>();

  /// The loaded dictionaries, by key as given ("lang_COUNTRY", "lang",
  /// "en-US", "zh_Hant"...). Stored as given, never copied.
  final Map<String, Map<String, String>> translations = {};

  /// Bumped on every locale or dictionary change.
  final RxInt version = 0.obs;

  /// Called once per key (until the locale or the dictionaries change) when
  /// `.tr` finds a key in no dictionary. For logging; see
  /// `LocalesIntl.onMissingTranslation`.
  void Function(String key, Locale? locale)? onMissing;
  final Set<String> _reportedMissing = {};

  /// Tells [onMissing] about [key], once.
  void reportMissing(String key) {
    final callback = onMissing;
    if (callback != null && _reportedMissing.add(key)) {
      callback(key, _locale.peek);
    }
  }

  /// The app's text-direction rule (D2: the language never sets it by
  /// itself). Set by the app (`BrookApp(textDirection:, directionFor:)`).
  TextDirection? fixedDirection;
  TextDirection Function(Locale locale)? directionFor;

  /// The app's text direction for the current locale: [fixedDirection], else
  /// [directionFor] of the locale, else left-to-right. Reactive on the locale.
  TextDirection get textDirection {
    final locale = _locale.value;
    final fixed = fixedDirection;
    if (fixed != null) return fixed;
    final rule = directionFor;
    if (rule != null && locale != null) return rule(locale);
    return TextDirection.ltr;
  }

  Locale? get locale => _locale.value;

  /// [locale] without subscribing the running `Obx` / `Computed`.
  Locale? get peekLocale => _locale.peek;

  /// [fallbackLocale] without subscribing the running `Obx` / `Computed`.
  Locale? get peekFallbackLocale => _fallbackLocale.peek;
  set locale(Locale? value) {
    if (_locale.peek == value) return;
    _locale.value = value;
    changed();
  }

  Locale? get fallbackLocale => _fallbackLocale.value;
  set fallbackLocale(Locale? value) {
    if (_fallbackLocale.peek == value) return;
    _fallbackLocale.value = value;
    changed();
  }

  /// Forgets the cached lookup order and tells `.tr` readers.
  void changed() {
    _reportedMissing.clear();
    version.value = version.peek + 1;
  }

  /// Clears the dictionaries and both locales. For tests (`Brook.reset()`).
  void reset() {
    translations.clear();
    fixedDirection = null;
    directionFor = null;
    onMissing = null;
    _locale.value = null;
    _fallbackLocale.value = null;
    changed();
  }
}

extension LocalesIntl on BrookInterface {
  static BrookLocales get _host => BrookLocales.instance;

  /// The language `.tr` translates into. Reactive: an `Obx` that reads it
  /// rebuilds when it changes.
  Locale? get locale => _host.locale;

  /// Where `.tr` looks when the locale's dictionaries don't have a key (also
  /// when no locale is set). Reactive.
  Locale? get fallbackLocale => _host.fallbackLocale;

  /// The app's text direction: what it passed as `BrookApp(textDirection:)`,
  /// else its `directionFor(locale)`, else left-to-right. The language never
  /// sets it by itself (Persian text is often left-to-right). Reactive on
  /// the locale; the root `Directionality` of a `BrookApp` shows it.
  TextDirection get textDirection => _host.textDirection;

  /// Sets the app's direction rule (see [textDirection]). `BrookApp` calls
  /// it from its `textDirection:` / `directionFor:`; an app built some other
  /// way may call it itself.
  void setTextDirectionRule({
    TextDirection? fixed,
    TextDirection Function(Locale locale)? directionFor,
  }) {
    _host
      ..fixedDirection = fixed
      ..directionFor = directionFor;
  }

  /// Called when `.tr` (or `trParams`, `trCount`…) finds a key in no
  /// dictionary, once per key until the locale or the dictionaries change,
  /// with the key and the current locale. Runs during a build: log or
  /// collect, don't change state. `BrookApp(onMissingTranslation:)` sets it.
  ///
  /// An app whose keys are the text of one language (Persian text as
  /// the key) can ignore that locale:
  /// `(key, locale) { if (locale?.languageCode != 'persian') log(key); }`.
  void Function(String key, Locale? locale)? get onMissingTranslation =>
      _host.onMissing;
  set onMissingTranslation(
    void Function(String key, Locale? locale)? callback,
  ) => _host.onMissing = callback;

  /// Setting it updates every `Obx` that shows `.tr` text. Widgets that read
  /// `.tr` outside an `Obx` need a rebuild; `Brook.updateLocale` does that.
  set locale(Locale? newLocale) => _host.locale = newLocale;

  set fallbackLocale(Locale? newLocale) => _host.fallbackLocale = newLocale;

  /// The loaded dictionaries, by key ("lang_COUNTRY", "lang", "en-US"...),
  /// stored as they were added. After changing this map directly, call
  /// [notifyTranslationsChanged].
  Map<String, Map<String, String>> get translations => _host.translations;

  /// Incremented on every locale or translation change. Reading it inside an
  /// `Obx` subscribes to language changes (`.tr` already does this).
  RxInt get translationVersion => _host.version;

  /// Call after changing [translations] directly.
  void notifyTranslationsChanged() => _host.changed();

  /// Adds dictionaries, replacing any existing dictionary with the same key.
  ///
  /// Each map is kept as given, not copied: a custom `Map` (one that answers
  /// keys it doesn't list, for templates) goes on working, since `.tr` only
  /// calls its `[]`. Brook never writes into it.
  void addTranslations(Map<String, Map<String, String>> tr) {
    translations.addAll(tr);
    _host.changed();
  }

  void clearTranslations() {
    translations.clear();
    _host.changed();
  }

  /// Merges [tr] into the existing dictionaries, key by key. Works when the
  /// existing or the new maps are `const`: the result is a new plain map
  /// (so appending to a custom `Map` turns it into a plain one).
  void appendTranslations(Map<String, Map<String, String>> tr) {
    tr.forEach((key, map) {
      final existing = translations[key];
      translations[key] = existing == null
          ? Map.of(map)
          : ({...existing, ...map});
    });
    _host.changed();
  }

  /// Clears the dictionaries, the locale, the fallback locale, the
  /// direction rule and [onMissingTranslation].
  /// `Brook.reset()` calls it; for tests.
  void resetLocales() => _host.reset();
}

/// Language codes usually written right-to-left. Data for an app's own
/// `BrookApp(directionFor:)`; Brook never applies it by itself.
const List<String> rtlLanguages = <String>[
  'ar', // Arabic
  'fa', // Farsi
  'he', // Hebrew
  'ps', // Pashto
  'ur', // Urdu
  'ckb', // Sorani Kurdish
  'dv', // Divehi
  'sd', // Sindhi
  'ug', // Uyghur
  'yi', // Yiddish
];

abstract class Translations {
  Map<String, Map<String, String>> get keys;
}
