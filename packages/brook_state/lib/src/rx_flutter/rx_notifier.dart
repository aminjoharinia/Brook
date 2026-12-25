import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_state/brook_state.dart';

import '../rx/rx_types/plain_json.dart';
import '../simple/list_notifier.dart';
import 'rebuild_trace.dart';

extension _Empty on Object {
  bool _isEmpty() {
    final val = this;
    var result = false;
    if (val is Iterable) {
      result = val.isEmpty;
    } else if (val is String) {
      result = val.trim().isEmpty;
    } else if (val is Map) {
      result = val.isEmpty;
    }
    return result;
  }
}

mixin StateMixin<T> on ListNotifier {
  T? _value;
  BrookStatus<T>? _status;

  int _futurizeGeneration = 0;

  void _fillInitialStatus() {
    _status = (_value == null || _value!._isEmpty())
        ? BrookStatus<T>.loading()
        : BrookStatus<T>.success(_value as T);
  }

  BrookStatus<T> get status {
    reportRead();
    return _status ??= BrookStatus<T>.loading();
  }

  T get state => value;

  set status(BrookStatus<T> newStatus) {
    // Compared without reportRead, so setting the status inside a build
    // does not subscribe that build.
    final current = _status ??= BrookStatus<T>.loading();
    if (newStatus is SuccessStatus<T>) {
      // A success over the very data already shown is no change (data
      // edited in place does not notify; give new data). Compared by
      // identity: a deep comparison of large data on every set is costly.
      if (current is SuccessStatus<T> &&
          identical(current.data, newStatus.data)) {
        return;
      }
    } else if (newStatus == current) {
      return;
    }
    _status = newStatus;
    if (newStatus is SuccessStatus<T>) {
      _value = newStatus.data;
    }
    notifyChange();
  }

  @protected
  T get value {
    reportRead();
    return _value as T;
  }

  @protected
  set value(T newValue) {
    if (_value == newValue) return;
    _value = newValue;
    notifyChange();
  }

  @protected
  void change(BrookStatus<T> status) {
    this.status = status;
  }

  void setSuccess(T data) {
    change(BrookStatus<T>.success(data));
  }

  /// An error that keeps the data shown so far (see [BrookStatus.toError]).
  void setError(Object error, [StackTrace? stackTrace]) {
    change(_currentStatus.toError(error, stackTrace));
  }

  /// Loading that keeps the data shown so far (see
  /// [BrookStatus.isRefreshing]).
  void setLoading() {
    change(_currentStatus.toLoading());
  }

  BrookStatus<T> get _currentStatus => _status ??= BrookStatus<T>.loading();

  void setEmpty() {
    change(BrookStatus<T>.empty());
  }

  /// Runs [body] and moves through loading, then success / empty / error.
  ///
  /// - Only the newest call counts: a slower, older call that finishes later
  ///   is ignored.
  /// - Each result notifies once.
  /// - The error keeps the object that was thrown; if [errorMessage] is
  ///   given, it is used instead.
  void futurize(
    Future<T> Function() body, {
    T? initialData,
    String? errorMessage,
    bool useEmpty = true,
  }) {
    final generation = ++_futurizeGeneration;
    _value ??= initialData;
    status = _currentStatus.toLoading();
    Future<T>.sync(body).then(
      (newValue) {
        if (generation != _futurizeGeneration || isDisposed) return;
        if ((newValue == null || newValue._isEmpty()) && useEmpty) {
          status = BrookStatus<T>.empty();
        } else {
          status = BrookStatus<T>.success(newValue);
        }
      },
      onError: (Object err, StackTrace stackTrace) {
        if (generation != _futurizeGeneration || isDisposed) return;
        status = _currentStatus.toError(errorMessage ?? err, stackTrace);
      },
    );
  }
}

typedef FuturizeCallback<T> = Future<T> Function(VoidCallback fn);

