import 'dart:async';

import 'package:flutter/foundation.dart';

import '../simple/list_notifier.dart';
import '../simple/reactive_owner.dart';
import 'rx_notifier.dart';

/// Undo and redo over one or more Rx values.
///
/// It records every change of its sources, so the app can step back
/// ([undo]) and forward again ([redo]). Make one with [withHistory] for a
/// single Rx, or with [RxHistory.new] for several that share one timeline
/// (the fields of a form):
///
/// ```dart
/// class InvoiceController extends BrookController {
///   final lines = <Line>[].obs;
///   final customer = Rxn<Customer>();
///
///   late final history = RxHistory([lines, customer]);
/// }
///
/// Obx(() => IconButton(
///   icon: const Icon(Icons.undo),
///   onPressed: c.history.canUndo ? c.history.undo : null,
/// ));
/// ```
///
/// **Steps.** Everything changed in one go (one tap handler, one batch, one
/// synchronous run of code) is one step, over every source it touched: the
/// step ends at the end of the current microtask. Sources listed in
/// [coalesce] (text fields) join quick writes into one step: typing a word
/// is one step, not one per letter. An action with an `await` in it is one
/// step when it runs inside [group].
/// [undo] and [redo] themselves are never recorded. A new change after an
/// [undo] drops the steps that could have been redone. A step whose
/// values end as they began (typed, then deleted) is dropped.
///
/// **Values.** A step keeps the values the sources held. Brook already
/// requires new values (`value = invoice.copyWith(...)`, `patch`, `setIn`):
/// an object edited in place and stored back notifies nothing, so it is
/// never recorded half-changed. `RxList`, `RxMap` and `RxSet` edit in place
/// by design (`add`, `remove`), so their history keeps shallow copies (the
/// items are shared, which is safe because items are replaced, not edited).
///
/// **Reactive.** [canUndo], [canRedo], [undoCount], [redoCount] and
/// [isDirty] subscribe the `Obx`, `Computed` or effect that reads them.
///
/// **Lifetime.** Created in a controller's `onInit` / `onReady` (or as a
/// `late final` field first read there), it is disposed with the
/// controller. It only listens to its sources, so a history and sources
/// that live together need nothing more; [dispose] it when its sources
/// outlive it (or pass it to the controller's `own(...)`).
class RxHistory extends ListNotifierSingle {
  /// A history over [sources] (each one once; the order does not matter).
  ///
  /// The sources in [coalesce] (a text field's Rx) join writes closer
  /// together than [coalesceWithin] into one step; see [coalesce].
  RxHistory(
    Iterable<BrookListenable<Object?>> sources, {
    this.limit = 100,
    Iterable<BrookListenable<Object?>> coalesce = const [],
    this.coalesceWithin = const Duration(milliseconds: 500),
    this.onRestore,
  }) : assert(limit > 0, 'limit must be at least 1') {
    for (final rx in sources) {
      if (_tracks.any((t) => identical(t.rx, rx))) continue;
      final track = _Track(rx, coalesce: coalesce.any((c) => identical(c, rx)));
      _tracks.add(track);
      track.stop = rx.addListener(() => _changed(track));
    }
    assert(
      coalesce.every((c) => _tracks.any((t) => identical(t.rx, c))),
      'every Rx in coalesce must also be one of the sources',
    );
    ReactiveOwner.register(() {
      if (!isDisposed) dispose();
    });
  }

  /// The most steps kept for [undo]; older ones are forgotten.
  final int limit;

  /// Called after [undo], [redo], [revert] or a [group] rolled back by
  /// `undoOnError` wrote the sources back, with the sources it changed.
  ///
  /// For what follows from those values but is not a source: text fields
  /// not bound with `bindText`, a total kept elsewhere, stock entries
  /// written to a database. It runs inside [untracked], so writing a
  /// source from it is not a new step.
  ///
  /// ```dart
  /// late final history = RxHistory([lines, customer],
  ///     onRestore: (changed) async {
  ///       if (!changed.contains(lines)) return;
  ///       final restore = history.restoreCount;
  ///       final stock = await db.reconcileStock(lines.peek);
  ///       if (restore != history.restoreCount) return; // undone again
  ///       warnings.value = stock.warnings;
  ///     });
  /// ```
  ///
  /// It may be async: [isRestoring] is true and [restoring] waits until
  /// the work of every restore is done. Only the part before the first
  /// `await` is untracked; a source written after it is a step, unless
  /// that write is in [untracked] too. An error it throws after an `await`
  /// is reported with `FlutterError.reportError` (one thrown before it
  /// comes out of [undo]).
  ///
  /// Use it rather than wrapping [undo] in a method of your own: then
  /// `onPressed: history.undo` (and a keyboard shortcut) still does it all.
  final FutureOr<void> Function(List<BrookListenable<Object?>> changed)?
  onRestore;

