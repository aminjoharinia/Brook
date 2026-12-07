import 'dart:async';

/// Thrown into the futures of jobs that [BrookQueue.cancelAllJobs] removed
/// before they started.
class BrookQueueCancelledException implements Exception {
  const BrookQueueCancelledException();

  @override
  String toString() => 'BrookQueueCancelledException: the job was cancelled';
}

/// Runs jobs one after the other, in the order they were added.
class BrookQueue {
  final List<_Item> _queue = [];
  bool _active = false;

  Future<T> add<T>(FutureOr<T> Function() job) {
    final completer = Completer<T>();
    _queue.add(_Item<T>(completer, job));
    _check();
    return completer.future;
  }

  /// Drops the jobs that haven't started. Their futures fail with
  /// [BrookQueueCancelledException] (they used to never complete). A job
  /// already running is not stopped.
  void cancelAllJobs() {
    final cancelled = List.of(_queue);
    _queue.clear();
    for (final item in cancelled) {
      item.cancel();
    }
  }

  void _check() async {
    if (!_active && _queue.isNotEmpty) {
      _active = true;
      final item = _queue.removeAt(0);
      // Any error, not only an Exception: an Error used to leave the queue
      // marked as running forever, so no later job ever ran.
      await item.run();
      _active = false;
      _check();
    }
  }
}

class _Item<T> {
  final Completer<T> completer;
  final FutureOr<T> Function() job;

  _Item(this.completer, this.job);

  Future<void> run() async {
    try {
      completer.complete(await job());
    } catch (e, s) {
      completer.completeError(e, s);
    }
  }

  void cancel() {
    // Nobody may be listening (a fire-and-forget add); don't report the
    // cancellation as an uncaught error then. Listeners still get it.
    completer.future.ignore();
    completer.completeError(const BrookQueueCancelledException());
  }
}
