// What apps moved from GetX rely on, and the bugs
// B1-B12 (the ones that need no widgets live here; the rest are in
// brook_nav/test/internationalization/characterization_test.dart).
// The bug tests were skipped until their phase fixed them.
import 'dart:collection';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_i18n/brook_i18n.dart';
import 'package:brook_state/brook_state.dart';

const _persian = Locale('persian', 'US');
const _english = Locale('en', 'US');

/// Persian text is the key; the English dictionary is a
/// `MapBase` that also answers lines built from a template (`'مانده: {0}'`).
class _TemplateDictionary extends MapBase<String, String> {
  final Map<String, String> _exact = const {'مانده': 'Balance'};

  @override
  String? operator [](Object? key) {
    if (key is! String) return null;
    final exact = _exact[key];
    if (exact != null) return exact;
    if (key.startsWith('مانده: ')) {
      return 'Balance: ${key.substring('مانده: '.length)}';
    }
    return null;
  }

  @override
  void operator []=(String key, String value) =>
      throw UnsupportedError('read-only');
  @override
  void clear() => throw UnsupportedError('read-only');
  @override
  Iterable<String> get keys => _exact.keys;
  @override
  String? remove(Object? key) => throw UnsupportedError('read-only');
}

void main() {
  setUp(() {
    Brook.clearTranslations();
    Brook.locale = null;
    Brook.fallbackLocale = null;
  });

  group('what the apps rely on', () {
    test('persian_US and en_US, persian_US as fallback', () {
      Brook.addTranslations(const {
        'en_US': {'save': 'Save', 'only_en': 'English only'},
        'persian_US': {'save': 'ذخیره', 'only_fa': 'فقط فارسی'},
      });
      Brook.fallbackLocale = _persian;
      Brook.locale = _english;
      expect('save'.tr, 'Save');
      expect('only_fa'.tr, 'فقط فارسی'); // from the fallback
      Brook.locale = _persian;
      expect('save'.tr, 'ذخیره');
      expect('only_en'.tr, 'only_en'); // not in persian: the key
    });

    test('Persian text as the key comes back unchanged in Persian', () {
      Brook.addTranslations(const {
        'en_US': {'مانده': 'Balance'},
        'persian_US': {'legacy': 'قدیمی'},
      });
      Brook.fallbackLocale = _persian;
      Brook.locale = _persian;
      expect('مانده'.tr, 'مانده');
      expect('legacy'.tr, 'قدیمی');
      Brook.locale = _english;
      expect('مانده'.tr, 'Balance');
    });

    test('@name placeholders, values inserted as given', () {
      Brook.addTranslations(const {
        'en_US': {'grace': '@days days left', 'until': 'Valid until @date'},
        'persian_US': {'grace': '@days روز مانده'},
      });
      Brook.locale = _persian;
      expect('grace'.trParams({'days': '۳'}), '۳ روز مانده');
      Brook.locale = _english;
      expect(
        'until'.trParams({'date': '2026/11/19'}),
        'Valid until 2026/11/19',
      );
    });

    test('dictionaries and locale set in main() before any app', () {
      Brook.addTranslations(const {
        'en_US': {'mm': 'mm'},
        'persian_US': {'mm': 'میلی‌متر'},
      });
      Brook.fallbackLocale = _persian;
      Brook.locale = _persian;
      expect('mm'.tr, 'میلی‌متر');
    });

    test('a key missing everywhere comes back as the key', () {
      Brook.addTranslations(const {
        'en_US': {'a': 'A'},
      });
      Brook.locale = _english;
      expect('not there'.tr, 'not there');
    });
  });

  group('bugs (fixed in phases 1-2)', () {
    test('B1: a custom Map dictionary is kept, not copied', () {
      Brook.addTranslations({'en_US': _TemplateDictionary()});
      Brook.locale = _english;
      expect('مانده'.tr, 'Balance');
      expect('مانده: ۱۲۰'.tr, 'Balance: ۱۲۰');
    });

    test('B2: no locale, a fallback locale: the fallback is used', () {
      Brook.addTranslations(const {
        'fa_IR': {'k': 'FA'},
      });
      Brook.fallbackLocale = const Locale('fa', 'IR');
      expect('k'.tr, 'FA');
    });

    test('B4: the script code picks the dictionary', () {
      Brook.addTranslations(const {
        'zh_Hant': {'k': 'Traditional'},
        'zh_Hans': {'k': 'Simplified'},
      });
      Brook.locale = const Locale.fromSubtags(
        languageCode: 'zh',
        scriptCode: 'Hant',
        countryCode: 'TW',
      );
      expect('k'.tr, 'Traditional');
    });

    test('B5: a bare language wins over a sibling country, in any order', () {
      Brook.addTranslations(const {
        'pt': {'k': 'bare'},
      });
      Brook.addTranslations(const {
        'pt_PT': {'k': 'Portugal'},
      });
      Brook.locale = const Locale('pt', 'BR');
      expect('k'.tr, 'bare');
    });

    test('B6: a BCP 47 key (en-US) is the same as en_US', () {
      Brook.addTranslations(const {
        'en-US': {'k': 'EN'},
      });
      Brook.locale = _english;
      expect('k'.tr, 'EN');
    });

    test('B7: trArgs does not scan inserted values again', () {
      Brook.addTranslations(const {
        'en_US': {'k': '%s and %s'},
      });
      Brook.locale = _english;
      expect('k'.trArgs(['50%s', 'B']), '50%s and B');
    });

    test('B8: trPlural without a plural key does not throw', () {
      Brook.addTranslations(const {
        'en_US': {'k': 'one item'},
      });
      Brook.locale = _english;
      expect('k'.trPlural(null, 2), 'one item');
      expect('k'.trPluralParams(null, 2), 'one item');
    });

    testWidgets('B9: an Obx that reads Brook.locale rebuilds', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Obx(() => Text('${Brook.locale}')),
        ),
      );
      Brook.locale = const Locale('de');
      await tester.pump();
      expect(find.text('de'), findsOneWidget);
    });
  });
}