  /// The pause that ends a step of a coalesced source (see [coalesce]).
  ///
  /// **Coalesce** (the `coalesce:` sources): typing in one of them is one
  /// step until it pauses for [coalesceWithin]. The other sources keep one
  /// step per action, so two quick taps on "Add line" stay two steps:
  ///
  /// - A change to another source ends the typing step; it is a step of its
  ///   own (typing afterwards starts a new one).
  /// - Typing in another coalesced source starts its own step.
  /// - Changes made in the same synchronous run (one action writing the
  ///   field and other values) stay one step, which ends with the run.
  /// - Inside [group], the group decides: its step ends when it does.
  final Duration coalesceWithin;

  final _tracks = <_Track>[];
  final _undo = <_Step>[];
  final _redo = <_Step>[];

  /// The step still taking changes, if any (it is also the last of [_undo]).
  _Step? _open;
  Timer? _timer;

  /// A microtask is queued to end the current synchronous run.
  bool _runEndScheduled = false;

  /// How many [untracked] calls are running.
  int _untracked = 0;

  /// Sources a [revert] restored so far: [onRestore] is told once, at its
  /// end. Null outside a revert.
  Set<_Track>? _revertRestored;

  /// How many [group]s are running (nested or overlapping). While any is,
  /// the open step does not end by itself.
  int _groups = 0;

  /// The step the running groups record into, once they changed something.
  _Step? _groupStep;

  int _nextId = 1;

  /// The id of the state before the oldest step kept.
  int _baseId = 0;

  /// The id of the state [markClean] saw.
  int _cleanId = 0;

  /// The id of the state the sources are in now.
  int get _stateId => _undo.isEmpty ? _baseId : _undo.last.id;

  /// How many restores ([undo], [redo], [revert], an `undoOnError`
  /// rollback) ran so far. Not reactive. Async work started before one
  /// compares it afterwards to tell that its result is out of date:
  ///
  /// ```dart
  /// final restore = history.restoreCount;
  /// final result = await check(lines.peek);
  /// if (restore != history.restoreCount) return; // undone meanwhile
  /// ```
  int get restoreCount => _restoreCount;
  int _restoreCount = 0;

  /// Whether async work started by [onRestore] is still running.
  bool get isRestoring {
    reportRead();
    return _pendingRestores > 0;
  }

  /// Completes once no async work started by [onRestore] runs (at once
  /// when none does). For a test, or an action that must wait for the
  /// state an undo leads to:
  ///
  /// ```dart
  /// history.undo();
  /// await history.restoring;
  /// ```
  Future<void> get restoring => _settled?.future ?? Future<void>.value();
  int _pendingRestores = 0;
  Completer<void>? _settled;

  /// Whether [undo] would do something.
  bool get canUndo {
    reportRead();
    return _undo.isNotEmpty;
  }

  /// Whether [redo] would do something.
  bool get canRedo {
    reportRead();
    return _redo.isNotEmpty;
  }

  /// How many steps [undo] can take.
  int get undoCount {
    reportRead();
    return _undo.length;
  }

  /// How many steps [redo] can take.
  int get redoCount {
    reportRead();
    return _redo.length;
  }

  /// Whether the sources moved away from the state of the last [markClean]
  /// (or of the start). Undoing back to it makes this false again, as in an
  /// editor that tracks unsaved changes.
  bool get isDirty {
    reportRead();
    return _stateId != _cleanId;
  }

  /// Takes the sources one step back. Returns false when there was nothing
  /// to undo.
  bool undo() {
    if (_disposedCall('undo')) return false;
    _close();
    if (_undo.isEmpty) return false;
    final step = _undo.removeLast();
    step.after = _restore(step.before);
    _redo.add(step);
    notifyChange();
    _restored(step.before.keys);
    return true;
  }

  /// Takes the sources one step forward again, after [undo]. Returns false
  /// when there was nothing to redo.
  bool redo() {
    if (_disposedCall('redo')) return false;
    _close();
    if (_redo.isEmpty) return false;
    final step = _redo.removeLast();
    _restore(step.after!);
    _undo.add(step);
    notifyChange();
    _restored(step.after!.keys);
    return true;
  }

