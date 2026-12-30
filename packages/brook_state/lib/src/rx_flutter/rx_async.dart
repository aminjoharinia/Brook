import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../rx/rx_types/rx_types.dart';
import '../simple/list_notifier.dart';
import '../simple/reactive_owner.dart';
import 'rx_notifier.dart';

/// Builders over a [BrookStatus], like Riverpod's `AsyncValue.when`.
extension BrookStatusWhen<T> on BrookStatus<T> {
  /// Builds from this status.
  ///
  /// - A refresh (loading while carrying data, [BrookStatus.isRefreshing])
  ///   keeps building [success] with the data unless [skipLoadingOnRefresh]
  ///   is false.
  /// - An error that carries data builds [error] unless [skipError] is true
  ///   (then [success] with the data from before).
  /// - [EmptyStatus] builds [empty], or [loading] if none is given.
  R when<R>({
    required R Function() loading,
    required R Function(T data) success,
    required R Function(Object error) error,
    R Function()? empty,
    bool skipLoadingOnRefresh = true,
    bool skipError = false,
  }) {
    return switch (this) {
      SuccessStatus(:final data) => success(data),
      LoadingStatus(hasData: true, :final data) when skipLoadingOnRefresh =>
        success(data as T),
      LoadingStatus() => loading(),
      ErrorStatus(hasData: true, :final data) when skipError => success(
        data as T,
      ),
      ErrorStatus(error: final e) => error(e),
      EmptyStatus() => empty != null ? empty() : loading(),
    };
  }

  /// Like [when], with only the cases you need; the others build [orElse].
  R maybeWhen<R>({
    R Function()? loading,
    R Function(T data)? success,
    R Function(Object error)? error,
    R Function()? empty,
    required R Function() orElse,
    bool skipLoadingOnRefresh = true,
    bool skipError = false,
  }) {
    return when(
      loading: loading ?? orElse,
      success: success ?? (_) => orElse(),
      error: error ?? (_) => orElse(),
      empty: empty ?? orElse,
      skipLoadingOnRefresh: skipLoadingOnRefresh,
      skipError: skipError,
    );
  }

  /// The same status with its data (also data carried by a loading or error
  /// status) passed through [transform]. If [transform] throws, an
  /// [ErrorStatus] with that error.
  BrookStatus<R> whenData<R>(R Function(T data) transform) {
    try {
      return switch (this) {
        SuccessStatus(:final data) => SuccessStatus<R>(transform(data)),
        LoadingStatus(hasData: true, :final data) => LoadingStatus<R>.withData(
          transform(data as T),
        ),
        LoadingStatus() => LoadingStatus<R>(),
        ErrorStatus(
          hasData: true,
          :final data,
          :final error,
          :final stackTrace,
        ) =>
          ErrorStatus<R>.withData(
            error,
            transform(data as T),
            stackTrace: stackTrace,
          ),
        ErrorStatus(:final error, :final stackTrace) => ErrorStatus<R>(
          error,
          stackTrace: stackTrace,
        ),
        EmptyStatus() => EmptyStatus<R>(),
      };
    } catch (e, st) {
      return ErrorStatus<R>(e, stackTrace: st);
    }
  }

  /// The data (also the data a loading or error status carries). Without
  /// data, an error status throws its error and any other a [StateError].
  T get requireData {
    final self = this;
    if (self.hasData) return self.data as T;
    if (self case ErrorStatus(:final error, :final stackTrace)) {
      Error.throwWithStackTrace(error, stackTrace ?? StackTrace.current);
    }
    throw StateError('requireData on a ${self.runtimeType} with no data.');
  }
}

/// What a loader of an [AsyncComputed] (or an [AsyncFamily]) is given: it
/// tells the load that it was replaced, so it can stop work nobody waits
/// for any more.
///
/// ```dart
/// final user = AsyncComputed((ref) async {
///   final token = CancelToken();
///   ref.onCancel(token.cancel);
///   return api.user(userId.value, cancelToken: token);
/// });
/// ```
final class AsyncRef {
  AsyncRef._();

