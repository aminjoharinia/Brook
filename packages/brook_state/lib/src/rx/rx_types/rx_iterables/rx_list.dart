part of '../rx_types.dart';

/// Create a list similar to `List<T>`
class RxList<E> extends BrookListenable<List<E>>
    with ListMixin<E>, RxObjectMixin<List<E>> {
  /// Growable empty list. Do not default to `const []` — that is an
  /// unmodifiable `List<Never>` and `addAll` then throws at runtime.
  RxList([List<E>? initial]) : super(initial ?? <E>[]);

  factory RxList.filled(int length, E fill, {bool growable = false}) {
    return RxList(List.filled(length, fill, growable: growable));
  }

  factory RxList.empty({bool growable = false}) {
    return RxList(List.empty(growable: growable));
  }

  /// Creates a list containing all [elements].
  factory RxList.from(Iterable elements, {bool growable = true}) {
    return RxList(List.from(elements, growable: growable));
  }

  /// Creates a list from [elements].
  factory RxList.of(Iterable<E> elements, {bool growable = true}) {
    return RxList(List.of(elements, growable: growable));
  }

  /// Generates a list of values.
  factory RxList.generate(
    int length,
    E Function(int index) generator, {
    bool growable = true,
  }) {
    return RxList(List.generate(length, generator, growable: growable));
  }

  /// Creates an unmodifiable list containing all [elements].
  factory RxList.unmodifiable(Iterable elements) {
    return RxList(List.unmodifiable(elements));
  }

  /// A shallow copy: this list is edited in place.
  @override
  @protected
  List<E> copyValue(List<E> value) => value.toList();

  @override
  Iterator<E> get iterator => value.iterator;

  /// Notifies only when [val] is a new object for that place: storing back
  /// the item already there (edited in place) changes nothing, and debug
  /// builds log a warning. Replace an item with a new one (`copyWith`,
  /// `patch`).
  @override
  void operator []=(int index, E val) {
    final list = peek;
    if (identical(list[index], val)) {
      _debugSameObject('list[$index] =', val);
      return;
    }
    list[index] = val;
    notifyChange();
  }

  /// Special override to push() element(s) in a reactive way
  /// inside the List,
  @override
  RxList<E> operator +(Iterable<E> val) {
    addAll(val);
    return this;
  }

  @override
  E operator [](int index) {
    return value[index];
  }

  /// Runs [edit] on the backing list and notifies if it added or removed
  /// anything, also when [edit] throws part-way. Only for edits that cannot
  /// change it at the same length.
  void _resize(void Function(List<E> list) edit) {
    final list = peek;
    final before = list.length;
    try {
      edit(list);
    } finally {
      if (list.length != before) notifyChange();
    }
  }

  @override
  void add(E element) {
    peek.add(element);
    notifyChange();
  }

  /// A copy when [iterable] is this list (or its backing list), so
  /// `list.addAll(list)` doesn't modify the list while iterating it.
  Iterable<E> _snapshot(Iterable<E> iterable) =>
      identical(iterable, this) || identical(iterable, peek)
      ? iterable.toList(growable: false)
      : iterable;

  @override
  void addAll(Iterable<E> iterable) {
    _resize((list) => list.addAll(_snapshot(iterable)));
  }

  @override
  bool remove(Object? element) {
    final removed = peek.remove(element);
    if (removed) notifyChange();
    return removed;
  }

  @override
  void removeWhere(bool Function(E element) test) {
    _resize((list) => list.removeWhere(test));
  }

  @override
  void retainWhere(bool Function(E element) test) {
    _resize((list) => list.retainWhere(test));
  }

  // The methods below would otherwise come from ListMixin, which works
  // through `[]=` and `length=` and so notifies several times per call.
  // Each one here changes the backing list directly and notifies once.

  @override
  void insert(int index, E element) {
    peek.insert(index, element);
    notifyChange();
  }

  @override
  E removeAt(int index) {
    final removed = peek.removeAt(index);
    notifyChange();
    return removed;
  }

  @override
  E removeLast() {
    final removed = peek.removeLast();
    notifyChange();
    return removed;
  }

  @override
  void removeRange(int start, int end) {
    _resize((list) => list.removeRange(start, end));
  }

  @override
  void setAll(int index, Iterable<E> iterable) {
    try {
      peek.setAll(index, _snapshot(iterable));
    } finally {
      notifyChange(); // it may have thrown part-way
    }
  }

  @override
  void setRange(int start, int end, Iterable<E> iterable, [int skipCount = 0]) {
    peek.setRange(start, end, _snapshot(iterable), skipCount);
    notifyChange();
  }

  @override
  void replaceRange(int start, int end, Iterable<E> newContents) {
    final contents = newContents.toList(growable: false);
    peek.replaceRange(start, end, contents);
    if (start != end || contents.isNotEmpty) notifyChange();
  }

  @override
  void fillRange(int start, int end, [E? fill]) {
    peek.fillRange(start, end, fill);
    notifyChange();
  }

  @override
  void clear() {
    _resize((list) => list.clear());
  }

  @override
  void shuffle([Random? random]) {
    peek.shuffle(random);
    notifyChange();
  }

  @override
  int get length => value.length;

  @override
  set length(int newLength) {
    _resize((list) => list.length = newLength);
  }

  @override
  void insertAll(int index, Iterable<E> iterable) {
    _resize((list) => list.insertAll(index, _snapshot(iterable)));
  }

  @override
  Iterable<E> get reversed => value.reversed;

  @override
  Iterable<E> where(bool Function(E) test) {
    return value.where(test);
  }

  @override
  Iterable<T> whereType<T>() {
    return value.whereType<T>();
  }

  // Reads below would otherwise come from ListMixin, which reads `length`
  // and `this[i]` for every item: two tracked reads per item inside an
  // Obx or a Computed. Each one here reads the list once. (`cast` is left
  // to ListMixin: writes through it must notify.)

  @override
  bool get isEmpty => value.isEmpty;

  @override
  bool get isNotEmpty => value.isNotEmpty;

  @override
  E get first => value.first;

  @override
  E get last => value.last;

  @override
  E get single => value.single;

  @override
  E elementAt(int index) => value.elementAt(index);

  @override
  void forEach(void Function(E element) action) => value.forEach(action);

  @override
  bool any(bool Function(E element) test) => value.any(test);

  @override
  bool every(bool Function(E element) test) => value.every(test);

  @override
  bool contains(Object? element) => value.contains(element);

  @override
  int indexOf(Object? element, [int start = 0]) =>
      element is E ? value.indexOf(element, start) : -1;

  @override
  int lastIndexOf(Object? element, [int? start]) =>
      element is E ? value.lastIndexOf(element, start) : -1;

  @override
  int indexWhere(bool Function(E element) test, [int start = 0]) =>
      value.indexWhere(test, start);

  @override
  int lastIndexWhere(bool Function(E element) test, [int? start]) =>
      value.lastIndexWhere(test, start);

  @override
  E firstWhere(bool Function(E element) test, {E Function()? orElse}) =>
      value.firstWhere(test, orElse: orElse);

  @override
  E lastWhere(bool Function(E element) test, {E Function()? orElse}) =>
      value.lastWhere(test, orElse: orElse);

  @override
  E singleWhere(bool Function(E element) test, {E Function()? orElse}) =>
      value.singleWhere(test, orElse: orElse);

  @override
  T fold<T>(T initialValue, T Function(T previousValue, E element) combine) =>
      value.fold(initialValue, combine);

  @override
  E reduce(E Function(E value, E element) combine) => value.reduce(combine);

  @override
  String join([String separator = '']) => value.join(separator);

  @override
  Iterable<T> map<T>(T Function(E e) f) => value.map(f);

  @override
  Iterable<T> expand<T>(Iterable<T> Function(E element) f) => value.expand(f);

  @override
  Iterable<E> skip(int count) => value.skip(count);

  @override
  Iterable<E> skipWhile(bool Function(E element) test) => value.skipWhile(test);

  @override
  Iterable<E> take(int count) => value.take(count);

  @override
  Iterable<E> takeWhile(bool Function(E element) test) => value.takeWhile(test);

  @override
  Iterable<E> getRange(int start, int end) => value.getRange(start, end);

  @override
  List<E> sublist(int start, [int? end]) => value.sublist(start, end);

  @override
  List<E> toList({bool growable = true}) => value.toList(growable: growable);

  @override
  Set<E> toSet() => value.toSet();

  @override
  void sort([int Function(E a, E b)? compare]) {
    peek.sort(compare);
    notifyChange();
  }
}

extension ListExtension<E> on List<E> {
  RxList<E> get obs => RxList<E>(this);

  /// Add [item] to [List<E>] only if [item] is not null.
  void addNonNull(E item) {
    if (item != null) add(item);
  }

  /// Add [item] to [List<E>] only if [condition] is true.
  void addIf(dynamic condition, E item) {
    if (condition is Condition) condition = condition();
    if (condition is bool && condition) add(item);
  }

  /// Adds [Iterable<E>] to [List<E>] only if [condition] is true.
  void addAllIf(dynamic condition, Iterable<E> items) {
    if (condition is Condition) condition = condition();
    if (condition is bool && condition) addAll(items);
  }

  /// Replaces all existing items of this list with [item]
  void assign(E item) => assignAll([item]);

  /// Replaces all existing items of this list with [items]
  /// For an [RxList] this notifies once.
  void assignAll(Iterable<E> items) {
    final copy = items.toList(growable: false);
    if (this is RxList) {
      final rx = this as RxList<E>;
      if (copy.isEmpty && rx.peek.isEmpty) return;
      rx.peek
        ..clear()
        ..addAll(copy);
      // ignore: invalid_use_of_protected_member
      rx.notifyChange();
      return;
    }
    clear();
    addAll(copy);
  }
}
