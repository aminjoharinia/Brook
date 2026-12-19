import 'dart:collection';

import 'package:flutter/widgets.dart';

import '../simple/list_notifier.dart';
import '../simple/reactive_owner.dart';
import '../rx/rx_types/rx_types.dart';
import 'rx_computed.dart';
import 'rx_notifier.dart';

/// Keeps a [TextEditingController] and a value in step, both ways: what the
/// user types is written to the value, and a change of the value made
/// elsewhere (an undo, a reset, data from the server) shows in the field.
///
/// Most fields bind an Rx with [RxTextBindingExt.bindText]; a field of a
/// list row binds with [RxListRowTextBindingExt.bindRowText], which finds
/// the row by its key. [TextBinding] itself takes any [read] / [write]
/// pair:
///
/// ```dart
/// TextBinding<num>(
///   qtyController,
///   read: () => order.value.qty,
///   write: (qty) => order.value = order.peek.copyWith(qty: qty),
///   format: formatAmount, // 1000 → "1,000"
///   parse: parseAmount,   // "1,000" → 1000; throws while not a number
/// );
/// ```
///
/// - [read] is tracked like an `Obx`: a change of any Rx it reads updates
///   the field, when the value it gives is not the one last shown or
///   typed. So a field is not rewritten when something else changed (text
///   the user is still typing, "1,0", stays).
/// - The field is left alone while its text already means the value
///   (`parse(text) == value`), so "1,000" is not rewritten to "1000" while
///   the user types, and the cursor stays where it is. Otherwise the text
///   becomes `format(value)`, with the cursor at its end.
/// - Text that [parse] rejects (it throws) is not written: the value keeps
///   its last good state until the text parses again.
///
/// Made in a controller's `onInit` it is disposed with the controller;
/// elsewhere (a `State`), call [dispose] before disposing the controller.
class TextBinding<T> {
  TextBinding(
    TextEditingController controller, {
    required T Function() read,
    required void Function(T value) write,
    String Function(T value)? format,
    T Function(String text)? parse,
  }) : this._(
         controller,
         read: read,
         write: write,
         format: format,
         parse: parse,
       );

  TextBinding._(
    this.controller, {
    required this.read,
    this._write,
    this._present,
    this._onDispose,
    String Function(T value)? format,
    T Function(String text)? parse,
  }) : assert(
         parse != null || '' is T,
         'TextBinding<$T> needs parse: (text) => ...',
       ),
       _format = format ?? _toText,
       _parse = parse ?? _fromText {
    _effect = Effect(() {
      // A row binding whose row is gone leaves the field as it is; back in
      // the list, the row's value is shown again whatever was typed.
      if (_present != null && !_present()) {
        _hasSynced = false;
        return;
      }
      final value = read();
      Notifier.instance.untrack(() => _show(value));
    });
    controller.addListener(_onText);
    ReactiveOwner.register(dispose);
  }

  final TextEditingController controller;

  /// Gives the value to show; tracked like an `Obx`.
  final T Function() read;

  /// Stores a value the user typed. Null for a field that only shows the
  /// value.
  final void Function(T value)? _write;
  final bool Function()? _present;
  final VoidCallback? _onDispose;
  final String Function(T value) _format;
  final T Function(String text) _parse;
  late final Effect _effect;
  bool _showing = false;
  bool _disposed = false;

  /// The value the field last showed or the user last typed: the field is
  /// only rewritten for another one.
  T? _synced;
  bool _hasSynced = false;

  void _sync(T value) {
    _synced = value;
    _hasSynced = true;
  }

  static String _toText(Object? value) => value?.toString() ?? '';
  static T _fromText<T>(String text) => text as T;

  /// Whether [text] already stands for [value].
  bool _means(String text, T value) {
    if (text == _format(value)) return true;
    try {
      return _parse(text) == value;
    } catch (_) {
      return false;
    }
  }

  void _show(T value) {
    if (_disposed) return;
    if (_hasSynced && _synced == value) return;
    _sync(value);
    if (_means(controller.text, value)) return;
    final text = _format(value);
    _showing = true;
    try {
      controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    } finally {
      _showing = false;
    }
  }