  List<VoidCallback>? _onCancel;
  bool _cancelled = false;
  bool _done = false;

  /// Whether this load was replaced (by a newer load, an invalidate)
  /// or its owner was disposed. Its result will be ignored.
  bool get isCancelled => _cancelled;

  /// Runs [fn] when this load is cancelled (see [isCancelled]); at once if
  /// it already was. Not run for a load that finished.
  void onCancel(VoidCallback fn) {
    if (_cancelled) {
      fn();
    } else if (!_done) {
      (_onCancel ??= <VoidCallback>[]).add(fn);
    }
  }

  void _finish() {
    _done = true;
    _onCancel = null;
  }

  void _cancel() {
    if (_cancelled || _done) return;
    _cancelled = true;
    final callbacks = _onCancel;
    _onCancel = null;
    if (callbacks == null) return;
    for (final fn in callbacks) {
      try {
        fn();
      } catch (exception, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: exception,
            stack: stack,
            library: 'brook_state',
            context: ErrorDescription('while cancelling an async load'),
          ),
        );
      }
    }
  }
}

/// Async data derived from Rx values: a `Computed` whose compute is async.
/// Its value is the [BrookStatus] of the load.
///
/// ```dart
/// final userId = 1.obs;
/// final user = AsyncComputed((ref) => api.user(userId.value));
///
/// Obx(() => user.when(
///   loading: () => const Spinner(),
///   success: (u) => Text(u.name),
///   error: (e) => Text('$e'),
/// ));
///
/// userId.value = 2;      // reloads by itself
/// await user.reload();   // pull-to-refresh: keeps showing the old user
/// user.invalidate();     // reload now if shown, else on the next read
/// ```
///
/// - **Lazy.** Nothing loads until it is read ([value], [future], [when])
///   or listened to.
/// - **Tracks its sources.** The Rx values (and `Computed`s, and other
///   `AsyncComputed`s' [value] or [future]) read by the loader *before its
///   first `await`* are tracked; when one changes, it loads again (after
///   [debounce], if given). Read what the load depends on first:
///   `final id = userId.value; final u = await api.user(id);`.
/// - **Newest load wins.** A load replaced by a newer one is cancelled (see
///   [AsyncRef]) and its result ignored.
/// - **Keeps data on reload.** [reload] and [invalidate] keep the data
///   while loading ([BrookStatus.isRefreshing]) and when they fail. A reload
///   because a source changed starts from a plain loading status (the old
///   data belonged to other inputs) unless [keepPreviousData] is true.
/// - **Sleeps without listeners.** With nothing listening it holds no
///   subscriptions; it keeps its data, and the next read or listener
///   reloads only if a source changed meanwhile, it was invalidated, or the
///   data is older than [staleTime].
/// - **Retries.** A failed load is tried again up to [retries] times, after
///   [retryDelay] (200 ms, doubling, at most 10 s). A load that failed for
///   good is tried again when something listens after a time without
///   listeners (coming back to the screen); a plain read shows the error,
///   until [staleTime] has passed.
///
/// Created inside a controller's `onInit` / `onReady`, it is closed with the
/// controller; elsewhere, `own(...)` it or call [close].
class AsyncComputed<T> extends Rx<BrookStatus<T>> implements ScheduledReaction {
  AsyncComputed(
    this._loader, {
    this.debounce,
    this.staleTime,
    this.retries = 0,
    this.retryDelay,
    this.keepPreviousData = false,
  }) : assert(retries >= 0),
       super(LoadingStatus<T>()) {
    ReactiveOwner.register(() {
      if (!isDisposed) close();
    });
  }

  final Future<T> Function(AsyncRef ref) _loader;

  /// Waits this long after a source changed before loading again; another
  /// change meanwhile starts the wait over (search-as-you-type).
  final Duration? debounce;

  /// How long data counts as fresh. Stale data is kept and shown, and
  /// loaded again the next time it is read or listened to after a time
  /// without listeners (coming back to a screen). Null: fresh until a
  /// source changes or it is invalidated. An error goes stale the same way,
  /// with the data it kept.
  final Duration? staleTime;

