part of '../rx_types.dart';

class RxSet<E> extends BrookListenable<Set<E>>
    with SetMixin<E>, RxObjectMixin<Set<E>> {
  RxSet([Set<E>? initial]) : super(initial ?? <E>{});

  /// A shallow copy: this set is edited in place.
  @override
  @protected
  Set<E> copyValue(Set<E> value) => Set<E>.of(value);

  /// Special override to push() element(s) in a reactive way
  /// inside the List,
  RxSet<E> operator +(Set<E> val) {
    addAll(val);
    return this;
  }

  /// Runs [edit] on the backing set and notifies if it added or removed
  /// anything, also when [edit] throws part-way. Only for edits that cannot
  /// change it at the same length.
  void _resize(void Function(Set<E> set) edit) {
    final set = peek;
    final before = set.length;
    try {
      edit(set);
    } finally {
      if (set.length != before) notifyChange();
    }
  }

  @override
  bool add(E value) {
    final hasAdded = peek.add(value);
    if (hasAdded) {
      notifyChange();
    }
    return hasAdded;
  }

  @override
  bool contains(Object? element) {
    return value.contains(element);
  }

  @override
  Iterator<E> get iterator => value.iterator;

  @override
  int get length => value.length;

  @override
  E? lookup(Object? element) {
    return value.lookup(element);
  }

  @override
  bool remove(Object? value) {
    final hasRemoved = peek.remove(value);
    if (hasRemoved) {
      notifyChange();
    }
    return hasRemoved;
  }

  @override
  Set<E> toSet() {
    return value.toSet();
  }

  @override
  void addAll(Iterable<E> elements) {
    final items = identical(elements, this) || identical(elements, peek)
        ? elements.toList(growable: false)
        : elements;
    _resize((set) => set.addAll(items));
  }

  @override
  void clear() {
    _resize((set) => set.clear());
  }

  @override
  void removeAll(Iterable<Object?> elements) {
    _resize((set) => set.removeAll(elements.toList(growable: false)));
  }

  @override
  void retainAll(Iterable<Object?> elements) {
    _resize((set) => set.retainAll(elements.toList(growable: false)));
  }

  @override
  void removeWhere(bool Function(E) test) {
    _resize((set) => set.removeWhere(test));
  }

  @override
  void retainWhere(bool Function(E) test) {
    _resize((set) => set.retainWhere(test));
  }
}

extension SetExtension<E> on Set<E> {
  RxSet<E> get obs {
    return RxSet<E>(<E>{})..addAll(this);
  }

  // /// Add [item] to [List<E>] only if [item] is not null.
  // void addNonNull(E item) {
  //   if (item != null) add(item);
  // }

  // /// Add [Iterable<E>] to [List<E>] only if [Iterable<E>] is not null.
  // void addAllNonNull(Iterable<E> item) {
  //   if (item != null) addAll(item);
  // }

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
  /// For an [RxSet] this notifies once.
  void assign(E item) => assignAll([item]);

  /// Replaces all existing items of this set with [items].
  /// For an [RxSet] this notifies once.
  void assignAll(Iterable<E> items) {
    final next = items.toSet();
    if (this is RxSet<E>) {
      final rx = this as RxSet<E>;
      if (next.isEmpty && rx.peek.isEmpty) return;
      rx.peek
        ..clear()
        ..addAll(next);
      // ignore: invalid_use_of_protected_member
      rx.notifyChange();
      return;
    }
    clear();
    addAll(next);
  }
}