  void _onText() {
    final write = _write;
    if (_showing || _disposed || write == null) return;
    final present = _present;
    if (present != null && !Notifier.instance.untrack(present)) {
      _hasSynced = false; // back in the list, the row's value is shown
      return;
    }
    final T value;
    try {
      value = _parse(controller.text);
    } catch (_) {
      return; // not a value yet ("1,0", "-"): keep the last good one
    }
    _sync(value);
    if (Notifier.instance.untrack(read) == value) return;
    write(value);
  }

  /// Stops keeping them in step. The controller is not disposed.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _effect.dispose();
    controller.removeListener(_onText);
    _onDispose?.call();
  }
}

/// `rx.bindText(controller)`.
extension RxTextBindingExt<T> on BrookListenable<T> {
  /// Binds this Rx to [controller] both ways; see [TextBinding].
  ///
  /// ```dart
  /// late final noteField = TextEditingController();
  /// late final noteBinding = note.bindText(noteField);
  ///
  /// late final price = 0.obs;
  /// late final priceBinding = price.bindText(priceField,
  ///     format: (p) => '$p', parse: int.parse);
  /// ```
  ///
  /// With an `RxHistory` over this Rx, an undo shows in the field.
  TextBinding<T> bindText(
    TextEditingController controller, {
    String Function(T value)? format,
    T Function(String text)? parse,
  }) => TextBinding<T>(
    controller,
    read: () => value,
    write: (v) => value = v,
    format: format,
    parse: parse,
  );
}

/// `rows.bindRowText(controller, key: ..., keyOf: ..., read: ...)`.
extension RxListRowTextBindingExt<R> on RxList<R> {
  /// Binds [controller] to a field of the row whose `keyOf(row) == key`,
  /// wherever that row is now: rows added, removed or moved above it (by
  /// the user or by an undo) do not move the binding to another row, as
  /// `read: () => rows[i].qty` would.
  ///
  /// ```dart
  /// final qtyBinding = lines.bindRowText<String, num>(
  ///   line.qtyField,
  ///   key: line.id,
  ///   keyOf: (l) => l.id,
  ///   read: (l) => l.qty,
  ///   update: (l, qty) => l.copyWith(qty: qty), // stored in its place
  ///   format: formatAmount,
  ///   parse: parseAmount,
  /// );
  /// ```
  ///
  /// - [update] gives the new row for a typed value, and it is stored where
  ///   the row is now. Give [write] instead to store it yourself (to
  ///   recalculate totals too), or neither for a field that only shows the
  ///   row (the field keeps its own `onChanged`).
  /// - The field changes only when this row's value does: an edit of
  ///   another row, or of another field of this one, leaves its text (and
  ///   a search half typed in it) alone.
  /// - While the row is not in the list (removed; an undo may bring it
  ///   back) the field is left alone and typing in it writes nothing. Back
  ///   in the list, it shows the row's value again.
  ///
  /// Lifetime as for [TextBinding]: one made per row can live as long as
  /// the controller, since a removed row's binding does nothing.
  TextBinding<T> bindRowText<K, T>(
    TextEditingController controller, {
    required K key,
    required K Function(R row) keyOf,
    required T Function(R row) read,
    R Function(R row, T value)? update,
    void Function(R row, T value)? write,
    String Function(T value)? format,
    T Function(String text)? parse,
  }) {
    assert(
      update == null || write == null,
      'bindRowText takes update: or write:, not both',
    );
    final index = _RowIndex.of(this);
    final slot = _RowSlot<R, K>(index, this, key, keyOf);
    index.add(slot);
    void Function(T value)? store;
    if (update != null) {
      store = (v) {
        if (slot.locate()) this[slot.index] = update(slot.row, v);
      };
    } else if (write != null) {
      store = (v) {
        if (slot.locate()) write(slot.row, v);
      };
    }
    return TextBinding<T>._(
      controller,
      present: slot.present,
      read: () => read(slot.row),
      write: store,
      onDispose: () => index.remove(slot),
      format: format,
      parse: parse,
    );
  }
}