  /// How many times a failed load is tried again before the error shows.
  final int retries;

  /// The wait before retry number `attempt` (from 0). Defaults to 200 ms,
  /// doubling each time, at most 10 s.
  final Duration Function(int attempt)? retryDelay;

  /// Whether a reload because a source changed keeps showing the data from
  /// before ([BrookStatus.isRefreshing]) instead of a plain loading status.
  final bool keepPreviousData;

  final _sources = TrackedSources();
  int _generation = 0;
  AsyncRef? _ref;
  bool _started = false;
  bool _dirty = false;

  /// Given data by [setData] before the loader ever ran, so what it reads
  /// is not known yet: loaded once when first listened to.
  bool _seeded = false;
  bool _listening = false;
  bool _loading = false;
  Timer? _debounceTimer;
  Timer? _staleTimer;
  List<Completer<T>>? _waiters;

  // Set by an AsyncFamily, to evict unused entries.
  VoidCallback? _onUsed;
  VoidCallback? _onUnused;

  /// The status of the load; starts it if it has not run yet (or reloads a
  /// sleeping one whose sources changed). Inside an `Obx`, subscribes it.
  @override
  BrookStatus<T> get value {
    _ensureFresh();
    return super.value;
  }

  /// Whether a load (or a wait before a retry) is in flight. Not tracked.
  bool get isLoading => _loading;

  /// Whether nothing listens to it. Not tracked.
  bool get isSleeping => !_listening;

  /// The data of the current load, when it is done: at once if it is
  /// already. Fails with the load's error. While a change of a source waits
  /// out its [debounce], that is the load to come. Tracked like [value], so a
  /// loader that reads another `AsyncComputed`'s future before its first
  /// `await` reloads when that one does:
  ///
  /// ```dart
  /// final feed = AsyncComputed((ref) async {
  ///   final token = auth.future; // tracked
  ///   return api.feed(await token);
  /// });
  /// ```
  Future<T> get future {
    reportRead();
    _ensureFresh();
    if (isDisposed) {
      return Future<T>.error(StateError('AsyncComputed was closed.'));
    }
    if (!_loading && _debounceTimer == null) {
      switch (peek) {
        case SuccessStatus(:final data):
          return Future<T>.value(data);
        case ErrorStatus(:final error, :final stackTrace):
          return Future<T>.error(error, stackTrace);
        case LoadingStatus() || EmptyStatus():
          break;
      }
    }
    final waiter = Completer<T>();
    (_waiters ??= <Completer<T>>[]).add(waiter);
    return waiter.future;
  }