class BrookListenable<T> extends ListNotifierSingle implements RxInterface<T> {
  BrookListenable(T val) : _value = val {
    assert(RebuildTracer.created(this));
  }

  StreamController<T>? _controller;

  Disposer? _removeStreamListener;

  /// The broadcast stream behind `listen`, `stream`, `ever` and the other
  /// workers. It listens to this Rx while the stream has subscribers and
  /// stops when the last one cancels; a later subscriber hooks it up again.
  /// (Before, the stream was unhooked on the first "last cancel" and never
  /// hooked back, so `ever` on an Rx whose workers had all been disposed once
  /// never fired again.)
  StreamController<T> get subject {
    return _controller ??= StreamController<T>.broadcast(
      onListen: () {
        if (isDisposed) return;
        _removeStreamListener ??= addListener(_streamListener);
      },
      onCancel: () {
        _removeStreamListener?.call();
        _removeStreamListener = null;
      },
    );
  }

  void _streamListener() {
    _controller?.add(_value);
  }

  @override
  @mustCallSuper
  void close() {
    _removeStreamListener?.call();
    _removeStreamListener = null;
    _controller?.close();
    dispose();
  }

  Stream<T> get stream {
    return subject.stream;
  }

  T _value;

  @override
  @pragma('vm:prefer-inline')
  T get value {
    reportRead();
    return _value;
  }

  /// The current value, **without** subscribing the observer that is
  /// building ([Obx]). Use it inside mutators and when a build needs
  /// a value but should not rebuild when it changes.
  T get peek => _value;

  void _notify() {
    notifyChange();
  }

  set value(T newValue) {
    if (_value == newValue) return;
    _value = newValue;
    _notify();
  }

  /// Stores [newValue] and notifies, without comparing it with the current
  /// value: for a setter that compared already (`Rx.value`), so a costly
  /// `==` runs once per write.
  @protected
  void setValueUnchecked(T newValue) {
    _value = newValue;
    _notify();
  }

  /// A copy of [value] that this Rx's own in-place edits cannot reach.
  ///
  /// Most Rx values are given new values, so the value itself is returned.
  /// `RxList`, `RxMap` and `RxSet` edit their collection in place (`add`,
  /// `[]=`, `remove` ...), so they return a shallow copy (the items are
  /// shared). `RxHistory` keeps its snapshots through it.
  @protected
  T copyValue(T value) => value;

  /// `rx(v)` sets the value and returns it, so an Rx can be passed where a
  /// `ValueChanged<T>` is expected: `TextField(onChanged: myText)`.
  /// `rxn(null)` sets a nullable Rx to null.
  ///
  /// The argument is required and typed: `count('abc')` and `count(null)`
  /// on a non-nullable Rx are compile errors. To read, use [value] (or
  /// `peek`); `rx()` no longer reads.
  T call(T v) {
    value = v;
    return peek;
  }

  @override
  StreamSubscription<T> listen(
    void Function(T)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => stream.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError ?? false,
  );

  @override
  String toString() => value.toString();
}

class Value<T> extends ListNotifier
    with StateMixin<T>
    implements ValueListenable<T?> {
  Value(T val) {
    _value = val;
    _fillInitialStatus();
  }

  @override
  T get value {
    reportRead();
    return _value as T;
  }

  /// The current value without subscribing the building observer.
  T get peek => _value as T;

  @override
  set value(T newValue) {
    if (_value == newValue) return;
    _value = newValue;
    notifyChange();
  }

  /// `rx(v)` sets the value and returns it, so an Rx can be passed where a
  /// `ValueChanged<T>` is expected: `TextField(onChanged: myText)`.
  /// `rxn(null)` sets a nullable Rx to null.
  ///
  /// The argument is required and typed: `count('abc')` and `count(null)`
  /// on a non-nullable Rx are compile errors. To read, use [value] (or
  /// `peek`); `rx()` no longer reads.
  T call(T v) {
    value = v;
    return peek;
  }

  /// Gives it the value [fn] makes from the current one. Like `value = ...`,
  /// it notifies only for a new value: returning the object [fn] was given
  /// (edited in place) changes nothing.
  void update(T Function(T value) fn) => value = fn(peek);

  @override
  String toString() => value.toString();

  dynamic toJson() {
    final value = this.value;
    return isPlainJson(value) ? value : (value as dynamic).toJson();
  }
}