/// One row binding's view of its row: where it is now, and a notifier its
/// binding's effect reads, which [_RowIndex] notifies only when this row
/// changed (was replaced, removed or came back).
class _RowSlot<R, K> extends ListNotifierSingle {
  _RowSlot(this._index, this.list, this.key, this.keyOf);

  final _RowIndex _index;
  final RxList<R> list;
  final K key;
  final K Function(R row) keyOf;
  int index = -1;
  late R row;

  /// Where [_RowIndex] filed this slot: under the row object [filedRow], or
  /// (not [filed]) with the absent ones. Only the index sets them; [row]
  /// may be ahead of them inside a batch, before the index hears of it.
  bool filed = false;
  Object? filedRow;

  /// Finds the row as it is now (untracked); the last index is tried first.
  bool locate() {
    final rows = list.peek;
    if (index < 0 || index >= rows.length || keyOf(rows[index]) != key) {
      index = rows.indexWhere((r) => keyOf(r) == key);
    }
    if (index < 0) return false;
    row = rows[index];
    return true;
  }

  /// [locate] for the binding; its effect is tracked on this slot, not on
  /// the list.
  bool present() {
    reportRead();
    if (locate()) return true;
    if (filed) _index.missed(this);
    return false;
  }

  void changed() => notifyChange();
}

/// The row bindings of one list. It listens to the list once and, on a
/// change, wakes only the bindings whose row object is no longer in it (it
/// was replaced by a copy, or removed), and the bindings of removed rows
/// when rows were added (an undo may have brought theirs back). An edit of
/// one row of a long list then runs that row's bindings, not every one.
class _RowIndex {
  _RowIndex._(this.list) {
    _seen.addAll(list.peek);
    _stop = list.addListener(_changed);
  }

  static final _indexes = Expando<_RowIndex>('bindRowText');

  static _RowIndex of(RxList<Object?> list) =>
      _indexes[list] ??= _RowIndex._(list);

  final RxList<Object?> list;
  late final VoidCallback _stop;

  /// The row objects the list held at the last change.
  final _seen = HashSet<Object?>.identity();

  /// The slots by the row object they found.
  final _byRow = HashMap<Object?, List<_RowSlot>>.identity();

  /// The slots whose row is not in the list.
  final _absent = <_RowSlot>[];

  /// Filed slots that did not find their row before the list told of its
  /// change (typed in a batch that removed it). They are woken even when the
  /// batch put the same row object back.
  final _missed = HashSet<_RowSlot>.identity();
  int _slots = 0;

  void add(_RowSlot slot) {
    _slots++;
    _file(slot);
  }

  void remove(_RowSlot slot) {
    _unfile(slot);
    _missed.remove(slot);
    if (--_slots > 0) return;
    _stop();
    _indexes[list] = null;
  }

  void missed(_RowSlot slot) => _missed.add(slot);

  void _file(_RowSlot slot) {
    slot.filed = slot.locate();
    if (slot.filed) {
      (_byRow[slot.filedRow = slot.row] ??= []).add(slot);
    } else {
      slot.filedRow = null;
      _absent.add(slot);
    }
  }

  void _unfile(_RowSlot slot) {
    if (!slot.filed) {
      _absent.remove(slot);
      return;
    }
    final slots = _byRow[slot.filedRow]!..remove(slot);
    if (slots.isEmpty) _byRow.remove(slot.filedRow);
  }

  void _changed() {
    final rows = list.peek;
    final now = HashSet<Object?>.identity()..addAll(rows);
    final added = rows.any((r) => !_seen.contains(r));
    _seen
      ..clear()
      ..addAll(now);
    final woken = <_RowSlot>[..._missed];
    _missed
      ..forEach(_unfile)
      ..clear();
    _byRow.removeWhere((row, slots) {
      if (now.contains(row)) return false;
      woken.addAll(slots);
      return true;
    });
    if (added && _absent.isNotEmpty) {
      woken.addAll(_absent);
      _absent.clear();
    }
    woken.forEach(_file);
    for (final slot in woken) {
      slot.changed();
    }
  }
}