  /// Builds from the current status; see [BrookStatusWhen.when]. Inside an
  /// `Obx`, subscribes it.
  R when<R>({
    required R Function() loading,
    required R Function(T data) success,
    required R Function(Object error) error,
    R Function()? empty,
    bool skipLoadingOnRefresh = true,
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

  /// Loads again now, keeping the data while it loads and if it fails.
  /// Completes when this load is done or replaced; never throws (the error
  /// is in [value]). Fits `RefreshIndicator(onRefresh: user.reload)`.
  Future<void> reload() {
    if (isDisposed) return Future<void>.value();
    return _load(keepData: true);
  }

  /// Marks the data out of date (after a mutation, say). Listened to: it
  /// reloads now, keeping the data meanwhile. Sleeping: on the next read or
  /// listener. Not loaded yet: nothing to do.
  void invalidate() {
    if (isDisposed || !_started) return;
    if (_listening) {
      _load(keepData: true);
    } else {
      _dirty = true;
    }
  }

  /// Sets the data without loading: an optimistic update, or data already
  /// known (a detail page seeded from a list). A load in flight still lands
  /// when it is done; follow with [invalidate] to confirm from the source.
  ///
  /// Data set before the first load is shown at once, and loaded once in
  /// the background when it is first listened to: only running the loader
  /// tells which Rx values it depends on.
  void setData(T data) {
    if (isDisposed) return;
    if (!_started) _seeded = true;
    _started = true;
    _dirty = false;
    value = SuccessStatus<T>(data);
    _completeWaiters(data);
    _startStaleTimer();
  }

  /// [_ensureFresh] for the first listener, which also needs the sources and
  /// tries a failed load again. A plain read does not: it would never get to
  /// show the error.
  void _ensureTracked() {
    final failed = !_loading && peek is ErrorStatus<T> && !_sources.changed;
    if (_seeded || failed) {
      _load(keepData: true);
    } else {
      _ensureFresh();
    }
  }

  void _ensureFresh() {
    if (_listening || isDisposed) return;
    if (!_started) {
      _load(keepData: false);
    } else if (_dirty) {
      _load(keepData: true);
    } else if (_sources.changed) {
      _load(keepData: keepPreviousData);
    }
  }

  Future<void> _load({required bool keepData}) {
    _started = true;
    _seeded = false;
    _dirty = false;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _staleTimer?.cancel();
    _staleTimer = null;
    _ref?._cancel();
    final ref = _ref = AsyncRef._();
    final generation = ++_generation;
    _loading = true;
    // Equal to the current status for the first load (it starts as a plain
    // loading status), so a first read during a build notifies no one.
    value = keepData ? peek.toLoading() : LoadingStatus<T>();
    return _run(generation, ref);
  }

  bool _replaced(int generation) => generation != _generation || isDisposed;

  Future<void> _run(int generation, AsyncRef ref) async {
    var attempt = 0;
    while (true) {
      try {
        final data = await _sources.track(() => _loader(ref));
        if (_replaced(generation)) return;
        _settle(ref);
        value = SuccessStatus<T>(data);
        // With a source changed since, they wait for the load after the
        // debounce.
        if (_debounceTimer == null) _completeWaiters(data);
        _startStaleTimer();
        _checkUnused();
        return;
      } catch (error, stackTrace) {
        if (_replaced(generation)) return;
        if (attempt < retries) {
          await Future<void>.delayed(_retryDelay(attempt++));
          if (_replaced(generation)) return;
          continue;
        }
        _settle(ref);
        value = peek.toError(error, stackTrace);
        if (_debounceTimer == null) _failWaiters(error, stackTrace);
        _startStaleTimer();
        _checkUnused();
        return;
      }
    }
  }

  Duration _retryDelay(int attempt) =>
      retryDelay?.call(attempt) ??
      Duration(milliseconds: math.min(200 << math.min(attempt, 16), 10000));

  void _settle(AsyncRef ref) {
    _loading = false;
    ref._finish();
    if (identical(_ref, ref)) _ref = null;
  }

  void _completeWaiters(T data) {
    final waiters = _waiters;
    _waiters = null;
    if (waiters == null) return;
    for (final waiter in waiters) {
      waiter.complete(data);
    }
  }

  void _failWaiters(Object error, StackTrace? stackTrace) {
    final waiters = _waiters;
    _waiters = null;
    if (waiters == null) return;
    for (final waiter in waiters) {
      waiter.completeError(error, stackTrace);
    }
  }

  void _startStaleTimer() {
    final staleTime = this.staleTime;
    if (staleTime == null) return;
    _staleTimer?.cancel();
    _staleTimer = Timer(staleTime, () {
      _staleTimer = null;
      _dirty = true;
    });
  }

  void _sourceChanged() {
    if (!isDisposed) Notifier.instance.schedule(this);
  }

  /// A source changed and the change is fully applied: load again.
  @override
  @protected
  void runScheduled() {
    // Skipped when nothing it read really changed since its last load (two
    // batched changes, the second of which undid the first).
    if (isDisposed || !_listening || !_sources.changed) return;
    final debounce = this.debounce;
    if (debounce == null) {
      _load(keepData: keepPreviousData);
      return;
    }
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () {
      _debounceTimer = null;
      if (!isDisposed) _load(keepData: keepPreviousData);
    });
  }

  void _wake() {
    _listening = true;
    _sources.listen(_sourceChanged);
    _onUsed?.call();
  }

  void _maybeSleep() {
    if (isDisposed || !_listening || subscribersLength > 0) return;
    _listening = false;
    _sources.unlisten();
    // A change waiting out its debounce is still a change of a source: the
    // next read or listener reloads. Now, if a [future] waits for it.
    final debouncing = _debounceTimer != null;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    if (debouncing && _waiters != null) _load(keepData: keepPreviousData);
    _checkUnused();
  }

  bool get _unused => !_listening && !_loading && !isDisposed;

  void _checkUnused() {
    if (_unused) _onUnused?.call();
  }

  @override
  Disposer addListener(BrookStateUpdate listener) {
    if (isDisposed) return super.addListener(listener);
    final wake = subscribersLength == 0;
    // Before subscribing: a status change here notifies no one (this may
    // run while an `Obx` builds).
    if (wake) _ensureTracked();
    final remove = super.addListener(listener);
    if (wake) _wake();
    return () {
      remove();
      _maybeSleep();
    };
  }

  @override
  void removeListener(VoidCallback listener) {
    if (isDisposed) return;
    super.removeListener(listener);
    _maybeSleep();
  }

  @override
  @protected
  Disposer addDependent(ReactiveDependent dependent) {
    final wake = !isDisposed && subscribersLength == 0;
    if (wake) _ensureTracked();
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
    if (isDisposed) return;
    _generation++;
    _ref?._cancel();
    _ref = null;
    _debounceTimer?.cancel();
    _staleTimer?.cancel();
    _sources.dispose();
    _listening = false;
    _loading = false;
    final waiters = _waiters;
    _waiters = null;
    if (waiters != null) {
      for (final waiter in waiters) {
        waiter.future.ignore();
        waiter.completeError(StateError('AsyncComputed was closed.'));
      }
    }
    super.dispose();
  }

  // Identity, not the status: a read in `==` / `hashCode` / `toString`
  // would start a load.
  @override
  // ignore: avoid_equals_and_hash_code_on_mutable_classes
  bool operator ==(Object o) => identical(this, o);

  @override
  // ignore: avoid_equals_and_hash_code_on_mutable_classes
  int get hashCode => identityHashCode(this);

  @override
  String toString() => 'AsyncComputed<$T>($peek)';
}

/// [AsyncComputed]s by key, cached, created on first use and evicted when
/// unused: Riverpod's `FutureProvider.family.autoDispose`, TanStack Query's
/// query cache.
///
/// ```dart
/// final users = AsyncFamily<int, User>((id, ref) => api.user(id));
///
/// Obx(() => users(id).when(
///   loading: () => const Spinner(),
///   success: (u) => Text(u.name),
///   error: (e) => Text('$e'),
/// ));
///
/// users.invalidate(id);   // after saving that user
/// users.setData(7, user); // seed from a list you already have
/// ```
///
/// - `users(key)` gives the entry for [key], creating it if needed. Keys
///   need `==` and `hashCode`; records work: `AsyncFamily<(int, int), Page>`.
/// - An entry nothing listens to, with no load in flight, is evicted after
///   [cacheTime]; coming back within it shows the cached data at once.
/// - With [maxSize], the least recently used unused entries are evicted
///   once there are more.
/// - Each entry tracks its own sources like an [AsyncComputed]: a loader
///   that reads `locale.value` before its first `await` reloads every
///   entry in use when the locale changes.
///
/// Get entries through the family each time rather than keeping one: an
/// evicted entry is closed.
///
/// Created inside a controller's `onInit` / `onReady`, it is disposed with
/// the controller; elsewhere, call [dispose].
class AsyncFamily<K, T> {
  AsyncFamily(
    this._loader, {
    this.cacheTime = const Duration(minutes: 5),
    this.staleTime,
    this.debounce,
    this.retries = 0,
    this.retryDelay,
    this.keepPreviousData = false,
    this.maxSize,
  }) : assert(maxSize == null || maxSize > 0) {
    ReactiveOwner.register(dispose);
  }

