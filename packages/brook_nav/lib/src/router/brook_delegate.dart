import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'package:brook_state/brook_state.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

import '../routing/nav_queue.dart';

/// The router delegate: keeps the navigation history as a [NavStack] and
/// shows it in a [Navigator].
///
/// Every navigation goes through one queue, so the stack changes in call
/// order even when a redirect is asynchronous. A navigation that needs no
/// asynchronous work changes the stack before the call returns.
///
/// The router configuration is the address (`Uri`) of the top entry.
class BrookDelegate extends RouterDelegate<Uri>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<Uri>, BrookNavigation {
  factory BrookDelegate.createDelegate({
    BrookPage<dynamic>? notFoundRoute,
    List<BrookPage> pages = const [],
    List<NavigatorObserver>? navigatorObservers,
    TransitionDelegate<dynamic>? transitionDelegate,
    PopMode backButtonPopMode = PopMode.history,
    PreventDuplicateHandlingMode preventDuplicateHandlingMode =
        PreventDuplicateHandlingMode.reorderRoutes,
    GlobalKey<NavigatorState>? navigatorKey,
    BrookRedirect? redirect,
  }) {
    return BrookDelegate(
      redirect: redirect,
      notFoundRoute: notFoundRoute,
      navigatorObservers: navigatorObservers,
      transitionDelegate: transitionDelegate,
      backButtonPopMode: backButtonPopMode,
      preventDuplicateHandlingMode: preventDuplicateHandlingMode,
      pages: pages,
      navigatorKey: navigatorKey,
    );
  }

  BrookDelegate({
    BrookPage? notFoundRoute,
    this.navigatorObservers,
    this.transitionDelegate,
    this.backButtonPopMode = PopMode.history,
    this.preventDuplicateHandlingMode =
        PreventDuplicateHandlingMode.reorderRoutes,
    this.pickPagesForRootNavigator,
    this.restorationScopeId,
    bool showHashOnUrl = true,
    GlobalKey<NavigatorState>? navigatorKey,
    this.redirect,
    required List<BrookPage> pages,
  }) : navigatorKey = navigatorKey ?? GlobalKey<NavigatorState>(),
       notFoundRoute = notFoundRoute ??= BrookPage(
         name: '/404',
         page: () =>
             const Scaffold(body: Center(child: Text('Route not found'))),
       ) {
    // Hash URLs (`/#/Home`) are Flutter's default, so nothing is changed
    // unless path URLs are asked for. That only works before runApp; see
    // setUrlStrategy().
    if (!showHashOnUrl && kIsWeb) setUrlStrategy();
    addPages([...pages, notFoundRoute]);
    Brook.log('BrookDelegate is created !');
  }

  final PopMode backButtonPopMode;

  /// Runs before every navigation to an address, the first one (the
  /// address the app opens at) included, ahead of the pages' own
  /// [BrookPage.redirect]. Not run for `Brook.to(() => Page())` pages.
  ///
  /// `BrookApp(redirect: ...)` sets it, also on a delegate the app passed
  /// in, unless that one has its own.
  BrookRedirect? redirect;

  /// Not used for pages: each page has its own
  /// [BrookPage.preventDuplicateHandlingMode].
  final PreventDuplicateHandlingMode preventDuplicateHandlingMode;

  final BrookPage notFoundRoute;

  final List<NavigatorObserver>? navigatorObservers;

  /// Logs page changes and overlays. Always on; apps don't need to add an
  /// observer.
  final _reports = BrookObserver();

  final _top = _TopRouteObserver();

  /// The navigator's top route: a page, or a dialog or sheet over it.
  /// Null before the navigator is built.
  Route<dynamic>? get topRoute => _top.route;

  final TransitionDelegate<dynamic>? transitionDelegate;

  /// Picks the root navigator's pages from the stack, instead of the
  /// default (see [BrookPage.participatesInRootNavigator]).
  final Iterable<BrookPage> Function(NavStack stack)? pickPagesForRootNavigator;

  @override
  GlobalKey<NavigatorState> navigatorKey;

  /// The restoration id of the root navigator, for what the pages keep: a
  /// scroll position, say. Has a default when [savesHistory] is true.
  final String? restorationScopeId;

  /// Whether the history is saved, to be there again when the system closed
  /// the app. `BrookApp` sets it when it has a `restorationScopeId`.
  bool savesHistory = false;

  // ---------------------------------------------------------------------
  // Route table

  final _pages = <BrookPage>[];
  RouteTable _table = RouteTable(const []);

  /// The registered pages, children flattened to their full paths.
  RouteTable get routeTable => _table;

  List<BrookPage> get registeredRoutes => _table.routes;

  /// Registers more pages. The table is rebuilt; navigation never changes it.
  void addPages(List<BrookPage> getPages) {
    _pages.addAll(getPages);
    _table = RouteTable(_pages);
  }

  void clearRouteTree() {
    _pages.clear();
    _table = RouteTable(const []);
  }

  void addPage(BrookPage getPage) => addPages([getPage]);

  void removePage(BrookPage getPage) {
    _pages.remove(getPage);
    _table = RouteTable(_pages);
  }

  // ---------------------------------------------------------------------
  // Stack

  NavStack _stack = NavStack();
  final _queue = NavQueue();

  /// The navigation history, bottom first.
  NavStack get stack => _stack;

  T arguments<T>() => _stack.top?.arguments as T;

  Map<String, String> get parameters => _stack.top?.match.parameters ?? {};

  PageSettings? get pageSettings => _stack.top?.settings;

  bool get canBack => _stack.canPop;

  bool _wasBack = false;
  String _removed = '';

  /// Where the app is, read from the stack and the open overlays.
  ///
  /// `current` is the path of the top page (inside nested pages too),
  /// `previous` the one under it, `args` the top page's arguments.
  Routing get routing {
    final top = _stack.top;
    return Routing(
      current: top?.name ?? '',
      previous: _stack.below?.name ?? '',
      args: top?.arguments,
      removed: _removed,
      route: topRoute,
      isBack: _wasBack,
      isDialog: BrookOverlays.dialogs > 0,
      isBottomSheet: BrookOverlays.bottomSheets > 0,
    );
  }

