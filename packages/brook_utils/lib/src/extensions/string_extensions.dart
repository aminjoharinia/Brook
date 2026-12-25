/// Checks and conversions on strings.
///
/// The patterns are compiled once, on first use.
library;

final _url = RegExp(
  r"^((((H|h)(T|t)|(F|f))(T|t)(P|p)((S|s)?))\://)?(www.|[a-zA-Z0-9].)[a-zA-Z0-9\-\.]+\.[a-zA-Z]{2,7}(\:[0-9]{1,5})*(/($|[a-zA-Z0-9\.\,\;\?\'\\\+&amp;%\$#\=~_\-]+))*$",
);
final _email = RegExp(
  r'^(([^<>()[\]\\.,;:\s@\"]+(\.[^<>()[\]\\.,;:\s@\"]+)*)|(\".+\"))@((\[[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\])|(([a-zA-Z\-0-9]+\.)+[a-zA-Z]{2,}))$',
);
final _md5 = RegExp(r'^[a-f0-9]{32}$');
final _sha1 = RegExp(
  r'^(([A-Fa-f0-9]{2}\:){19}[A-Fa-f0-9]{2}|[A-Fa-f0-9]{40})$',
);
final _sha256 = RegExp(
  r'^(([A-Fa-f0-9]{2}\:){31}[A-Fa-f0-9]{2}|[A-Fa-f0-9]{64})$',
);
final _binary = RegExp(r'^[0-1]+$');
final _ipv4 = RegExp(r'^(?:(?:^|\.)(?:2(?:5[0-5]|[0-4]\d)|1?\d?\d)){4}$');
final _ipv6 = RegExp(
  r'^((([0-9A-Fa-f]{1,4}:){7}[0-9A-Fa-f]{1,4})|(([0-9A-Fa-f]{1,4}:){6}:[0-9A-Fa-f]{1,4})|(([0-9A-Fa-f]{1,4}:){5}:([0-9A-Fa-f]{1,4}:)?[0-9A-Fa-f]{1,4})|(([0-9A-Fa-f]{1,4}:){4}:([0-9A-Fa-f]{1,4}:){0,2}[0-9A-Fa-f]{1,4})|(([0-9A-Fa-f]{1,4}:){3}:([0-9A-Fa-f]{1,4}:){0,3}[0-9A-Fa-f]{1,4})|(([0-9A-Fa-f]{1,4}:){2}:([0-9A-Fa-f]{1,4}:){0,4}[0-9A-Fa-f]{1,4})|(([0-9A-Fa-f]{1,4}:){6}((\b((25[0-5])|(1\d{2})|(2[0-4]\d)|(\d{1,2}))\b)\.){3}(\b((25[0-5])|(1\d{2})|(2[0-4]\d)|(\d{1,2}))\b))|(([0-9A-Fa-f]{1,4}:){0,5}:((\b((25[0-5])|(1\d{2})|(2[0-4]\d)|(\d{1,2}))\b)\.){3}(\b((25[0-5])|(1\d{2})|(2[0-4]\d)|(\d{1,2}))\b))|(::([0-9A-Fa-f]{1,4}:){0,5}((\b((25[0-5])|(1\d{2})|(2[0-4]\d)|(\d{1,2}))\b)\.){3}(\b((25[0-5])|(1\d{2})|(2[0-4]\d)|(\d{1,2}))\b))|([0-9A-Fa-f]{1,4}::([0-9A-Fa-f]{1,4}:){0,5}[0-9A-Fa-f]{1,4})|(::([0-9A-Fa-f]{1,4}:){0,6}[0-9A-Fa-f]{1,4})|(([0-9A-Fa-f]{1,4}:){1,7}:))$',
);
final _hex = RegExp(r'^#?([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$');
final _digits = RegExp(r'^\d+$');
final _isoDateTime = RegExp(
  r'^(\d{4})-(\d{2})-(\d{2})'
  r'(?:[T ](\d{2}):(\d{2})(?::(\d{2})(?:[.,]\d+)?)?(?:Z|[+-]\d{2}(?::?\d{2})?)?)?$',
);
final _letters = RegExp(r'^[a-zA-Z]+$');
final _phone = RegExp(r'^[+]*[(]{0,1}[0-9]{1,4}[)]{0,1}[-\s\./0-9]*$');
final _camelSeparators = RegExp(r'[!@#<>?":`~;[\]\\|=+)(*&^%-\s_]+');
final _upperAlpha = RegExp(r'[A-Z]');
const _symbols = {' ', '.', '/', '_', '\\', '-'};

extension BrookStringUtils on String {
  /// An int or a double (`num.tryParse`).
  bool get isNum => num.tryParse(this) != null;

  /// Only digits, no sign or decimal point.
  bool get isNumericOnly => _digits.hasMatch(this);

  /// The digits in this string: `'OTP 123 45'.numericOnly()` is `'12345'`;
  /// with [firstWordOnly], the digits up to the first space after a digit
  /// (`'123'`).
  String numericOnly({bool firstWordOnly = false}) {
    final out = StringBuffer();
    for (var i = 0; i < length; i++) {
      final c = this[i];
      if (_digits.hasMatch(c)) out.write(c);
      if (firstWordOnly && out.isNotEmpty && c == ' ') break;
    }
    return out.toString();
  }

