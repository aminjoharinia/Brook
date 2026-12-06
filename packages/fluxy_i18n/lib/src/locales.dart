import 'package:fluxy_state/locales.dart';

import 'lookup.dart';
import 'plural.dart';

List<ChainEntry>? _chain;
int _chainVersion = -1;

/// The lookups `.tr` makes in the app's language state.
extension LocaleLookup on FluxyLocales {
  /// The dictionaries `.tr` looks in, in order (see [buildChain]). Built on
  /// first use after a change (any change bumps [FluxyLocales.version]).
  List<ChainEntry> get chain {
    final v = version.peek;
    if (_chainVersion != v || _chain == null) {
      _chain = buildChain(translations, peekLocale, peekFallbackLocale);
      _chainVersion = v;
    }
    return _chain!;
  }

  /// The translation of [key], or null when no dictionary has it.
  /// Subscribes the running `Obx` / `Computed`, if any.
  String? lookup(String key) {
    version.value;
    for (final entry in chain) {
      final value = entry.dict[key];
      if (value != null) return value;
    }
    return null;
  }

  /// The plural form of [key] for [count]: in each dictionary of the chain,
  /// `key.zero` when [count] is 0 (any language), then `key.<category>` by
  /// that dictionary's language rules, then `key.other`. Null when no
  /// dictionary has a form.
  String? lookupPlural(String key, num count) {
    version.value;
    for (final entry in chain) {
      final dict = entry.dict;
      String? value;
      if (count == 0) value = dict['$key.zero'];
      value ??= dict['$key.${pluralCategory(entry.key, count).name}'];
      value ??= dict['$key.other'];
      if (value != null) return value;
    }
    return null;
  }

  /// The plural category of [count] in the language [key] is translated
  /// into: the first dictionary that has [key], else the locale (or the
  /// fallback locale), else English rules.
  PluralCategory categoryFor(String key, num count) {
    version.value;
    for (final entry in chain) {
      if (entry.dict[key] != null) return pluralCategory(entry.key, count);
    }
    final l = peekLocale ?? peekFallbackLocale;
    return pluralCategory(l?.toLanguageTag() ?? 'en', count);
  }
}
