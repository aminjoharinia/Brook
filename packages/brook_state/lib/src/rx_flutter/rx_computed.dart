import 'dart:async';

import 'package:flutter/foundation.dart';

import '../rx/rx_types/rx_types.dart';
import '../simple/list_notifier.dart';
import '../simple/reactive_owner.dart';
import 'rebuild_trace.dart';
import 'rx_async.dart';
import 'rx_notifier.dart';

/// A value derived from other Rx values, cached until one of them changes.
///
/// ```dart
/// final items = 1.obs;
/// final price = 25.obs;
/// final total = Computed(() => items.value * price.value);
///
/// Obx(() => Text('${total.value}'));
/// ```
///
/// - It tracks the Rx values (and other `Computed`s) [compute] reads, the
///   same way `Obx` does: after each run, values it stopped reading are
///   dropped.
/// - **Glitch-free.** A read always gives the value for the current state of
///   every source. When a source changes, a `Computed` only learns that it
///   *may* be out of date (it is marked, and so are the `Computed`s that
///   read it); it recomputes when it is read, after first bringing any
///   `Computed` source up to date. So with `b` and `c` both derived from `a`
///   and `d = b + c`, a change of `a` never shows `d` a new `b` with an old
///   `c`, and `d` recomputes once.
/// - Listeners hear about a change once it is fully applied: after the
///   listeners of the Rx that changed, before the write returns (after the
///   batch, inside `Brook.batch`). A `Computed` whose upstream result stayed
///   the same is not recomputed.
/// - It recomputes only when a source really changed (each source carries a
///   version), and notifies its listeners only when the result is different
///   (`==`, or [equals]).
/// - With no listeners it holds no subscriptions (nothing keeps it alive) and
///   checks its sources' versions on the next read: no recompute if none
///   changed.
/// - Inside `Brook.batch` it already gives fresh values when read; listeners
///   are notified once, after the batch.
/// - If [compute] throws, the error is kept and thrown at each read until a
///   source changes.
///
/// Created inside a controller's `onInit` / `onReady`, it is disposed with the
/// controller; elsewhere, wrap it in the controller's `own(...)` or call
/// [dispose] when it is no longer needed.
class Computed<T> extends ListNotifierSingle
    implements
        ValueListenable<T>,
        ReactiveDependent,
        ScheduledReaction,
        DerivedValue {
  Computed(this._compute, {this.equals, this.fixedSources = false}) {
    markAsDerived();
    assert(RebuildTracer.created(this));
    // Created inside a controller's onInit / onReady: disposed with it.
    ReactiveOwner.register(() {
      if (!isDisposed) dispose();
    });
  }

  final T Function() _compute;

  /// Decides whether a new result counts as unchanged (no notification).
  /// Defaults to `==`.
  final bool Function(T previous, T next)? equals;

  /// Promises that [compute] reads the same Rx values (and `Computed`s) on
  /// every run, whatever their values: a sum over a fixed list of cells, a
  /// formula over fields that are always read. In release builds it then
  /// tracks only its first run; later runs read untracked, as fast as
  /// plain field reads (about twice as fast over many sources).
  ///
  /// In debug builds every run is still tracked and checked: a run that
  /// reads a different set of values throws a [StateError] (kept as the
  /// value, thrown at the read), so a wrong promise shows up during
  /// development instead of as a missed update. Leave it false when what
  /// [compute] reads depends on a condition.
  final bool fixedSources;

  /// Whether debug builds check a [fixedSources] promise (see there). Tests
  /// set it false to run the release-build path.
  @visibleForTesting
  static bool debugCheckFixedSources = true;

  final _sources = TrackedSources();

  late T _value;
  Object? _error;
  StackTrace? _stackTrace;
  bool _hasRun = false;
  bool _computing = false;

  /// Goes up when the result (or error) changes.
  int _valueVersion = 0;

  /// The result (or error) changed: the version tracked reads record too.
  void _bumpVersion() => setDerivedVersion(++_valueVersion);

  /// [_valueVersion] the listeners were last told about.
  int _notifiedVersion = 0;

  /// [Notifier.globalVersion] when the sources were last checked. Only used
  /// while not [_subscribed]; a subscribed one is told about changes.
  int _checkedAt = -1;

  /// Subscribed to its sources (something listens to it, or it is a source
  /// of a subscribed `Computed`). Then a change of a source marks it
  /// ([markStale]) instead of making it recompute.
  bool _subscribed = false;

  static const _clean = 0;

  /// A `Computed` it reads may have changed: check those first.
  static const _maybeStale = 1;

  /// An Rx it reads changed: recompute.
  static const _stale = 2;

  /// Freshness while [_subscribed].
  int _state = _clean;

  /// The current value. Inside an `Obx`, subscribes it to this value.
  @override
  T get value {
    // Up to date before the read is reported: the tracker records the
    // version as it is now (see [setDerivedVersion]).
    _validate();
    reportRead();
    return _current;
  }

  /// The current value, without subscribing the building observer.
  T get peek {
    _validate();
    return _current;
  }

  T get _current {
    final error = _error;
    if (error != null) Error.throwWithStackTrace(error, _stackTrace!);
    return _value;
  }

  /// Up to date before it is returned, so whoever compares it (another
  /// `Computed`, an `Effect`) never sees a stale version.
  @override
  int get reactiveVersion => validatedVersion();

  @override
  @protected
  @pragma('vm:prefer-inline')
  int validatedVersion() {
    if (!isDisposed) _validate();
    return _valueVersion;
  }

  @override
  @protected
  List<ListNotifierSingleMixin> get debugSources => _sources.sourceNotifiers;

  /// The common case first (subscribed and up to date): three field checks,
  /// small enough to inline into every read. The rest, with its try/catch
  /// (which keeps a function from being inlined), is [_validateSlow].
  @pragma('vm:prefer-inline')
  void _validate() {
    if (_subscribed && _state == _clean && !_computing) return;
    _validateSlow();
  }

  void _validateSlow() {
    if (_computing) {
      throw StateError('A Computed read its own value while computing it.');
    }
    if (_subscribed) {
      final state = _state;
      if (state == _clean) return;
      // Clean before it runs: a mark that arrives meanwhile is kept.
      _state = _clean;
      try {
        // Only maybe stale: recompute if a Computed source really changed
        // (checking it brings it up to date first). Plain sources are not
        // asked: one that changed would have marked it stale.
        if (state == _stale || !_hasRun || _sources.derivedChanged) {
          _recompute();
        }
      } catch (_) {
        _state = _stale;
        rethrow;
      }
      return;
    }
    final now = Notifier.currentGlobalVersion;
    if (_hasRun && _checkedAt == now) return;
    if (!_hasRun || _sources.changed) _recompute();
    _checkedAt = now;
  }

  void _recompute() {
    late T next;
    Object? error;
    StackTrace? stackTrace;
    _computing = true;
    try {
      next = fixedSources && _hasRun ? _runFixed() : _sources.track(_compute);
    } catch (e, st) {
      error = e;
      stackTrace = st;
    } finally {
      _computing = false;
    }
    final first = !_hasRun;
    _hasRun = true;
    if (error != null) {
      _error = error;
      _stackTrace = stackTrace;
      _bumpVersion();
      return;
    }
    final wasError = _error != null;
    _error = null;
    _stackTrace = null;
    if (first || wasError || !(equals?.call(_value, next) ?? _value == next)) {
      _value = next;
      _bumpVersion();
    }
  }

  T _runFixed() {
    var check = false;
    assert(() {
      check = debugCheckFixedSources;
      return true;
    }());
    if (!check) return _sources.runFixed(_compute);
    final before = _sources.sourceNotifiers;
    final result = _sources.track(_compute);
    final after = _sources.sourceNotifiers;
    // The same values, in any order (identity: Rx overrides ==).
    final seen = Set<Object>.identity()..addAll(before);
    final same = before.length == after.length && seen.containsAll(after);
    if (!same) {
      throw StateError(
        'A Computed(fixedSources: true) read different Rx values on a '
        'later run (${before.length} before, ${after.length} now). In '
        'release builds it would miss updates from the new ones: drop '
        'fixedSources, or make it read the same values every time.',
      );
    }
    return result;
  }

  /// A source changed (see [ReactiveDependent]). Nothing is computed here:
  /// the first mark since it was last up to date returns this, so the
  /// caller passes a "maybe" mark on to the `Computed`s that read it, and,
  /// if something listens to it, schedules [runScheduled] for when the
  /// change is fully applied.
  @override
  @protected
  ListNotifierSingleMixin? markStale(bool direct) {
    if (!_subscribed || isDisposed) return null;
    final was = _state;
    if (direct) {
      if (was == _stale) return null;
      _state = _stale;
    } else {
      if (was != _clean) return null;
      _state = _maybeStale;
    }
    if (was != _clean) return null; // already passed on and scheduled
    // Scheduled only on the step from up to date to stale, so almost never
    // twice before it runs (and a second run finds nothing new).
    if (listenersLength > 0) Notifier.instance.scheduleUnique(this);
    return this;
  }

  /// Brings it up to date and tells its listeners if the result changed.
  @override
  @protected
  void runScheduled() {
    if (isDisposed) return;
    try {
      _validate();
    } catch (_) {
      // Only a cycle gets here (compute errors are kept as the value). The
      // listener's read throws.
      _bumpVersion();
    }
    if (_valueVersion != _notifiedVersion) {
      _notifiedVersion = _valueVersion;
      notifyChange();
    }
  }

  bool get _hasSubscribers => listenersLength > 0 || dependentsLength > 0;

  void _wake() {
    try {
      _validate();
    } catch (_) {}
    _subscribed = true;
    _state = _clean;
    _sources.listenAsDependent(this);
    // Marked by every plain source from now on: only derived sources'
    // versions are needed (see TrackedSources.derivedChanged).
    _sources.recordVersions = false;
  }

  void _maybeSleep() {
    if (isDisposed || _hasSubscribers || !_subscribed) return;
    _sources.unlisten();
    _subscribed = false;
    _sources.recordVersions = true;
    // Not told about changes any more: check the sources on the next read.
    _checkedAt = -1;
  }

  @override
  Disposer addListener(BrookStateUpdate listener) {
    final first = listenersLength == 0;
    final wake = first && dependentsLength == 0;
    final remove = super.addListener(listener);
    if (wake) _wake();
    if (first) {
      // Listeners hear about changes from here on.
      try {
        _validate();
      } catch (_) {}
      _notifiedVersion = _valueVersion;
    }
    return () {
      remove();
      _maybeSleep();
    };
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    _maybeSleep();
  }

  @override
  @protected
  Disposer addDependent(ReactiveDependent dependent) {
    final wake = !_hasSubscribers;
    super.addDependent(dependent);
    if (wake) _wake();
    return () => removeDependent(dependent);
  }

  @override
  @protected
  void removeDependent(ReactiveDependent dependent) {
    super.removeDependent(dependent);
    _maybeSleep();
  }

  @override
  void dispose() {
    _sources.dispose();
    _subscribed = false;
    super.dispose();
  }

  @override
  String toString() => '$value';
}

