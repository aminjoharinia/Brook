import 'dart:async';

/// Runs navigations one at a time, in call order.
///
/// When nothing is queued, a task starts right away, so a navigation that
/// needs no asynchronous redirect changes the stack before the call
/// returns. A task started while another is still running (waiting for a
/// redirect, or calling a navigation from inside one) waits for it, unless
/// that one is cancelled ([cancelNewest], [cancelAll]).
class NavQueue {
  _Task<dynamic>? _active;
  final _waiting = <_Task<dynamic>>[];

  /// Whether no task is running or waiting.
  bool get isIdle => _active == null && _waiting.isEmpty;

  /// Runs [task], which cannot be cancelled.
  FutureOr<T> run<T>(FutureOr<T> Function() task) => _add(_Task<T>(task, null));

  /// Runs [target] (which may wait for a redirect), then [apply] with its
  /// result. Until [apply] starts it can be cancelled: the result is then
  /// null, at once, and [apply] is not called.
  FutureOr<T?> runCancellable<T>(
    FutureOr<T?> Function() target,
    T? Function(T? result) apply,
  ) => _add(_Task<T?>(target, apply));

  /// Cancels the newest cancellable task that is waiting, for its turn or
  /// for a redirect. False when there is none. One that is running code
  /// right now (a redirect that navigates) does not count.
  bool cancelNewest() {
    for (final task in _waiting.reversed) {
      if (!task.cancellable) continue;
      _waiting.remove(task);
      task.cancel();
      return true;
    }
    final active = _active;
    if (active == null || !active.cancellable || !active.suspended) {
      return false;
    }
    _cancelActive(active);
    return true;
  }

  /// Cancels every cancellable task, the running one too. The others keep
  /// their order.
  void cancelAll() {
    final cancelled = _waiting.where((task) => task.cancellable).toList();
    _waiting.removeWhere((task) => task.cancellable);
    for (final task in cancelled) {
      task.cancel();
    }
    final active = _active;
    if (active != null && active.cancellable) _cancelActive(active);
  }

  void _cancelActive(_Task<dynamic> task) {
    // Still in its synchronous part: it ends by itself, right after this.
    if (!task.suspended) {
      task.cancelled = true;
      return;
    }
    task.cancel();
    _finished();
  }

  FutureOr<T> _add<T>(_Task<T> task) {
    if (!isIdle) {
      _waiting.add(task);
      return task.completer.future;
    }
    _active = task;
    final FutureOr<T> result;
    try {
      result = task.start();
      if (result is! Future<T>) {
        final applied = task.finish(result);
        _finished();
        return applied;
      }
    } catch (_) {
      _finished();
      rethrow;
    }
    _suspend(task, result);
    return task.completer.future;
  }

  /// [task] goes on when [result] arrives, unless it is cancelled first.
  void _suspend<T>(_Task<T> task, Future<T> result) {
    // Cancelled before its first wait: do not wait for it.
    if (task.cancelled) {
      result.ignore();
      task.cancel();
      _finished();
      return;
    }
    task.suspended = true;
    result.then<void>(
      (value) {
        if (task.cancelled) return;
        task.suspended = false;
        _settle(task, () => task.finish(value));
      },
      onError: (Object error, StackTrace stack) {
        if (task.cancelled) return;
        task.suspended = false;
        _finished();
        task.completer.completeError(error, stack);
      },
    );
  }

  void _settle<T>(_Task<T> task, T Function() finish) {
    final T value;
    try {
      value = finish();
    } catch (error, stack) {
      _finished();
      task.completer.completeError(error, stack);
      return;
    }
    _finished();
    task.completer.complete(value);
  }

  /// The active task is over; the next one starts in a microtask.
  void _finished() {
    _active = null;
    if (_waiting.isNotEmpty) scheduleMicrotask(_startNext);
  }

  void _startNext() {
    if (_active != null || _waiting.isEmpty) return;
    final task = _waiting.removeAt(0);
    _active = task;
    _startQueued(task);
  }

  void _startQueued<T>(_Task<T> task) {
    final FutureOr<T> result;
    try {
      result = task.start();
    } catch (error, stack) {
      _finished();
      task.completer.completeError(error, stack);
      return;
    }
    if (result is Future<T>) {
      _suspend(task, result);
    } else {
      _settle(task, () => task.finish(result as T));
    }
  }
}

class _Task<T> {
  _Task(this.start, this._apply) : cancellable = _apply != null;

  final FutureOr<T> Function() start;
  final T Function(T result)? _apply;

  /// Used once the caller has to wait.
  late final completer = Completer<T>();

  /// Whether it can still be cancelled: false from [finish] on.
  bool cancellable;
  bool cancelled = false;

  /// Started, and waiting for a future.
  bool suspended = false;

  /// Only for a cancellable task, whose [T] is nullable.
  void cancel() {
    cancelled = true;
    completer.complete(null as T);
  }

  T finish(T result) {
    if (cancelled) return null as T;
    cancellable = false;
    final apply = _apply;
    return apply == null ? result : apply(result);
  }
}