  /// Ends the step that is still taking changes, so the next change starts
  /// a new one: between two actions on the same coalesced source (typing in
  /// one row, then pressing that row's +), or to make a point the user can
  /// undo back to. Inside a [group] it ends the group's step too; what the
  /// group changes afterwards is a new step.
  void checkpoint() {
    if (_disposedCall('checkpoint')) return;
    _close();
  }

  /// Runs [fn] without recording what it writes to the sources, and
  /// returns what [fn] returns.
  ///
  /// For writes that are not the user's edits: a value that follows from
  /// others (a total, a currency picked from the rows), or data that
  /// arrived from the server while editing. Nothing becomes a step, and
  /// the steps that can be redone stay. The history takes the written
  /// values as the current ones; an [undo] of an earlier step still puts
  /// back what that step changed.
  ///
  /// [onRestore] already runs inside it.
  T untracked<T>(T Function() fn) {
    if (_disposedCall('untracked')) return fn();
    _untracked++;
    try {
      return fn();
    } finally {
      _untracked--;
      // Writes whose listeners have not run yet (an outer batch still
      // holds them) are taken as current now, so they are not recorded
      // when the batch ends.
      for (final track in _tracks) {
        _adopt(track);
      }
    }
  }

  /// Takes what [track]'s source holds now as its current value, without
  /// recording it.
  void _adopt(_Track track) {
    final rx = track.rx;
    final version = rx.reactiveVersion;
    if (version == track.version) return;
    track.version = version;
    // ignore: invalid_use_of_protected_member
    track.value = rx.copyValue(rx.peek);
  }

  /// Tells [onRestore] that [tracks] were written back (once, at the end of
  /// a [revert]).
  void _restored(Iterable<_Track> tracks) {
    final collecting = _revertRestored;
    if (collecting != null) {
      collecting.addAll(tracks);
      return;
    }
    final changed = [for (final t in tracks) t.rx];
    if (changed.isEmpty || isDisposed) return;
    _restoreCount++;
    final hook = onRestore;
    if (hook == null) return;
    final result = untracked(() => hook(changed));
    if (result is Future<void>) _awaitRestore(result);
  }

  /// Keeps [isRestoring] true and [restoring] open until [work] is done.
  void _awaitRestore(Future<void> work) {
    if (_pendingRestores++ == 0) {
      _settled = Completer<void>();
      notifyChange();
    }
    work
        .then<void>(
          (_) {},
          onError: (Object error, StackTrace stack) {
            FlutterError.reportError(
              FlutterErrorDetails(
                exception: error,
                stack: stack,
                library: 'brook_state',
                context: ErrorDescription('in RxHistory.onRestore'),
              ),
            );
          },
        )
        .whenComplete(() {
          if (--_pendingRestores > 0) return;
          final settled = _settled;
          _settled = null;
          if (!isDisposed) notifyChange();
          settled?.complete();
        });
  }

  /// Runs [action] and records what it changes, `await`s included, as one
  /// step. Returns what [action] returns.
  ///
  /// Without it a step ends with the microtask, so an action that writes,
  /// awaits and writes again would be two steps:
  ///
  /// ```dart
  /// Future<void> applyDiscount(Customer c) => history.group(() async {
  ///   customer.value = c;
  ///   final rate = await api.discountFor(c); // still the same step
  ///   discount.value = rate;
  /// });
  /// ```
  ///
  /// With [undoOnError], an [action] that throws has its changes undone
  /// (and not offered to [redo]) before the error is rethrown: an
  /// optimistic edit that the server refused goes away by itself.
  ///
  /// ```dart
  /// await history.group(() async {
  ///   lines.removeAt(i);        // gone from the screen at once
  ///   await api.deleteLine(id); // fails: the line comes back
  /// }, undoOnError: true);
  /// ```
  ///
  /// - What changed before the group is a step of its own.
  /// - While a group runs, every change of the sources joins its step,
  ///   also one made by other code during an `await`. Groups that overlap
  ///   or nest share one step, which ends when the last of them ends; an
  ///   inner group's error is undone only when the outermost group has
  ///   [undoOnError] and lets it through.
  /// - [undo] or [redo] while a group runs ends its step first (the user
  ///   undoes what it did so far); what the group changes afterwards is a
  ///   new step.
  Future<T> group<T>(
    FutureOr<T> Function() action, {
    bool undoOnError = false,
  }) async {
    if (_disposedCall('group')) return action();
    if (_groups == 0) {
      _close();
      _groupStep = null;
    }
    _groups++;
    final outermost = _groups == 1;
    try {
      return await action();
    } catch (_) {
      if (undoOnError && outermost && !isDisposed) _rollBackGroup();
      rethrow;
    } finally {
      if (--_groups == 0) {
        _groupStep = null;
        if (!isDisposed) _close();
      }
    }
  }

