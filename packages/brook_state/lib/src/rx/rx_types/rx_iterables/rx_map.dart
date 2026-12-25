part of '../rx_types.dart';

class RxMap<K, V> extends BrookListenable<Map<K, V>>
    with MapMixin<K, V>, RxObjectMixin<Map<K, V>> {
  RxMap([Map<K, V>? initial]) : super(initial ?? <K, V>{});

  factory RxMap.from(Map<K, V> other) {
    return RxMap(Map.from(other));
  }

  /// Creates a [LinkedHashMap] with the same keys and values as [other].
  factory RxMap.of(Map<K, V> other) {
    return RxMap(Map.of(other));
  }

  ///Creates an unmodifiable hash based map containing the entries of [other].
  factory RxMap.unmodifiable(Map<dynamic, dynamic> other) {
    return RxMap(Map.unmodifiable(other));
  }

  /// Creates an identity map with the default implementation, [LinkedHashMap].
  factory RxMap.identity() {
    return RxMap(Map.identity());
  }

  /// A shallow copy: this map is edited in place.
  @override
  @protected
  Map<K, V> copyValue(Map<K, V> value) => Map<K, V>.of(value);

  @override
  V? operator [](Object? key) {
    return value[key];
  }

  /// Notifies only when [value] is new for [key]: storing back the value
  /// already there (edited in place) changes nothing, and debug builds log
  /// a warning. Store a new value (`patch`, `setIn`).
  @override
  void operator []=(K key, V value) {
    final map = peek;
    if (map.containsKey(key) && identical(map[key], value)) {
      _debugSameObject('map[$key] =', value);
      return;
    }
    map[key] = value;
    notifyChange();
  }

  /// Runs [edit] on the backing map and notifies if it added or removed
  /// anything, also when [edit] throws part-way. Only for edits that cannot
  /// change it at the same length.
  void _resize(void Function(Map<K, V> map) edit) {
    final map = peek;
    final before = map.length;
    try {
      edit(map);
    } finally {
      if (map.length != before) notifyChange();
    }
  }

  @override
  void clear() {
    _resize((map) => map.clear());
  }

  // The methods below would otherwise come from MapMixin, which calls `[]=`
  // once per key and so notifies once per key. Each one here notifies once.

  @override
  void addAll(Map<K, V> other) {
    if (other.isEmpty) return;
    peek.addAll(
      identical(other, this) || identical(other, peek) ? Map.of(other) : other,
    );
    notifyChange();
  }

  @override
  void addEntries(Iterable<MapEntry<K, V>> newEntries) {
    final entries = newEntries.toList(growable: false);
    if (entries.isEmpty) return;
    peek.addEntries(entries);
    notifyChange();
  }

  @override
  V update(K key, V Function(V value) update, {V Function()? ifAbsent}) {
    final result = peek.update(key, update, ifAbsent: ifAbsent);
    notifyChange();
    return result;
  }

  @override
  void updateAll(V Function(K key, V value) update) {
    if (peek.isEmpty) return;
    peek.updateAll(update);
    notifyChange();
  }

  @override
  void removeWhere(bool Function(K key, V value) test) {
    _resize((map) => map.removeWhere(test));
  }

  @override
  V putIfAbsent(K key, V Function() ifAbsent) {
    if (peek.containsKey(key)) return peek[key] as V;
    final result = peek[key] = ifAbsent();
    notifyChange();
    return result;
  }

  @override
  Iterable<K> get keys => value.keys;

  // Reads below would otherwise come from MapMixin, which looks every key
  // up through `this[key]`: one tracked read per entry inside an Obx or a
  // Computed. Each one here reads the map once.

  @override
  Iterable<V> get values => value.values;

  @override
  Iterable<MapEntry<K, V>> get entries => value.entries;

  @override
  int get length => value.length;

  @override
  bool get isEmpty => value.isEmpty;

  @override
  bool get isNotEmpty => value.isNotEmpty;

  @override
  bool containsKey(Object? key) => value.containsKey(key);

  @override
  bool containsValue(Object? value) => this.value.containsValue(value);

  @override
  void forEach(void Function(K key, V value) action) => value.forEach(action);

  @override
  Map<K2, V2> map<K2, V2>(
    MapEntry<K2, V2> Function(K key, V value) transform,
  ) => value.map(transform);

  @override
  V? remove(Object? key) {
    V? removed;
    _resize((map) => removed = map.remove(key));
    return removed;
  }
}

extension MapExtension<K, V> on Map<K, V> {
  RxMap<K, V> get obs {
    return RxMap<K, V>(this);
  }

  void addIf(dynamic condition, K key, V value) {
    if (condition is Condition) condition = condition();
    if (condition is bool && condition) {
      this[key] = value;
    }
  }

  void addAllIf(dynamic condition, Map<K, V> values) {
    if (condition is Condition) condition = condition();
    if (condition is bool && condition) addAll(values);
  }

  void assign(K key, V val) {
    if (this is RxMap) {
      (this as RxMap<K, V>).peek.clear();
      this[key] = val;
    } else {
      clear();
      this[key] = val;
    }
  }

  void assignAll(Map<K, V> val) {
    if (val is RxMap && this is RxMap) {
      if (identical((val as RxMap).peek, (this as RxMap).peek)) return;
    }
    if (this is RxMap) {
      final map = (this as RxMap<K, V>);
      if (identical(map.peek, val)) return;
      if (map.peek.isEmpty && val.isEmpty) return;
      // A copy: editing this map must not change the one it was given.
      map.value = Map<K, V>.of(val);
    } else {
      if (this == val) return;
      clear();
      addAll(val);
    }
  }
}