  final Future<T> Function(K key, AsyncRef ref) _loader;

  /// How long an unused entry is kept (nothing listens, no load in flight).
  final Duration cacheTime;

  /// See [AsyncComputed.staleTime].
  final Duration? staleTime;

  /// See [AsyncComputed.debounce].
  final Duration? debounce;

  /// See [AsyncComputed.retries].
  final int retries;

  /// See [AsyncComputed.retryDelay].
  final Duration Function(int attempt)? retryDelay;

  /// See [AsyncComputed.keepPreviousData].
  final bool keepPreviousData;

  /// At most this many entries; the least recently used unused ones go
  /// first. Entries in use are never evicted for it.
  final int? maxSize;

  final _entries = <K, AsyncComputed<T>>{};
  final _timers = <K, Timer>{};
  bool _disposed = false;

  bool get isDisposed => _disposed;

  /// The entry for [key], created if there is none (it loads when read).
  AsyncComputed<T> call(K key) {
    if (_disposed) throw StateError('AsyncFamily used after dispose().');
    final existing = _entries[key];
    if (existing != null) {
      if (maxSize != null) {
        // Most recently used last.
        _entries.remove(key);
        _entries[key] = existing;
      }
      return existing;
    }
    // Owned by the family, not by a controller being initialized.
    final entry = ReactiveOwner.untracked(
      () => AsyncComputed<T>(
        (ref) => _loader(key, ref),
        debounce: debounce,
        staleTime: staleTime,
        retries: retries,
        retryDelay: retryDelay,
        keepPreviousData: keepPreviousData,
      ),
    );
    entry._onUsed = () => _timers.remove(key)?.cancel();
    entry._onUnused = () => _scheduleEviction(key, entry);
    _entries[key] = entry;
    // Created and never read would otherwise stay forever.
    _scheduleEviction(key, entry);
    _trim();
    return entry;
  }