/// What [effect] runs. It may return a `void Function()`: that cleanup runs
/// before the next run and on [Effect.dispose].
typedef EffectCallback = dynamic Function();

/// Runs [fn] now and again whenever an Rx or `Computed` it read changes.
///
/// ```dart
/// final stop = effect(() {
///   debugPrint('cart: ${items.length} items, total ${total.value}');
/// });
///
/// effect(() {
///   final sub = socket.listen(roomId.value);
///   return sub.cancel; // runs before the next run and on dispose
/// });
///
/// stop.dispose();
/// ```
///
/// - It follows what its last run read, like `Obx`.
/// - It runs synchronously, but after the change that triggered it is fully
///   applied: once per notify or `Brook.batch`, however many of its sources
///   changed, and always with up-to-date `Computed` values.
/// - Changes it makes are held until it returns (it runs inside a batch).
///   An effect that writes a value it reads loops; that is stopped with a
///   `StateError` after [Notifier.maxReactionRounds] rounds.
/// - An error on the first run is thrown here (and the effect is disposed);
///   later errors are reported with `FlutterError.reportError`.
///
/// Created inside a controller's `onInit` / `onReady`, it is disposed with the
/// controller (see [ReactiveOwner]); elsewhere, wrap it in `own(...)` or
/// call [Effect.dispose].
Effect effect(EffectCallback fn) => Effect(fn);