  /// Only ASCII letters.
  bool get isAlphabetOnly => _letters.hasMatch(this);

  /// `'true'` or `'false'`.
  bool get isBool => this == 'true' || this == 'false';

  bool get isURL => _url.hasMatch(this);

  bool get isEmail => _email.hasMatch(this);

  /// 9 to 16 characters of digits, with an optional `+`, area code in
  /// parentheses and `-` / space / `.` / `/` separators.
  bool get isPhoneNumber =>
      length >= 9 && length <= 16 && _phone.hasMatch(this);

  /// An ISO 8601 date or date-time with real values: `2024-01-31`,
  /// `2024-01-31T10:00:00Z`, `2024-01-31 10:00:00.000+03:30`.
  /// `2024-13-45` is not one (`DateTime.parse` would roll it over).
  bool get isDateTime {
    final m = _isoDateTime.firstMatch(this);
    if (m == null) return false;
    int part(int i) => int.parse(m.group(i) ?? '0');
    final year = part(1), month = part(2), day = part(3);
    final date = DateTime.utc(year, month, day);
    return date.month == month &&
        date.day == day &&
        part(4) < 24 &&
        part(5) < 60 &&
        part(6) < 60;
  }

  bool get isMD5 => _md5.hasMatch(this);

  bool get isSHA1 => _sha1.hasMatch(this);

  bool get isSHA256 => _sha256.hasMatch(this);

  bool get isBinary => _binary.hasMatch(this);

  bool get isIPv4 => _ipv4.hasMatch(this);

  bool get isIPv6 => _ipv6.hasMatch(this);

  /// A hex color: `#fff`, `ffffff`.
  bool get isHexadecimal => _hex.hasMatch(this);

  /// Whether [b] is in this string, ignoring case.
  bool isCaseInsensitiveContains(String b) =>
      toLowerCase().contains(b.toLowerCase());

  /// Whether either string contains the other, ignoring case.
  bool isCaseInsensitiveContainsAny(String b) {
    final lowA = toLowerCase();
    final lowB = b.toLowerCase();
    return lowA.contains(lowB) || lowB.contains(lowA);
  }

  /// Each space-separated word with [capitalizeFirst]: `'your name'` is
  /// `'Your Name'`.
  String get capitalize => trim().isEmpty
      ? this
      : split(' ').map((w) => w.capitalizeFirst).join(' ');

  /// The first letter upper case, the rest lower case: `'your NAME'` is
  /// `'Your name'`.
  String get capitalizeFirst => trim().isEmpty
      ? this
      : this[0].toUpperCase() + substring(1).toLowerCase();

  /// Without spaces: `'your name'` is `'yourname'`.
  String get removeAllWhitespace => replaceAll(' ', '');

  /// `'your name'` is `'yourName'`; null when blank, empty when there are
  /// only separators (`'!!!'`).
  String? get camelCase {
    if (trim().isEmpty) return null;
    final words = split(_camelSeparators).where((w) => w.isNotEmpty);
    final joined = words
        .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
        .join();
    if (joined.isEmpty) return joined;
    return joined[0].toLowerCase() + joined.substring(1);
  }

  /// `'yourName'` is `'your_name'`; null when blank.
  String? get snakeCase => _cased('_');

  /// `'yourName'` is `'your-name'`; null when blank.
  String? get paramCase => _cased('-');

  String? _cased(String separator) => trim().isEmpty
      ? null
      : _groupIntoWords(this).map((w) => w.toLowerCase()).join(separator);

  /// Every word's first letter upper case, the rest lower case, extra spaces
  /// removed: `'brook  will make it'` is `'Brook Will Make It'`.
  String capitalizeAllWordsFirstLetter() {
    final words = toLowerCase().trim().split(' ').where((w) => w.isNotEmpty);
    return words
        .map(
          (w) => w.startsWith(RegExp(r'[\n\t\r]'))
              ? w
              : w[0].toUpperCase() + w.substring(1),
        )
        .join(' ');
  }

  /// This path with [segments] appended: `'/a'.createPath([1, 'b'])` is
  /// `'/a/1/b'`.
  String createPath([Iterable? segments]) =>
      segments == null ? this : this + segments.map((e) => '/$e').join();
}

/// Words split at symbols and at upper-case letters (credits to "ReCase").
List<String> _groupIntoWords(String text) {
  final sb = StringBuffer();
  final words = <String>[];
  final isAllCaps = text.toUpperCase() == text;
  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    final nextChar = i + 1 == text.length ? null : text[i + 1];
    if (_symbols.contains(char)) continue;
    sb.write(char);
    final isEndOfWord =
        nextChar == null ||
        (_upperAlpha.hasMatch(nextChar) && !isAllCaps) ||
        _symbols.contains(nextChar);
    if (isEndOfWord) {
      words.add('$sb');
      sb.clear();
    }
  }
  return words;
}