  /// The entry for [key] if there is one; never creates one.
  AsyncComputed<T>? cached(K key) => _entries[key];

  bool containsKey(K key) => _entries.containsKey(key);

  /// The keys of the entries, least recently created (or, with [maxSize],
  /// used) first.
  Iterable<K> get keys => _entries.keys;

  int get length => _entries.length;

  /// Reloads the entry for [key] now (keeping its data), if there is one.
  Future<void> reload(K key) => _entries[key]?.reload() ?? Future<void>.value();

  /// See [AsyncComputed.invalidate]. No entry: nothing to do.
  void invalidate(K key) => _entries[key]?.invalidate();

  /// Invalidates every entry whose key passes [test].
  void invalidateWhere(bool Function(K key) test) {
    for (final entry in _entries.entries.toList()) {
      if (test(entry.key)) entry.value.invalidate();
    }
  }

  /// Invalidates every entry.
  void invalidateAll() => invalidateWhere((_) => true);

  /// Sets the data of [key] without loading, creating the entry if needed.
  /// See [AsyncComputed.setData].
  void setData(K key, T data) => call(key).setData(data);

  /// Closes and drops the entry for [key] now, even if it is in use.
  void evict(K key) {
    _timers.remove(key)?.cancel();
    _entries.remove(key)?.close();
  }

  /// Closes and drops every entry.
  void clear() {
    for (final key in _entries.keys.toList()) {
      evict(key);
    }
  }

  void _scheduleEviction(K key, AsyncComputed<T> entry) {
    if (_disposed) return;
    _timers.remove(key)?.cancel();
    _timers[key] = Timer(cacheTime, () {
      _timers.remove(key);
      // Back in use or loading: it schedules again once unused.
      if (identical(_entries[key], entry) && entry._unused) evict(key);
    });
  }

  void _trim() {
    final maxSize = this.maxSize;
    if (maxSize == null || _entries.length <= maxSize) return;
    final keys = _entries.keys.toList();
    // Never the newest (just created or used).
    for (var i = 0; i < keys.length - 1 && _entries.length > maxSize; i++) {
      if (_entries[keys[i]]!._unused) evict(keys[i]);
    }
  }

  /// Closes every entry. The family cannot be used afterwards.
  void dispose() {
    if (_disposed) return;
    clear();
    _disposed = true;
  }
}