/// BrookNotifier has a native status and state implementation, with the
/// Brook lifecycle
abstract class BrookNotifier<T> extends Value<T> with BrookLifeCycleMixin {
  BrookNotifier(super.initial);
}

extension StateExt<T> on StateMixin<T> {
  /// What [obx] shows while loading when it is given no `onLoading`, for the
  /// whole app. Null (the default) shows a small spinner drawn with plain
  /// widgets in the surrounding text color; an app that wants Material's sets
  /// `StateExt.defaultOnLoading = () => const Center(child:
  /// CircularProgressIndicator());` once, before `runApp`.
  static Widget Function()? defaultOnLoading;

  /// Builds from [status]. While reloading with data from before (see
  /// [BrookStatus.isRefreshing]) it keeps showing [widget] unless
  /// [skipLoadingOnRefresh] is false.
  Widget obx(
    NotifierBuilder<T> widget, {
    Widget Function(String? error)? onError,
    Widget? onLoading,
    Widget? onEmpty,
    bool skipLoadingOnRefresh = true,
  }) {
    return Observer(
      builder: (context) {
        return switch (status) {
          SuccessStatus() => widget(value),
          LoadingStatus(hasData: true) when skipLoadingOnRefresh => widget(
            value,
          ),
          LoadingStatus() =>
            onLoading ??
                defaultOnLoading?.call() ??
                const Center(child: BrookLoadingIndicator()),
          ErrorStatus() =>
            onError != null
                ? onError(status.errorMessage)
                : Center(
                    child: Text('A error occurred: ${status.errorMessage}'),
                  ),
          // Also can be widget(null); but is risky
          EmptyStatus() => onEmpty ?? const SizedBox.shrink(),
        };
      },
    );
  }
}

typedef NotifierBuilder<T> = Widget Function(T state);

/// The state of async data: [LoadingStatus], [SuccessStatus], [ErrorStatus]
/// or [EmptyStatus].
///
/// It is `sealed`, so a `switch` on it must handle every case (the analyzer
/// reports a missing one):
///
/// ```dart
/// final widget = switch (controller.status) {
///   SuccessStatus(:final data) => RoomList(data),
///   LoadingStatus() => const Spinner(),
///   ErrorStatus(:final error) => Text('$error'),
///   EmptyStatus() => const Text('No rooms'),
/// };
/// ```
///
/// Like Riverpod's `AsyncValue`, a loading or error status can carry the
/// data of the last success ([hasData], [data], [isRefreshing]), so a reload
/// or a failed refresh can keep showing the old content. [toLoading] and
/// [toError] build them from the current status.
sealed class BrookStatus<T> with Equality {
  const BrookStatus();

  factory BrookStatus.loading() => LoadingStatus<T>();

  factory BrookStatus.error(Object error, [StackTrace? stackTrace]) =>
      ErrorStatus<T>(error, stackTrace: stackTrace);

  factory BrookStatus.empty() => EmptyStatus<T>();

  factory BrookStatus.success(T data) => SuccessStatus<T>(data);

  /// Runs [load] and gives its result as a status: a [SuccessStatus] with
  /// the data, or an [ErrorStatus] with what it threw. Never throws.
  ///
  /// ```dart
  /// status.value = await BrookStatus.guard(() => api.save(form));
  /// ```
  static Future<BrookStatus<R>> guard<R>(Future<R> Function() load) async {
    try {
      return SuccessStatus<R>(await load());
    } catch (e, st) {
      return ErrorStatus<R>(e, stackTrace: st);
    }
  }