  /// Undoes the running group's step and forgets it.
  void _rollBackGroup() {
    final step = _groupStep;
    if (step == null || _undo.isEmpty || !identical(_undo.last, step)) return;
    _timer?.cancel();
    _timer = null;
    _open = null;
    _groupStep = null;
    _undo.removeLast();
    _restore(step.before);
    notifyChange();
    _restored(step.before.keys);
  }

  /// Takes the current state as the clean one (after a save): [isDirty] is
  /// false until the sources change.
  void markClean() {
    if (_disposedCall('markClean')) return;
    _close();
    _cleanId = _stateId;
    notifyChange();
  }

  /// Undoes (or redoes) back to the clean state: the last [markClean], or
  /// the start. Each step it takes can still be redone (or undone). Returns
  /// false when that state is out of reach (it was more than [limit] steps
  /// ago, or [clear] forgot it), and then changes nothing.
  bool revert() {
    if (_disposedCall('revert')) return false;
    _close();
    final clean = _cleanId;
    if (_stateId == clean) return true;
    final back = clean == _baseId || _undo.any((s) => s.id == clean);
    final forward = _redo.any((s) => s.id == clean);
    if (!back && !forward) return false;
    final restored = _revertRestored = <_Track>{};
    try {
      Notifier.instance.batch(() {
        while (_stateId != clean) {
          back ? undo() : redo();
        }
      });
    } finally {
      _revertRestored = null;
    }
    _restored(restored);
    return true;
  }

  /// Forgets every step: the current state becomes the start. It stays
  /// clean if it was, else it is dirty until [markClean].
  void clear() {
    if (_disposedCall('clear')) return;
    _close();
    final wasClean = _stateId == _cleanId;
    _undo.clear();
    _redo.clear();
    _baseId = _nextId++;
    if (wasClean) _cleanId = _baseId;
    notifyChange();
  }

  /// Stops recording and forgets every step. The sources are not touched.
  @override
  void dispose() {
    for (final track in _tracks) {
      track.stop?.call();
    }
    _tracks.clear();
    _timer?.cancel();
    _timer = null;
    _open = null;
    _undo.clear();
    _redo.clear();
    super.dispose();
  }

  // A source notified.
  void _changed(_Track track) {
    final rx = track.rx;
    final version = rx.reactiveVersion;
    // Our own write (undo / redo), seen now or when its batch ended.
    if (version == track.version) return;
    if (_untracked > 0) {
      _adopt(track);
      return;
    }
    track.version = version;
    final previous = track.value;
    final current = rx.peek;
    // ignore: invalid_use_of_protected_member
    final copy = rx.copyValue(current);
    // Notified without a new value (only library code can: a subclass
    // calling notifyChange()). Nothing to record.
    if (identical(copy, current) && identical(previous, current)) return;
    track.value = copy;

    var stacksChanged = false;
    if (_redo.isNotEmpty) {
      _redo.clear();
      stacksChanged = true;
    }
    var step = _open;
    // A step left open after its run is a typing step: only more typing in
    // its own source joins it (a group keeps its step open itself).
    if (step != null &&
        _groups == 0 &&
        !step.inRun &&
        !identical(step.typing, track)) {
      _close();
      step = null;
    }
    if (step == null) {
      step = _open = _Step(_nextId++);
      if (_groups > 0) {
        _groupStep = step;
      } else if (track.coalesce) {
        step.typing = track;
      }
      _undo.add(step);
      if (_undo.length > limit) _baseId = _undo.removeAt(0).id;
      stacksChanged = true;
    } else if (step.typing != null && !identical(step.typing, track)) {
      // Another source changed in the typing step's run: one action, which
      // ends with the run like any other.
      step.typing = null;
      _timer?.cancel();
      _timer = null;
    }
    step.before.putIfAbsent(track, () => previous);
    step.inRun = true;
    if (step.typing != null) {
      _timer?.cancel();
      _timer = Timer(coalesceWithin, _autoClose);
    }
    if (!_runEndScheduled) {
      _runEndScheduled = true;
      scheduleMicrotask(_runEnded);
    }
    if (stacksChanged) notifyChange();
  }