  /// Puts [next] in place, completes the entries that left it and tells
  /// the router.
  ///
  /// [popped] (the old top) completes with [popResult]; the other entries
  /// that left, and [created] entries that never made it onto the stack,
  /// complete with null. [deferred] is left alone: its route is completing
  /// it with the value it was popped with.
  void _commit(
    NavStack next, {
    NavEntry? popped,
    Object? popResult,
    NavEntry? created,
    NavEntry? deferred,
    bool notify = true,
  }) {
    final previous = _stack;
    if (savesHistory) next = _withRestorationIds(next);
    _stack = next;
    final kept = {for (final e in next.entries) e.token};
    final before = {for (final e in previous.entries) e.token};
    _wasBack =
        previous.top != null &&
        !kept.contains(previous.top!.token) &&
        next.top != null &&
        before.contains(next.top!.token);
    _removed = '';
    for (final e in previous.entries) {
      if (kept.contains(e.token)) continue;
      if (!identical(e, previous.top)) _removed = e.name;
      if (identical(e.token, deferred?.token)) continue;
      e.complete(identical(e.token, popped?.token) ? popResult : null);
    }
    if (created != null && !kept.contains(created.token)) created.complete();
    for (final e in previous.entries) {
      if (!kept.contains(e.token)) _call(e.page.onLeave, e);
    }
    for (final e in next.entries) {
      if (!before.contains(e.token)) _call(e.page.onEnter, e);
    }
    final newTop = next.top;
    final oldTop = previous.top;
    if (!_platformChange &&
        newTop != null &&
        oldTop != null &&
        !before.contains(newTop.token) &&
        kept.contains(oldTop.token) &&
        newTop.location == oldTop.location) {
      // A page pushed at the address already shown: the router would
      // replace the browser's history entry, as the address didn't change.
      _pushHistoryEntry = true;
    }
    _platformChange = false;
    if (notify) _notify();
  }