  /// Whether data is available: this success's data, or the data a loading
  /// / error status carried over from the last success.
  bool get hasData;

  /// The data of this success, or the data carried over; null if none.
  T? get data;

  /// Loading while showing data from before (a refresh).
  bool get isRefreshing => this is LoadingStatus<T> && hasData;

  /// A loading status that keeps this status's data.
  LoadingStatus<T> toLoading() =>
      hasData ? LoadingStatus<T>.withData(data as T) : LoadingStatus<T>();

  /// An error status that keeps this status's data.
  ErrorStatus<T> toError(Object error, [StackTrace? stackTrace]) => hasData
      ? ErrorStatus<T>.withData(error, data as T, stackTrace: stackTrace)
      : ErrorStatus<T>(error, stackTrace: stackTrace);
}

class LoadingStatus<T> extends BrookStatus<T> {
  const LoadingStatus() : hasData = false, _data = null;

  /// Loading again while keeping the data from before.
  const LoadingStatus.withData(T data) : hasData = true, _data = data;

  @override
  final bool hasData;
  final T? _data;

  @override
  T? get data => _data;

  @override
  List get props => [hasData, _data];
}

class SuccessStatus<T> extends BrookStatus<T> {
  @override
  final T data;

  const SuccessStatus(this.data);

  @override
  bool get hasData => true;

  @override
  List get props => [data];
}

class ErrorStatus<T> extends BrookStatus<T> {
  const ErrorStatus(this.error, {this.stackTrace})
    : hasData = false,
      _data = null;

  /// Failed while keeping the data from before.
  const ErrorStatus.withData(this.error, T data, {this.stackTrace})
    : hasData = true,
      _data = data;

  final Object error;
  final StackTrace? stackTrace;

  @override
  final bool hasData;
  final T? _data;

  @override
  T? get data => _data;

  @override
  List get props => [error, hasData, _data];
}

class EmptyStatus<T> extends BrookStatus<T> {
  const EmptyStatus();

  @override
  bool get hasData => false;

  @override
  T? get data => null;

  @override
  List get props => [];
}

extension StatusDataExt<T> on BrookStatus<T> {
  bool get isLoading => this is LoadingStatus;

  bool get isSuccess => this is SuccessStatus;

  bool get isError => this is ErrorStatus;

  bool get isEmpty => this is EmptyStatus;

  /// The error of an [ErrorStatus], else null.
  Object? get error => switch (this) {
    ErrorStatus(:final error) => error,
    _ => null,
  };

  /// The error as text ('' if not an error).
  String get errorMessage => switch (this) {
    ErrorStatus(:final error) => error is String ? error : '$error',
    _ => '',
  };
}

/// The spinner [StateExt.obx] shows while loading by default: an arc turning
/// once a second, drawn with plain widgets (brook_state does not depend on
/// Material), in the surrounding text color unless given a [color].
class BrookLoadingIndicator extends StatefulWidget {
  const BrookLoadingIndicator({super.key, this.color, this.size = 36});

  /// Defaults to the [DefaultTextStyle]'s color.
  final Color? color;
  final double size;

  @override
  State<BrookLoadingIndicator> createState() => _BrookLoadingIndicatorState();
}

class _BrookLoadingIndicatorState extends State<BrookLoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turns = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..repeat();

  @override
  void dispose() {
    _turns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color =
        widget.color ??
        DefaultTextStyle.of(context).style.color ??
        const Color(0xFF808080);
    return Semantics(
      label: 'Loading',
      child: SizedBox.square(
        dimension: widget.size,
        child: RotationTransition(
          turns: _turns,
          child: CustomPaint(painter: _ArcPainter(color, widget.size / 9)),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.color, this.width);
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final rect = (Offset.zero & size).deflate(width / 2);
    canvas.drawArc(rect, 0, 4.7, false, paint); // about three quarters
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.color != color || old.width != width;
}