/// See [effect].
class Effect implements ScheduledReaction {
  Effect(this._fn) {
    _sources.listen(_notified);
    try {
      _run();
    } catch (_) {
      dispose();
      rethrow;
    }
    // Created inside a controller's onInit / onReady: disposed with it.
    ReactiveOwner.register(dispose);
  }

  final EffectCallback _fn;
  final _sources = TrackedSources();
  VoidCallback? _cleanup;
  bool _disposed = false;

  bool get isDisposed => _disposed;

  void _notified() {
    if (!_disposed) Notifier.instance.schedule(this);
  }

  @override
  void runScheduled() {
    // Skipped when nothing it read really changed since its last run (for
    // example two batched changes, the second of which it already saw).
    if (_disposed || !_sources.changed) return;
    try {
      _run();
    } catch (e, st) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: e,
          stack: st,
          library: 'brook_state',
          context: ErrorDescription('while running an effect'),
        ),
      );
    }
  }

  void _run() {
    Notifier.instance.batch(() {
      _runCleanup();
      if (_disposed) return;
      final result = _sources.track(_fn);
      if (result is VoidCallback) _cleanup = result;
    });
  }

  void _runCleanup() {
    final cleanup = _cleanup;
    _cleanup = null;
    if (cleanup != null) Notifier.instance.untrack(cleanup);
  }

  /// Stops it and runs its cleanup.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _sources.dispose();
    _runCleanup();
  }
}