  void _call(BrookPageCallback? callback, NavEntry entry) {
    if (callback == null) return;
    try {
      callback(entry.match);
    } catch (e, s) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: e,
          stack: s,
          library: 'brook_nav',
          context: ErrorDescription(
            'while calling onEnter / onLeave of ${entry.location}',
          ),
        ),
      );
    }
  }

  bool _notifyScheduled = false;

  /// Set by [setNewRoutePath]: the platform asked for this change (browser
  /// back / forward, a typed URL), so the router must not add a history
  /// entry for it.
  bool _platformChange = false;

  /// Set by [_commit] when the next report must add a browser history
  /// entry although the address is the same.
  bool _pushHistoryEntry = false;

  /// Tells the router, or, while a frame is being built (a navigation
  /// called from a build method), right after that frame.
  void _notify() {
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      _tellRouter();
      return;
    }
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _notifyScheduled = false;
      _tellRouter();
    });
  }

  void _tellRouter() {
    final push = _pushHistoryEntry;
    _pushHistoryEntry = false;
    final context = push ? navigatorKey.currentContext : null;
    if (context != null && Router.maybeOf(context) != null) {
      Router.navigate(context, notifyListeners);
    } else {
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------
  // Browser history

  /// Tells this delegate's history ids from a previous run of the app (a
  /// reloaded web page keeps its history states).
  final String _session = DateTime.now().microsecondsSinceEpoch.toRadixString(
    36,
  );
  int _lastHistoryId = 0;
  final _historyIds = Expando<int>('history id');

  int _idOf(NavEntry entry) => _historyIds[entry.token] ??= ++_lastHistoryId;

  String _historyId(NavEntry entry) => '$_session:${_idOf(entry)}';

  Object? _arrivedHistoryState;
  String _initialRoute = '/';

  /// The state the router stores with the top page's address in the
  /// browser history: which entry of the stack it is, so that browser back /
  /// forward finds that page even when another one has the same address.
  /// Null when [configuration] isn't the top page's address.
  Object? historyStateFor(Uri configuration) {
    final top = _stack.top;
    if (top == null || top.match.uri != configuration) return null;
    return <String, Object?>{
      'brook': _historyId(top),
      if (savesHistory) ...{'stack': _saveStack(), 'lastId': _lastHistoryId},
    };
  }

  /// Called by [BrookInformationParser] with the state the platform gave
  /// with the address it's about to open (see [historyStateFor]); used by
  /// the next [setNewRoutePath] or [setRestoredRoutePath]. The latter opens
  /// [initialRoute] when no page of the history can be restored.
  void historyStateArrived(Object? state, {String initialRoute = '/'}) {
    _arrivedHistoryState = state;
    _initialRoute = initialRoute;
  }

  NavEntry? _entryOfHistoryState(Object? state, Uri configuration) {
    if (state is! Map) return null;
    final id = state['brook'];
    if (id is! String) return null;
    for (final e in _stack.entries.reversed) {
      if (_historyIds[e.token] != null &&
          _historyId(e) == id &&
          e.match.uri == configuration) {
        return e;
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------
  // State restoration

  /// Each page keeps its own state (`restorationId:` of a list, say) under an
  /// id that is the same when the history is restored.
  NavStack _withRestorationIds(NavStack stack) => NavStack([
    for (final e in stack.entries)
      e.page.restorationId != null
          ? e
          : e.withRestorationId('page ${_idOf(e)}'),
  ]);

  /// What [_saved] gave for an entry: arguments are saved once.
  final _savedEntries = Expando<List<Object?>>('saved entries');

  /// The history as text, bottom first, up to the first entry that cannot be
  /// built again. Text, since the platform is told it as JSON.
  String _saveStack() {
    final saved = <String>[];
    for (final entry in _stack.entries) {
      final [text as String?] = _savedEntries[entry.token] ??= [_saved(entry)];
      if (text == null) break;
      saved.add(text);
    }
    return '[${saved.join(',')}]';
  }

  /// [entry] as JSON: its id, its address and its arguments. Null when it
  /// cannot be built again from these.
  String? _saved(NavEntry entry) {
    final page = entry.page;
    final registered = _table.match(entry.location).page ?? notFoundRoute;
    if (!identical(registered.page, page.page)) {
      Brook.log(
        '${entry.location} will not be restored: it is not in getPages',
      );
      return null;
    }
    final arguments = entry.arguments;
    final restorable = page.restorableArguments;
    if (restorable != null && restorable.accepts(arguments)) {
      try {
        return jsonEncode([
          _idOf(entry),
          entry.location,
          restorable.saveAny(arguments),
          true,
        ]);
      } catch (e, s) {
        _restorationFailed('saving the arguments of ${entry.location}', e, s);
        return null;
      }
    }
    final plain =
        arguments == null ||
        arguments is String ||
        arguments is bool ||
        (arguments is num && arguments.isFinite);
    if (!plain) {
      Brook.log(
        '${entry.location} will not be restored: its page needs '
        'restorableArguments for a ${arguments.runtimeType}',
      );
      return null;
    }
    return jsonEncode([_idOf(entry), entry.location, arguments, false]);
  }

  void _restorationFailed(String what, Object error, StackTrace stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'brook_nav',
        context: ErrorDescription('while $what for state restoration'),
      ),
    );
  }

  /// Opens the saved history again when the system closed the app. Each page
  /// goes through the redirects, as when it was opened: one that is sent
  /// elsewhere is the last, and one that is stopped is left out with those
  /// above it. Without any page left, the app starts at its first address.
  @override
  Future<void> setRestoredRoutePath(Uri configuration) {
    final state = _arrivedHistoryState;
    final text = state is Map ? state['stack'] : null;
    // Never over pages that are already open.
    if (text is! String || !_stack.isEmpty) {
      return setNewRoutePath(configuration);
    }
    _arrivedHistoryState = null;
    // Flutter still has what the pages that are left out had kept, under their
    // ids: no other page may get one of these.
    _lastHistoryId = (state as Map)['lastId'] as int;
    final initialRoute = Uri.parse(_initialRoute);
    final result = _queue.runCancellable<NavStack>(
      () => _reopen(jsonDecode(text) as List<Object?>, 0, NavStack()),
      (stack) {
        if (stack != null && !stack.isEmpty) _commit(stack);
        return stack;
      },
    );
    Future<void> orInitialRoute(NavStack? _) => _stack.isEmpty
        ? setNewRoutePath(initialRoute)
        : SynchronousFuture<void>(null);
    return result is Future<NavStack?>
        ? result.then(orInitialRoute)
        : orInitialRoute(result);
  }

  /// [stack] with the entries of [saved] from [index] on.
  FutureOr<NavStack> _reopen(List<Object?> saved, int index, NavStack stack) {
    for (var i = index; i < saved.length; i++) {
      final [id as int, location as String, Object? data, custom as bool] =
          saved[i]! as List<Object?>;
      var arguments = data;
      if (custom) {
        try {
          arguments = _table
              .match(location)
              .page!
              .restorableArguments!
              .restore(data);
        } catch (e, s) {
          // Of an older version of the app, perhaps.
          _restorationFailed('reading the arguments of $location', e, s);
          return stack;
        }
      }
      // Whether the page is the one that was asked for, so more can follow.
      bool add(NavEntry? entry) {
        if (entry == null) return false;
        if (entry.location == location) _historyIds[entry.token] = id;
        stack = stack.add(entry, preventDuplicates: false);
        return entry.location == location;
      }

      final entry = _resolve<dynamic>(location, arguments: arguments);
      if (entry is Future<NavEntry?>) {
        return entry.then(
          (entry) => add(entry) ? _reopen(saved, i + 1, stack) : stack,
        );
      }
      if (!add(entry)) return stack;
    }
    return stack;
  }

  /// Runs [change] in the queue, synchronously when it's idle.
  FutureOr<void> _change(void Function() change) => _queue.run<void>(change);

  /// Resolves [target], then applies [apply] to the stack, in the queue.
  ///
  /// With [resets] (offAll, offAllNamed), navigations still waiting for a
  /// redirect are cancelled (their futures complete with null), so this one
  /// does not wait for them.
  FutureOr<NavEntry?> _navigate(
    FutureOr<NavEntry?> Function() target,
    NavStack Function(NavStack stack, NavEntry entry) apply, {
    bool resets = false,
    bool notify = true,
    bool popsTop = false,
    Object? popResult,
  }) {
    if (resets) _queue.cancelAll();
    return _queue.runCancellable<NavEntry>(target, (entry) {
      if (entry == null) return null;
      final top = _stack.top;
      _commit(
        apply(_stack, entry),
        created: entry,
        popped: popsTop ? top : null,
        popResult: popResult,
        notify: notify,
      );
      return entry;
    });
  }

  /// The future of the entry [navigation] ends up adding.
  Future<T?> _result<T>(FutureOr<NavEntry?> navigation) {
    Future<T?> of(NavEntry? e) =>
        e == null ? Future<T?>.value() : e.result.then((r) => r as T?);
    if (navigation is Future<NavEntry?>) return navigation.then(of);
    return of(navigation);
  }

  // ---------------------------------------------------------------------
  // Resolving addresses

  /// Matches [location] and runs the redirects: the app's [redirect],
  /// then the matched page's and its parents' ([RouteMatch.redirects]).
  /// Null when a redirect stopped the navigation. An unknown address no
  /// redirect sends elsewhere gives the [notFoundRoute] entry.
  FutureOr<NavEntry?> _resolve<T>(
    String location, {
    Object? arguments,
    int hops = 0,
  }) {
    final match = _table.match(location);
    final request = NavRequest(
      match,
      arguments: arguments,
      from: _stack.top?.location,
    );
    final redirects = [?redirect, ...match.redirects];
    return _runRedirects<T>(request, redirects, 0, hops);
  }

  FutureOr<NavEntry?> _runRedirects<T>(
    NavRequest request,
    List<BrookRedirect> redirects,
    int index,
    int hops,
  ) {
    for (var i = index; i < redirects.length; i++) {
      final FutureOr<String?> to;
      try {
        to = redirects[i](request);
      } catch (e, s) {
        _redirectFailed(request, e, s);
        return null;
      }
      if (to is Future<String?>) {
        final next = i + 1;
        return to.then(
          (target) => target == null
              ? _runRedirects<T>(request, redirects, next, hops)
              : _redirectTo<T>(request, target, hops),
          onError: (Object e, StackTrace s) {
            _redirectFailed(request, e, s);
            return null;
          },
        );
      }
      if (to != null) return _redirectTo<T>(request, to, hops);
    }
    if (request.isUnknown) return _unknownEntry<T>(request.uri);
    return NavEntry.create<T>(
      match: request.match,
      arguments: request.arguments,
    );
  }

  FutureOr<NavEntry?> _redirectTo<T>(
    NavRequest request,
    String target,
    int hops,
  ) {
    if (target == NavRequest.stop) return null;
    if (target.isEmpty) {
      _redirectFailed(
        request,
        ArgumentError.value(
          target,
          'redirect',
          'An empty address; return null to go on or NavRequest.stop to '
              'cancel',
        ),
        StackTrace.current,
      );
      return null;
    }
    if (target == request.location) {
      // Redirected to itself: go there.
      if (request.isUnknown) return _unknownEntry<T>(request.uri);
      return NavEntry.create<T>(
        match: request.match,
        arguments: request.arguments,
      );
    }
    if (hops >= 16) {
      _redirectFailed(
        request,
        StateError('More than 16 redirects, last to $target'),
        StackTrace.current,
      );
      return null;
    }
    Brook.log('Redirect ${request.location} to $target');
    return _resolve<T>(target, arguments: request.arguments, hops: hops + 1);
  }

  void _redirectFailed(NavRequest request, Object error, StackTrace stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'brook_nav',
        context: ErrorDescription('while redirecting ${request.location}'),
      ),
    );
  }

  /// The [notFoundRoute] entry. For an address no page matched
  /// ([requested]), the entry keeps that address: the URL and
  /// `Brook.currentRoute` show what was asked for, and the page can read
  /// its query through `Brook.parameters`.
  NavEntry _unknownEntry<T>([Uri? requested]) {
    if (requested != null) {
      return NavEntry.create<T>(
        match: RouteMatch.direct(
          notFoundRoute.copyWith(name: requested.path),
          requested,
        ),
      );
    }
    final match = _table.match(notFoundRoute.name);
    return NavEntry.create<T>(
      match: match.isUnknown
          ? RouteMatch.direct(notFoundRoute, Uri.parse(notFoundRoute.name))
          : match,
    );
  }

  NavEntry _directEntry<T>(BrookPage<T> page, Object? arguments) {
    return NavEntry.create<T>(
      match: RouteMatch.direct(page, Uri.parse(page.name)),
      page: page,
      arguments: arguments,
    );
  }

  // ---------------------------------------------------------------------
  // Building

  /// The pages the root navigator shows.
  ///
  /// Each entry gives its own page, unless its branch says which pages
  /// take part in the root navigator ([BrookPage.participatesInRootNavigator]):
  /// then those marked true (a shell page with an outlet, say). A page given
  /// twice (the same shell for several entries) is shown once, where it was
  /// given last.
  List<BrookPage> _rootPages() {
    if (pickPagesForRootNavigator != null) {
      return pickPagesForRootNavigator!(_stack).toList();
    }
    final entries = _stack.entries;
    // Keys are unique on the stack, so a flat app needs no merging.
    if (!entries.any((e) => e.marksRootNavigator)) {
      return [for (final e in entries) e.page];
    }
    // Insertion-ordered: removing and re-adding a key moves it to the end.
    final pages = <LocalKey, BrookPage>{};
    for (final entry in entries) {
      if (!entry.marksRootNavigator) {
        pages.remove(entry.key);
        pages[entry.key] = entry.page;
        continue;
      }
      for (final page in entry.branch) {
        if (page.participatesInRootNavigator != true) continue;
        pages.remove(page.key);
        pages[page.key!] = page;
      }
    }
    return pages.values.toList();
  }

  /// The entry an outlet under [parent] shows: the topmost one whose
  /// branch has [parent] (its concrete path or its registered pattern).
  (NavEntry, int)? _outletEntry(String parent) {
    for (final entry in _stack.entries.reversed) {
      final branch = entry.branch;
      final patterns = entry.match.patterns;
      for (var i = 0; i < branch.length; i++) {
        if (branch[i].name == parent ||
            (i < patterns.length && patterns[i] == parent)) {
          return (entry, i);
        }
      }
    }
    return null;
  }

  /// The pages a [BrookRouterOutlet] under [parent] shows: the branch
  /// pages below [parent], at most [levels] of them.
  List<BrookPage> outletPages(String parent, {int? levels}) {
    final found = _outletEntry(parent);
    if (found == null) return const [];
    final (entry, index) = found;
    final below = entry.branch.skip(index + 1);
    return (levels == null ? below : below.take(levels)).toList();
  }

  /// An outlet's navigator under [parent] popped [page] itself: the entry
  /// moves up one level (`/home/products/1` becomes `/home/products`).
  void outletDidRemovePage(String parent, Page<Object?> page) {
    _change(() {
      final found = _outletEntry(parent);
      if (found == null) return;
      final (entry, _) = found;
      final branch = entry.branch;
      final index = branch.indexWhere((p) => p.key == page.key);
      if (index < 1) return;
      final location = entry.match.paths[index - 1];
      final isTop = identical(entry, _stack.top);
      final deferred = identical(branch[index], entry.page) ? entry : null;
      if (isTop && _stack.below?.match.paths.last == location) {
        _commit(_stack.pop(), deferred: deferred);
        return;
      }
      final match = _table.match(location);
      if (match.isUnknown) return;
      var replacement = NavEntry.create<dynamic>(match: match);
      if (_stack.lastAt(replacement.location) != null) {
        replacement = replacement.withKey(UniqueKey());
      }
      _commit(_stack.replace(entry, replacement), deferred: deferred);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = _rootPages();
    if (pages.isEmpty) {
      return ColoredBox(color: Theme.of(context).scaffoldBackgroundColor);
    }
    return Builder(
      builder: (context) => NotificationListener<NavigationNotification>(
        onNotification: (notification) => _correctCanPop(context, notification),
        child: BrookHeroScope(
          child: BrookNavigator(
            key: navigatorKey,
            restorationScopeId:
                restorationScopeId ?? (savesHistory ? 'pages' : null),
            onDidRemovePage: _onDidRemovePage,
            pages: pages,
            observers: [_top, _reports, ...?navigatorObservers],
            transitionDelegate:
                transitionDelegate ??
                const DefaultTransitionDelegate<dynamic>(),
          ),
        ),
      ),
    );
  }

  /// The navigators tell the system whether back does something in the app
  /// (if not, Android closes it without asking). Each knows only its own
  /// pages: with nested pages, both may have a single one while the history
  /// has more. Then this says yes instead, from [context] above them.
  bool _correctCanPop(
    BuildContext context,
    NavigationNotification notification,
  ) {
    if (notification.canHandlePop) return false;
    final handles =
        _canPop(backButtonPopMode) ||
        _visibleNavigators().any(
          (navigator) => _topOf(navigator)?.willHandlePopInternally ?? false,
        );
    if (!handles) return false;
    const NavigationNotification(canHandlePop: true).dispatch(context);
    return true;
  }

  /// The navigator popped a page itself (back gesture, `Navigator.pop`).
  void _onDidRemovePage(Page<Object?> page) {
    _change(() {
      NavEntry? entry;
      for (final e in _stack.entries.reversed) {
        if (e.key == page.key) {
          entry = e;
          break;
        }
      }
      if (entry == null) {
        // A shell: every page opened in it leaves with it.
        _commit(
          _stack.popUntil((e) => !e.branch.any((p) => p.key == page.key)),
        );
        return;
      }
      if (_stack.length == 1) {
        // The last page stays; the navigator gets it back.
        _notify();
        return;
      }
      _commit(_stack.remove(entry), deferred: entry);
    });
  }

  // ---------------------------------------------------------------------
  // Router

  /// The address of the top entry.
  @override
  Uri? get currentConfiguration => _stack.top?.match.uri;

  /// Opens [configuration] (the first address, or one the platform asks
  /// for: a typed URL, a deep link, browser back / forward), through the
  /// redirects.
  ///
  /// An address already on the stack is gone back to: the entries above it
  /// leave (their futures complete with null) and its page keeps its state,
  /// so browser back pops instead of reordering the history. When the
  /// browser gives back the history state [historyStateFor] stored, that
  /// exact entry is gone back to, even if another one has the same address.
  /// Other addresses are pushed.
  @override
  Future<void> setNewRoutePath(Uri configuration) {
    final state = _arrivedHistoryState;
    _arrivedHistoryState = null;
    // The browser went back to a page of the history: like back, it does
    // not wait for a redirect.
    if (_entryOfHistoryState(state, configuration) != null) {
      _queue.cancelAll();
    }
    final result = _navigate(
      () =>
          _entryOfHistoryState(state, configuration) ??
          _resolve<dynamic>(configuration.toString()),
      (stack, entry) {
        _platformChange = true;
        if (stack.entries.any((e) => identical(e.token, entry.token))) {
          return stack.popUntil((e) => identical(e.token, entry.token));
        }
        return stack.add(
          entry,
          mode: PreventDuplicateHandlingMode.popUntilOriginalRoute,
        );
      },
    );
    if (result is Future<NavEntry?>) return result;
    return SynchronousFuture<void>(null);
  }

  // ---------------------------------------------------------------------
  // Popups (dialogs, sheets)

  /// The navigators of the mounted [BrookRouterOutlet]s, outer first.
  final _outletNavigators = <GlobalKey<NavigatorState>>[];

  /// Called by a [BrookRouterOutlet], so that back closes a dialog opened
  /// on its navigator (`useRootNavigator: false`) before a page.
  void attachOutlet(GlobalKey<NavigatorState> key) {
    if (!_outletNavigators.contains(key)) _outletNavigators.add(key);
  }

  void detachOutlet(GlobalKey<NavigatorState> key) =>
      _outletNavigators.remove(key);

  static Route<dynamic>? _topOf(NavigatorState navigator) {
    Route<dynamic>? top;
    navigator.popUntil((route) {
      top = route;
      return true;
    });
    return top;
  }

  /// The navigator with the dialog or sheet back closes first: the root
  /// navigator's, then the innermost outlet's. Null when none is open.
  NavigatorState? get popupNavigator {
    final root = navigatorKey.currentState;
    if (root != null && topRoute is PopupRoute) return root;
    for (final key in _outletNavigators.reversed) {
      final navigator = key.currentState;
      if (navigator != null && _topOf(navigator) is PopupRoute) {
        return navigator;
      }
    }
    return null;
  }

  /// Whether an outlet inside [page] (a shell) has something of its own to
  /// go back to: a page above another one, a dialog or an open drawer. A
  /// swipe back belongs to it then, not to the shell.
  bool outletCanPopIn(ModalRoute<Object?> page) {
    final shell = page.subtreeContext;
    if (shell == null) return false;
    for (final key in _outletNavigators) {
      final navigator = key.currentState;
      if (navigator == null || !navigator.canPop() || !_showsTopEntry(key)) {
        continue;
      }
      var inside = false;
      navigator.context.visitAncestorElements((element) {
        inside = identical(element, shell);
        return !inside;
      });
      if (inside) return true;
    }
    return false;
  }

  /// Asks the dialog or sheet on top to close ([NavigatorState.maybePop],
  /// so a `PopScope` can refuse). True when there was one, even if it
  /// refused: the page under it stays.
  Future<bool> handlePopupRoutes({Object? result}) async {
    final navigator = popupNavigator;
    if (navigator == null) return false;
    await navigator.maybePop(result);
    return true;
  }

  /// The system back button: closes a dialog or sheet, else an open drawer,
  /// else cancels a navigation still waiting for a redirect, else pops a
  /// page per
  /// [backButtonPopMode], unless a `PopScope` in it refuses. False (the app
  /// may close) on the last page.
  @override
  Future<bool> popRoute({Object? result, PopMode? popMode}) async {
    if (await handlePopupRoutes(result: result)) return true;
    if (_closeInsidePage()) return true;

    final mode = popMode ?? backButtonPopMode;
    final canPop = _canPop(mode);
    if (canPop && _cancelWaiting()) return true;
    if (_pageRefusesPop(mode, result)) return true;
    if (canPop) {
      await _pop(mode, result);
      return true;
    }

    return super.popRoute();
  }

  /// Closes what is open inside a page on screen: a drawer, or anything else
  /// that added a [LocalHistoryEntry] to its route. The innermost page goes
  /// first. The page itself stays, so its `PopScope` is not asked.
  bool _closeInsidePage() {
    for (final navigator in _visibleNavigators()) {
      if (_topOf(navigator)?.willHandlePopInternally ?? false) {
        navigator.pop();
        return true;
      }
    }
    return false;
  }

  /// The navigators showing the top entry, innermost first, the root last.
  List<NavigatorState> _visibleNavigators() => [
    for (final key in _outletNavigators.reversed)
      if (_showsTopEntry(key)) ?key.currentState,
    ?navigatorKey.currentState,
  ];

  /// Whether a `PopScope` (or `Form`) in a page that back would close
  /// refuses; it is told, as [NavigatorState.maybePop] does. The innermost
  /// page is asked first. A shell that stays when the page in its outlet
  /// goes is not asked.
  bool _pageRefusesPop(PopMode mode, Object? result) {
    final staying = _keysAfterPop(mode);
    for (final navigator in _visibleNavigators()) {
      final route = _topOf(navigator);
      if (route == null ||
          route.popDisposition != RoutePopDisposition.doNotPop) {
        continue;
      }
      final page = route.settings;
      if (page is Page<Object?> && staying.contains(page.key)) continue;
      route.onPopInvokedWithResult(false, result);
      return true;
    }
    return false;
  }

  /// Whether the outlet with this navigator shows pages of the top entry
  /// (not of one under it, or of a tab that is not the current address).
  bool _showsTopEntry(GlobalKey<NavigatorState> key) {
    final outlet = key.currentContext
        ?.findAncestorWidgetOfExactType<BrookRouterOutlet>();
    if (outlet == null) return false;
    return identical(_outletEntry(outlet.parent)?.$1, _stack.top);
  }

  /// The keys of the pages on screen after a pop (none on the last page).
  Set<LocalKey?> _keysAfterPop(PopMode mode) {
    if (!_canPop(mode)) return const {};
    final branch = _stack.top!.branch;
    final below = _stack.below;
    final levelUp =
        mode == PopMode.page &&
        branch.length > 1 &&
        below?.match.paths.last != _stack.top!.match.paths[branch.length - 2];
    final pages = levelUp ? branch.take(branch.length - 1) : below!.branch;
    return {for (final page in pages) page.key};
  }

  // ---------------------------------------------------------------------
  // Popping

  bool _canPopPage() {
    final top = _stack.top;
    if (top == null) return false;
    return top.branch.length > 1 || _stack.canPop;
  }

  bool _canPop(PopMode mode) => switch (mode) {
    PopMode.history => _stack.canPop,
    PopMode.page => _canPopPage(),
  };

  Future<bool> canPopHistory() => SynchronousFuture(_stack.canPop);

  Future<bool> canPopPage() => SynchronousFuture(_canPopPage());

  FutureOr<void> _pop(PopMode mode, Object? result) => switch (mode) {
    PopMode.history => _popHistory(result),
    PopMode.page => _popPage(result),
  };

  /// Going back while a navigation waits for its redirect cancels that one
  /// (the newest): the history ends up as if it had opened and was popped,
  /// without waiting for it.
  bool _cancelWaiting() {
    if (!_queue.cancelNewest()) return false;
    // An address that came from the browser is taken back.
    _notify();
    return true;
  }

  /// Cancels every navigation still waiting for its redirect; their futures
  /// complete with null. A swipe back does so, since the page under the
  /// finger leaves at once.
  void cancelWaitingNavigations() {
    while (_cancelWaiting()) {}
  }

  FutureOr<void> _popHistory(Object? result) {
    if (_cancelWaiting()) return null;
    return _change(() {
      if (!_stack.canPop) return;
      _commit(_stack.pop(), popped: _stack.top, popResult: result);
    });
  }

  /// Pops one level of the current branch: `/home/products/1` becomes
  /// `/home/products`. When the entry below is that page, the entry is
  /// popped; otherwise it's replaced.
  FutureOr<void> _popPage(Object? result) {
    if (_cancelWaiting()) return null;
    return _change(() {
      final top = _stack.top;
      if (top == null) return;
      final branch = top.branch;
      if (branch.length < 2) {
        if (_stack.canPop) {
          _commit(_stack.pop(), popped: top, popResult: result);
        }
        return;
      }
      final parent = top.match.paths[branch.length - 2];
      if (_stack.below?.match.paths.last == parent) {
        _commit(_stack.pop(), popped: top, popResult: result);
        return;
      }
      final entry = NavEntry.create<dynamic>(match: _table.match(parent));
      _commit(_stack.replaceTopWith(entry), popped: top, popResult: result);
    });
  }

  Future<T?> popHistory<T>(T result) async {
    await _popHistory(result);
    return null;
  }

  @override
  void back<T>([T? result]) {
    _popHistory(result);
  }

  @override
  void backUntil(bool Function(BrookPage) predicate) {
    _change(() => _commit(_stack.popUntil((e) => predicate(e.page))));
  }

  /// Removes routes according to [PopMode]
  /// until it reaches the specific [fullRoute],
  /// DOES NOT remove the [fullRoute]
  @override
  Future<void> popModeUntil(
    String fullRoute, {
    PopMode popMode = PopMode.history,
  }) async {
    while (_canPop(popMode)) {
      final top = _stack.top!;
      if (top.location == fullRoute || top.name == fullRoute) break;
      await _pop(popMode, null);
    }
  }

  @override
  void removeRoute<T>(String name) {
    _change(() {
      if (_stack.length < 2) return;
      NavEntry? entry;
      for (final e in _stack.entries.reversed) {
        if (e.location == name || e.name == name) {
          entry = e;
          break;
        }
      }
      if (entry != null) _commit(_stack.remove(entry));
    });
  }

  // ---------------------------------------------------------------------
  // Navigation

  @override
  Future<void> goToUnknownPage([bool clearPages = false]) async {
    await _navigate(
      _unknownEntry<dynamic>,
      (stack, entry) => clearPages
          ? NavStack([entry])
          : stack.add(entry, mode: entry.page.preventDuplicateHandlingMode),
      resets: clearPages,
    );
  }

  @override
  Future<T?> toNamed<T>(
    String page, {
    dynamic arguments,
    dynamic id,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
  }) {
    return _result<T>(
      _navigate(
        () => _resolve<T>(withQuery(page, parameters), arguments: arguments),
        (stack, entry) => stack.add(
          entry,
          preventDuplicates: preventDuplicates,
          mode: entry.page.preventDuplicateHandlingMode,
        ),
      ),
    );
  }

  BrookPage<T> _pageFor<T>(
    Widget Function() page, {
    required String routeName,
    bool? opaque,
    Transition? transition,
    CustomTransition? customTransition,
    Curve? curve,
    Duration? duration,
    bool fullscreenDialog = false,
    List<Binding> bindings = const [],
    bool preventDuplicates = true,
    bool? popGesture,
    bool showCupertinoParallax = true,
    double Function(BuildContext context)? gestureWidth,
    PreventDuplicateHandlingMode preventDuplicateHandlingMode =
        PreventDuplicateHandlingMode.reorderRoutes,
  }) {
    return BrookPage<T>(
      name: routeName,
      opaque: opaque ?? true,
      page: page,
      gestureWidth: gestureWidth,
      showCupertinoParallax: showCupertinoParallax,
      popGesture: popGesture ?? Brook.defaultPopGesture,
      // A random one is picked when the page opens.
      transition:
          transition ??
          (Brook.rootController.hasRandomTransitions
              ? null
              : Brook.defaultTransition),
      customTransition: customTransition,
      // A custom one has a pace of its own.
      curve:
          curve ??
          (customTransition == null
              ? Brook.defaultTransitionCurve
              : Curves.linear),
      fullscreenDialog: fullscreenDialog,
      bindings: bindings,
      transitionDuration: duration,
      preventDuplicates: preventDuplicates,
      preventDuplicateHandlingMode: preventDuplicateHandlingMode,
    );
  }

  @override
  Future<T?> to<T>(
    Widget Function() page, {
    bool? opaque,
    Transition? transition,
    CustomTransition? customTransition,
    Curve? curve,
    Duration? duration,
    String? id,
    String? routeName,
    bool fullscreenDialog = false,
    dynamic arguments,
    List<Binding> bindings = const [],
    bool preventDuplicates = true,
    bool? popGesture,
    bool showCupertinoParallax = true,
    double Function(BuildContext context)? gestureWidth,
    PreventDuplicateHandlingMode preventDuplicateHandlingMode =
        PreventDuplicateHandlingMode.reorderRoutes,
  }) {
    final getPage = _pageFor<T>(
      page,
      routeName: routeName ?? directRouteName(page),
      opaque: opaque,
      transition: transition,
      customTransition: customTransition,
      curve: curve,
      duration: duration,
      fullscreenDialog: fullscreenDialog,
      bindings: bindings,
      preventDuplicates: preventDuplicates,
      popGesture: popGesture,
      showCupertinoParallax: showCupertinoParallax,
      gestureWidth: gestureWidth,
      preventDuplicateHandlingMode: preventDuplicateHandlingMode,
    );
    return _result<T>(
      _navigate(
        () => _directEntry<T>(getPage, arguments),
        (stack, entry) => stack.add(
          entry,
          preventDuplicates: preventDuplicates,
          mode: preventDuplicateHandlingMode,
        ),
      ),
    );
  }

  @override
  Future<T?> off<T>(
    Widget Function() page, {
    bool? opaque,
    Transition? transition,
    CustomTransition? customTransition,
    Curve? curve,
    Duration? duration,
    String? id,
    String? routeName,
    bool fullscreenDialog = false,
    dynamic arguments,
    List<Binding> bindings = const [],
    bool preventDuplicates = true,
    bool? popGesture,
    bool showCupertinoParallax = true,
    double Function(BuildContext context)? gestureWidth,
  }) {
    final getPage = _pageFor<T>(
      page,
      routeName: routeName ?? directRouteName(page),
      opaque: opaque,
      transition: transition,
      customTransition: customTransition,
      curve: curve,
      duration: duration,
      fullscreenDialog: fullscreenDialog,
      bindings: bindings,
      popGesture: popGesture,
      showCupertinoParallax: showCupertinoParallax,
      gestureWidth: gestureWidth,
    );
    return _result<T>(
      _navigate(
        () => _directEntry<T>(getPage, arguments),
        (stack, entry) => stack.replaceTopWith(
          entry,
          mode: entry.page.preventDuplicateHandlingMode,
        ),
      ),
    );
  }

  /// Removes the entries above the topmost one [predicate] accepts (all of
  /// them when none does), then adds the page.
  @override
  Future<T?>? offAll<T>(
    Widget Function() page, {
    bool Function(BrookPage route)? predicate,
    bool opaque = true,
    bool? popGesture,
    String? id,
    String? routeName,
    dynamic arguments,
    List<Binding> bindings = const [],
    bool fullscreenDialog = false,
    Transition? transition,
    CustomTransition? customTransition,
    Curve? curve,
    Duration? duration,
    bool showCupertinoParallax = true,
    double Function(BuildContext context)? gestureWidth,
  }) {
    final getPage = _pageFor<T>(
      page,
      routeName: routeName ?? directRouteName(page),
      opaque: opaque,
      transition: transition,
      customTransition: customTransition,
      curve: curve,
      duration: duration,
      fullscreenDialog: fullscreenDialog,
      bindings: bindings,
      popGesture: popGesture,
      showCupertinoParallax: showCupertinoParallax,
      gestureWidth: gestureWidth,
    );
    return _result<T>(
      _navigate(
        () => _directEntry<T>(getPage, arguments),
        (stack, entry) => predicate == null
            ? NavStack([entry])
            : stack.removeUntil((e) => predicate(e.page)).add(entry),
        resets: true,
      ),
    );
  }

  @override
  Future<T?>? offAllNamed<T>(
    String newRouteName, {
    dynamic arguments,
    String? id,
    Map<String, String>? parameters,
  }) {
    return _result<T>(
      _navigate(
        () => _resolve<T>(
          withQuery(newRouteName, parameters),
          arguments: arguments,
        ),
        (stack, entry) => NavStack([entry]),
        resets: true,
      ),
    );
  }

  @override
  Future<T?>? offNamedUntil<T>(
    String page, {
    bool Function(BrookPage route)? predicate,
    dynamic arguments,
    String? id,
    Map<String, String>? parameters,
  }) {
    return _result<T>(
      _navigate(
        () => _resolve<T>(withQuery(page, parameters), arguments: arguments),
        (stack, entry) => stack
            .popUntil((e) => predicate?.call(e.page) ?? false)
            .add(entry, mode: entry.page.preventDuplicateHandlingMode),
      ),
    );
  }

  @override
  Future<T?> offNamed<T>(
    String page, {
    dynamic arguments,
    String? id,
    Map<String, String>? parameters,
  }) {
    return _result<T>(
      _navigate(
        () => _resolve<T>(withQuery(page, parameters), arguments: arguments),
        (stack, entry) => stack.replaceTopWith(
          entry,
          mode: entry.page.preventDuplicateHandlingMode,
        ),
      ),
    );
  }

  @override
  Future<T?> toNamedAndOffUntil<T>(
    String page,
    bool Function(BrookPage) predicate, [
    Object? data,
  ]) {
    return _result<T>(
      _navigate(
        () => _resolve<T>(page, arguments: data),
        (stack, entry) => stack
            .removeUntil((e) => predicate(e.page))
            .add(entry, mode: entry.page.preventDuplicateHandlingMode),
      ),
    );
  }

  @override
  Future<T?> offUntil<T>(
    Widget Function() page,
    bool Function(BrookPage) predicate, [
    Object? arguments,
  ]) {
    final getPage = _pageFor<T>(page, routeName: directRouteName(page));
    return _result<T>(
      _navigate(
        () => _directEntry<T>(getPage, arguments),
        (stack, entry) => stack
            .removeUntil((e) => predicate(e.page))
            .add(entry, mode: getPage.preventDuplicateHandlingMode),
      ),
    );
  }

  @override
  Future<R?> backAndtoNamed<T, R>(
    String page, {
    T? result,
    Object? arguments,
    Map<String, String>? parameters,
  }) {
    return _result<R>(
      _navigate(
        () => _resolve<R>(withQuery(page, parameters), arguments: arguments),
        (stack, entry) =>
            NavStack(stack.entries.take(stack.isEmpty ? 0 : stack.length - 1))
                .add(entry, mode: entry.page.preventDuplicateHandlingMode),
        popsTop: true,
        popResult: result,
      ),
    );
  }

  /// [location] with [parameters] added to its query; a parameter replaces
  /// a query value of the same name.
  static String withQuery(String location, Map<String, String>? parameters) {
    if (parameters == null || parameters.isEmpty) return location;
    // Opens the unknown page as it is.
    if (!RouteTable.isWellFormed(location)) return location;
    final uri = Uri.parse(location);
    return uri
        .replace(queryParameters: {...uri.queryParametersAll, ...parameters})
        .toString();
  }

  /// The name a `Brook.to(() => Page())` page gets when no `routeName` is
  /// given: `/Page`, from the type the builder returns.
  ///
  /// Type names are renamed in obfuscated builds (`--obfuscate`) and
  /// minified on the web, so pass a `routeName` where the URL or
  /// `Brook.currentRoute` must stay the same across builds.
  static String directRouteName(Widget Function() page) {
    var name = page.runtimeType.toString();
    final arrow = name.lastIndexOf('=> ');
    if (arrow >= 0) name = name.substring(arrow + 3);
    name = name.replaceAll('minified:', '');
    final generic = name.indexOf('<');
    if (generic >= 0) name = name.substring(0, generic);
    name = name.replaceAll(RegExp(r'[^A-Za-z0-9_$]'), '');
    return '/${name.isEmpty ? 'page' : name}';
  }
}

/// Follows the navigator's top route.
class _TopRouteObserver extends NavigatorObserver {
  Route<dynamic>? route;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    this.route = route;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (identical(route, this.route)) this.route = previousRoute;
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (identical(route, this.route)) this.route = previousRoute;
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (identical(oldRoute, route)) route = newRoute;
  }
}
