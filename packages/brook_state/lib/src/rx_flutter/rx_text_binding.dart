import 'package:flutter/widgets.dart';

import '../simple/list_notifier.dart';
import '../simple/reactive_owner.dart';
import 'rx_computed.dart';
import 'rx_notifier.dart';

/// Keeps a [TextEditingController] and a value in step, both ways: what the
/// user types is written to the value, and a change of the value made
/// elsewhere (an undo, a reset, data from the server) shows in the field.
///
/// Most fields bind an Rx with [RxTextBindingExt.bindText]. [TextBinding]
/// itself takes any [read] / [write] pair, for a field of a list row:
///
/// ```dart
/// TextBinding<num>(
///   qtyController,
///   read: () => items[i].qty,
///   write: (qty) => items[i] = items.peek[i].copyWith(qty: qty),
///   format: formatAmount, // 1000 → "1,000"
///   parse: parseAmount,   // "1,000" → 1000; throws while not a number
/// );
/// ```
///
/// - [read] is tracked like an `Obx`: a change of any Rx it reads updates
///   the field.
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
    this.controller, {
    required this.read,
    required this.write,
    String Function(T value)? format,
    T Function(String text)? parse,
  })  : assert(parse != null || '' is T,
            'TextBinding<$T> needs parse: (text) => ...'),
        _format = format ?? _toText,
        _parse = parse ?? _fromText {
    _effect = Effect(() {
      final value = read();
      Notifier.instance.untrack(() => _show(value));
    });
    controller.addListener(_onText);
    ReactiveOwner.register(dispose);
  }

  final TextEditingController controller;

  /// Gives the value to show; tracked like an `Obx`.
  final T Function() read;

  /// Stores a value the user typed.
  final void Function(T value) write;
  final String Function(T value) _format;
  final T Function(String text) _parse;
  late final Effect _effect;
  bool _showing = false;
  bool _disposed = false;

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
    if (_disposed || _means(controller.text, value)) return;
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
    if (_showing || _disposed) return;
    final T value;
    try {
      value = _parse(controller.text);
    } catch (_) {
      return; // not a value yet ("1,0", "-"): keep the last good one
    }
    if (Notifier.instance.untrack(read) == value) return;
    write(value);
  }

  /// Stops keeping them in step. The controller is not disposed.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _effect.dispose();
    controller.removeListener(_onText);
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
  }) =>
      TextBinding<T>(
        controller,
        read: () => value,
        write: (v) => value = v,
        format: format,
        parse: parse,
      );
}