/// The state of an async load as an Rx: [BrookStatus.loading], then
/// [BrookStatus.success] with the data or [BrookStatus.error].
///
/// ```dart
/// final rooms = RxFuture(() => api.fetchRooms());
///
/// Obx(() => rooms.when(
///   loading: () => const CircularProgressIndicator(),
///   success: (list) => RoomList(list),
///   error: (e) => Text('$e'),
/// ));
///
/// rooms.reload(); // keeps showing the old list (lastData) while loading
/// ```
///
/// Only the newest load counts: if [reload] is called again before an older
/// load finished, the older result is ignored, so a slow response can never
/// overwrite a newer one.
///
/// For loads that depend on other Rx values, are shared, cached or
/// refreshed, see [AsyncComputed] and [AsyncFamily].
class RxFuture<T> extends Rx<BrookStatus<T>> {
  /// Starts loading at once unless [lazy] is true (then call [reload]).
  RxFuture(this._load, {bool lazy = false}) : super(BrookStatus<T>.loading()) {
    if (!lazy) reload();
  }

  final Future<T> Function() _load;
  int _generation = 0;
  T? _lastData;
  StackTrace? _lastStackTrace;

  /// The data of the last successful load, also while a newer load runs or
  /// after it failed. Good for showing old content during a refresh.
  T? get lastData {
    reportRead();
    return _lastData;
  }

  /// The stack trace of the last failed load.
  StackTrace? get lastStackTrace => _lastStackTrace;

  /// Loads again. Completes when this load (or a newer one) is done; never
  /// throws, the error is in [value]. While it runs, [value] is a loading
  /// status that keeps the last data (`value.isRefreshing`), and a failure
  /// keeps it too (`value.data`).
  Future<void> reload() async {
    final generation = ++_generation;
    value = peek.toLoading();
    try {
      final data = await _load();
      if (generation != _generation || isDisposed) return;
      _lastData = data;
      value = BrookStatus<T>.success(data);
    } catch (e, st) {
      if (generation != _generation || isDisposed) return;
      _lastStackTrace = st;
      value = peek.toError(e, st);
    }
  }

  /// Builds from the current status; see [BrookStatusWhen.when]. Inside an
  /// `Obx`, subscribes it. Unlike there, a reload shows [loading] unless
  /// [skipLoadingOnRefresh] is true (the behavior before it existed).
  R when<R>({
    required R Function() loading,
    required R Function(T data) success,
    required R Function(Object error) error,
    R Function()? empty,
    bool skipLoadingOnRefresh = false,
    bool skipError = false,
  }) {
    return value.when(
      loading: loading,
      success: success,
      error: error,
      empty: empty,
      skipLoadingOnRefresh: skipLoadingOnRefresh,
      skipError: skipError,
    );
  }
}
