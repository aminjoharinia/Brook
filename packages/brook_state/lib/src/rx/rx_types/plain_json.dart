/// Whether JSON can hold [value] as it is, so an Rx's `toJson()` returns it
/// rather than calling a `toJson()` it does not have. (The items of a list
/// or map are the encoder's to convert.)
bool isPlainJson(Object? value) =>
    value == null ||
    value is num ||
    value is String ||
    value is bool ||
    value is List ||
    value is Map;
