import 'package:brook_core/brook_core.dart';
import 'package:flutter/foundation.dart';

import '../rx_flutter/rebuild_trace.dart';
import '../simple/list_notifier.dart';
import 'lifecycle.dart';

/// How an entry makes its instance.
enum DependencyKind {
  /// Registered with an instance (`Dep.put`).
  instance,

  /// Built on the first read and kept (`Dep.register`, or a handle's first
  /// read). After a `delete` the builder stays, so the next read builds a
  /// new one.
  lazy,
}

/// One registration in a [BrookScope].
class DependencyEntry<S> {
  DependencyEntry._(
    this.scope,
    this.key,
    this.kind, {
    this.builder,
    S? instance,
    bool created = false,
    this.permanent = false,
  }) : _instance = instance, // ignore: prefer_initializing_formals
       _created = created; // ignore: prefer_initializing_formals

  /// The scope the entry is registered in.
  final BrookScope scope;

  /// The `Dep` handle it is registered under.
  final Object key;
  final DependencyKind kind;
  final S Function()? builder;

  /// Kept by `delete` unless forced.
  final bool permanent;

  S? _instance;
  bool _created;

  /// Whether the instance exists (always for [DependencyKind.instance]).
  bool get isCreated => _created;

  /// The instance, if created.
  S? get instance => _instance;

  /// The instance, built (and started) if needed.
  S resolve() {
    if (kind == DependencyKind.lazy && !_created) {
      // Untracked: what the constructor reads is not read by the `Obx` or
      // `Computed` that happens to make it first (nor is what onInit and
      // onClose read, below).
      final built = BrookScope._making(
        () => scope.run(builder!),
        (built) => built,
      );
      _instance = built;
      _created = true;
      BrookScope._start(built);
    }
    return _instance as S;
  }

  /// Closes the instance. A lazy entry keeps its builder unless [force];
  /// an instance entry is removed. False when the entry is [permanent] or
  /// a `BrookService` and [force] is false.
  bool delete({bool force = false}) {
    if (!force) {
      if (permanent) {
        Brook.log('"$key" is permanent; delete it with force: true.');
        return false;
      }
      if (_created && _instance is BrookServiceMixin) {
        Brook.log('"$key" is a BrookService; delete it with force: true.');
        return false;
      }
    }
    final created = _created;
    final old = _instance;
    if (kind == DependencyKind.lazy && !force) {
      _instance = null;
      _created = false;
    } else {
      scope._entries.remove(key);
    }
    if (created) BrookScope._close(old, key);
    return true;
  }

  @override
  String toString() => 'DependencyEntry($key, ${kind.name}, ${scope.name})';
}

/// A dependency container. The [root] scope lives as long as the app;
/// child scopes (a page's bindings, a `DependencyScope` widget) close with
/// what owns them.
///
/// `Dep.register` / `Dep.put` register in [current]: the scope whose [run]
/// is executing (a page's bindings run inside the page's scope), the root
/// otherwise. `Dep.of(context)` looks from the context's scope through its
/// parents to the root ([entryOf]).
class BrookScope {
  BrookScope._root() : parent = null, name = 'root';

  /// A child scope of [parent] (default: the root). It's open until
  /// [close].
  BrookScope({this.name, BrookScope? parent}) : parent = parent ?? root {
    _open.add(this);
  }

  /// The app's scope.
  static final BrookScope root = BrookScope._root();

  static final List<BrookScope> _open = [];
  static final List<BrookScope> _registering = [];

  /// Where `Dep.register` / `Dep.put` register now.
  static BrookScope get current =>
      _registering.isEmpty ? root : _registering.last;

  /// The open child scopes, oldest first.
  static List<BrookScope> get openScopes => List.unmodifiable(_open);

  final BrookScope? parent;

  /// For logs (a page's name, say).
  final String? name;

  final _entries = <Object, DependencyEntry<dynamic>>{};
  bool _closed = false;

  bool get isClosed => _closed;

  /// The registrations of this scope, oldest first.
  Iterable<DependencyEntry<dynamic>> get entries => _entries.values;

  /// Runs [body] with this scope as [current].
  T run<T>(T Function() body) {
    _registering.add(this);
    try {
      return body();
    } finally {
      _registering.removeLast();
    }
  }

  // -------------------------------------------------------------------
  // Registering

  /// Registers [instance] under [key] and starts it (`onInit`). One already
  /// registered under [key] in this scope is closed and replaced.
  S putAt<S>(Object key, S instance, {bool permanent = false}) {
    _checkOpen();
    final old = _entries[key];
    if (old != null) {
      if (old._created && identical(old._instance, instance)) return instance;
      Brook.log('"$key" was registered; the new instance replaces it.');
      _entries.remove(key);
      if (old._created) _close(old._instance, key);
    }
    _entries[key] = DependencyEntry<S>._(
      this,
      key,
      DependencyKind.instance,
      instance: instance,
      created: true,
      permanent: permanent,
    );
    _start(instance);
    return instance;
  }