  /// The synchronous run that changed the sources is over: its step ends,
  /// unless it is a typing step (its pause ends it) or a group runs.
  void _runEnded() {
    _runEndScheduled = false;
    final step = _open;
    if (step == null || isDisposed) return;
    step.inRun = false;
    if (step.typing == null) _autoClose();
  }

  /// The step ends by itself (its microtask or pause is over), unless a
  /// [group] is running: the group ends it.
  void _autoClose() {
    if (_groups > 0 || isDisposed) return;
    _close();
  }

  /// Ends the open step, and drops it when its values ended as they began.
  void _close() {
    _timer?.cancel();
    _timer = null;
    final step = _open;
    if (step == null) return;
    _open = null;
    // Ended inside a group (by undo / redo): the group's later changes
    // make a new step.
    if (identical(step, _groupStep)) _groupStep = null;
    final unchanged = step.before.entries.every(
      (e) => _sameValue(e.value, e.key.value),
    );
    if (unchanged && _undo.isNotEmpty && identical(_undo.last, step)) {
      _undo.removeLast();
      notifyChange();
    }
  }

  /// Writes [values] into their sources as one change (listeners see the
  /// final state once), and returns the values they held before.
  Map<_Track, Object?> _restore(Map<_Track, Object?> values) {
    final replaced = <_Track, Object?>{};
    Notifier.instance.batch(() {
      values.forEach((track, value) {
        replaced[track] = track.value;
        final rx = track.rx;
        if (rx.isDisposed) return;
        track.value = value;
        // The Rx gets its own copy: an RxList edits it in place, and the
        // history must keep the value it holds.
        // ignore: invalid_use_of_protected_member
        rx.value = rx.copyValue(value);
        track.version = rx.reactiveVersion;
      });
    });
    return replaced;
  }

  bool _disposedCall(String what) {
    if (!isDisposed) return false;
    assert(() {
      throw FlutterError('RxHistory.$what() was called after dispose().');
    }());
    return true;
  }

  static bool _sameValue(Object? a, Object? b) {
    if (identical(a, b)) return true;
    if (a is List && b is List) return listEquals(a, b);
    if (a is Set && b is Set) return setEquals(a, b);
    if (a is Map && b is Map) return mapEquals(a, b);
    return a == b;
  }
}

/// One source of an [RxHistory].
final class _Track {
  _Track(this.rx, {required this.coalesce})
    // ignore: invalid_use_of_protected_member
    : value = rx.copyValue(rx.peek),
      version = rx.reactiveVersion;

  final BrookListenable<Object?> rx;

  /// Listed in `coalesce:`: quick writes join one step.
  final bool coalesce;

  /// What the source holds now, as the history keeps it (its own copy for
  /// an RxList / RxMap / RxSet).
  Object? value;

  /// The source's `reactiveVersion` when [value] was taken.
  int version;

  Disposer? stop;
}

/// One undo step: the values its sources held before it, and (once undone)
/// the values to redo.
final class _Step {
  _Step(this.id);

  final int id;
  final before = <_Track, Object?>{};
  Map<_Track, Object?>? after;

  /// The coalesced source this step is typing in: it stays open after its
  /// run, until that source pauses. Null for a step of one action.
  _Track? typing;

  /// Changed in the synchronous run still going on.
  bool inRun = false;
}

/// `rx.withHistory()`.
extension RxWithHistory<T> on BrookListenable<T> {
  /// Undo and redo for this Rx. See [RxHistory].
  ///
  /// ```dart
  /// final invoice = Invoice.empty().obs;
  /// late final history = invoice.withHistory();
  ///
  /// invoice.value = invoice.value.addLine(tea);
  /// history.undo(); // the line is gone
  /// history.redo(); // it is back
  /// ```
  ///
  /// With [coalesce] (a text field), writes closer together than
  /// [coalesceWithin] join one step: a typed word is one step.
  RxHistory withHistory({
    int limit = 100,
    bool coalesce = false,
    Duration coalesceWithin = const Duration(milliseconds: 500),
  }) => RxHistory(
    [this],
    limit: limit,
    coalesce: [if (coalesce) this],
    coalesceWithin: coalesceWithin,
  );
}
