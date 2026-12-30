import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../simple/list_notifier.dart';
import 'rx_notifier.dart';

/// Runs [listener] when the value of [rx] changes: to show a snackbar or a
/// dialog, or to open a page. It shows [child], and never rebuilds it.
///
/// ```dart
/// RxListener(
///   cart.error,
///   listener: (context, error) {
///     if (error != null) Brook.snackbar('Cart', error);
///   },
///   child: const CartView(),
/// )
/// ```
///
/// - [rx] is an Rx, a `Computed`, an `AsyncComputed`, an `RxCommand` or any
///   other [ValueListenable]. Keep it in a controller or a [State]: one made
///   in `build` is a new one each time.
/// - It does not run for the value [rx] has at first, nor for that of another
///   [rx] the widget is given later. Only a change counts.
/// - It runs at once, or once the batch is done inside `Brook.batch`. For a
///   change made while widgets build, it waits for the end of the frame, when
///   a dialog can be opened, and gets the last value.
/// - It stops when the widget leaves the tree.
///
/// In a controller, use `ever` or `effect` instead.
class RxListener<T> extends StatefulWidget {
  const RxListener(
    this.rx, {
    super.key,
    required this.listener,
    this.when,
    required this.child,
  });

  /// What it listens to.
  final ValueListenable<T> rx;

  /// Called with the new value. Reading other Rx values in it does not
  /// subscribe to them.
  final void Function(BuildContext context, T value) listener;

  /// Whether [listener] runs for this change; null for every change.
  /// `previous` is the value before it, also if [listener] did not run then.
  final bool Function(T previous, T current)? when;

  final Widget child;

  @override
  State<RxListener<T>> createState() => _RxListenerState<T>();
}

class _RxListenerState<T> extends State<RxListener<T>> {
  /// The value before the next change, for `when`.
  late T _previous;

  /// A change made during a build waits for the end of the frame.
  bool _waiting = false;
  late T _waitingValue;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(RxListener<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Not `!=`: two Rx with equal values are equal.
    if (identical(oldWidget.rx, widget.rx)) {
      if (oldWidget.when == null && widget.when != null) _keep(_read());
      return;
    }
    oldWidget.rx.removeListener(_changed);
    _waiting = false;
    _listen();
  }

  @override
  void dispose() {
    widget.rx.removeListener(_changed);
    super.dispose();
  }

  void _listen() {
    widget.rx.addListener(_changed);
    _keep(_read());
  }

  /// A list, map or set that is an Rx is edited in place: `when` compares
  /// with a copy. Only made for it, as it can be large.
  void _keep(T value) {
    final rx = widget.rx;
    _previous = widget.when != null && rx is BrookListenable<T>
        // ignore: invalid_use_of_protected_member
        ? rx.copyValue(value)
        : value;
  }

  /// Without subscribing an `Obx` or an `effect` that is running.
  T _read() => Notifier.instance.untrack(() => widget.rx.value);

  void _changed() {
    final previous = _previous;
    final current = _read();
    _keep(current);
    final when = widget.when;
    if (when != null &&
        !Notifier.instance.untrack(() => when(previous, current))) {
      return;
    }
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      // A value still waiting is older than this one: it must not come after.
      _waiting = false;
      _run(current);
      return;
    }
    _waitingValue = current;
    if (_waiting) return;
    _waiting = true;
    final rx = widget.rx;
    binding.addPostFrameCallback((_) {
      if (!mounted || !_waiting || !identical(rx, widget.rx)) return;
      _waiting = false;
      _run(_waitingValue);
    });
  }

  void _run(T value) =>
      Notifier.instance.untrack(() => widget.listener(context, value));

  @override
  Widget build(BuildContext context) => widget.child;
}