  /// Registers [builder] under [key], called on the first read. Ignored
  /// when [key] is already registered in this scope.
  void lazyPutAt<S>(
    Object key,
    S Function() builder, {
    bool permanent = false,
  }) {
    _checkOpen();
    if (_entries.containsKey(key)) {
      Brook.log('"$key" is already registered; ignored.');
      return;
    }
    _entries[key] = DependencyEntry<S>._(
      this,
      key,
      DependencyKind.lazy,
      builder: builder,
      permanent: permanent,
    );
  }

  // -------------------------------------------------------------------
  // Finding

  /// The entry registered in this scope only.
  DependencyEntry<dynamic>? local(Object key) => _entries[key];

  /// The entry for [key] in this scope or its parents (an override first).
  DependencyEntry<dynamic>? entryOf(Object key) {
    if (_overrides._entries.isNotEmpty) {
      final o = _overrides._entries[key];
      if (o != null) return o;
    }
    for (BrookScope? s = this; s != null; s = s.parent) {
      final e = s._entries[key];
      if (e != null) return e;
    }
    return null;
  }

  /// The entry a context-free read (`handle()`) uses: an override, the
  /// open child scopes newest first, then the root.
  static DependencyEntry<dynamic>? lookup(Object key) {
    if (_overrides._entries.isNotEmpty) {
      final o = _overrides._entries[key];
      if (o != null) return o;
    }
    for (var i = _open.length - 1; i >= 0; i--) {
      final e = _open[i]._entries[key];
      if (e != null) return e;
    }
    return root._entries[key];
  }

  // -------------------------------------------------------------------
  // Closing

  /// Closes every instance of this scope (newest first, `permanent` and
  /// services too), then removes it. Closing the root clears it; it stays
  /// usable.
  ///
  /// An `onClose` that throws does not keep the others open: its error is
  /// thrown once everything is closed (further ones are reported with
  /// `FlutterError.reportError`).
  void close() {
    if (_closed) return;
    _runAll([
      for (final e in _entries.values.toList().reversed)
        () => e.delete(force: true),
      () {
        _entries.clear();
        if (identical(this, root) || identical(this, _overrides)) return;
        _closed = true;
        _open.remove(this);
      },
    ]);
  }

  /// Runs every one of [steps], then throws the first error, if any.
  static void _runAll(List<void Function()> steps) {
    (Object, StackTrace)? first;
    for (final step in steps) {
      try {
        step();
      } catch (error, stack) {
        if (first == null) {
          first = (error, stack);
          continue;
        }
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'brook_state',
            context: ErrorDescription('while closing a BrookScope'),
          ),
        );
      }
    }
    if (first != null) Error.throwWithStackTrace(first.$1, first.$2);
  }

  /// Closes the open child scopes (newest first), then empties the root
  /// and drops the overrides. Errors: see [close].
  static void resetAll() {
    _runAll([
      for (final s in _open.reversed.toList()) s.close,
      () {
        _open.clear();
        _registering.clear();
      },
      root.close,
      clearOverrides,
    ]);
  }

  // -------------------------------------------------------------------
  // Overrides (tests)

  static final BrookScope _overrides = BrookScope._detached('overrides');

  BrookScope._detached(this.name) : parent = null;

  /// Makes every read of [key] return [instance], whatever is registered,
  /// until [clearOverrides] or `Brook.reset()`. For tests.
  static S overrideAt<S>(Object key, S instance) =>
      _overrides.putAt<S>(key, instance);

  /// Drops the overrides, closing the instances they started.
  static void clearOverrides() => _overrides.close();

  /// Whether any override is in place.
  static bool get hasOverrides => _overrides._entries.isNotEmpty;

  // -------------------------------------------------------------------

  /// Runs [body], which builds or starts an instance, untracked. Debug builds
  /// note the values created meanwhile as the instance's, for
  /// `Brook.traceRebuildsOnly`.
  static R _making<R>(R Function() body, Object? Function(R result) instance) {
    Object? made;
    assert(RebuildTracer.making());
    try {
      final result = Notifier.instance.untrack(body);
      made = instance(result);
      return result;
    } finally {
      assert(RebuildTracer.made(made));
    }
  }

  static void _start(Object? instance) {
    if (instance is BrookLifeCycleMixin && !instance.initialized) {
      _making(instance.onStart, (_) => instance);
      Brook.log('Instance "${instance.runtimeType}" has been initialized');
    }
  }

  static void _close(Object? instance, Object key) {
    if (instance is BrookLifeCycleMixin) {
      Notifier.instance.untrack(instance.onDelete);
      Brook.log('"$key" onDelete() called');
    }
  }

  void _checkOpen() {
    if (_closed) {
      throw StateError('The scope ${name ?? ''} is closed.');
    }
  }

  @override
  String toString() => 'BrookScope(${name ?? 'unnamed'}, ${_entries.length})';
}
