import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show ServicesBinding;
import 'package:material_ui/material_ui.dart';

import 'package:brook_core/brook_core.dart';
import 'package:brook_state/locales.dart';
import 'package:brook_state/brook_state.dart';
import 'package:brook_nav/brook_nav.dart';

import '../transitions/motion_transitions.dart';

class ConfigData {
  final ValueChanged<Routing?>? routingCallback;
  final Transition? defaultTransition;
  final List<Transition>? randomTransitions;
  final bool? reduceMotion;
  final double transitionSpeed;
  final SnackbarStyle? snackbarStyle;
  final VoidCallback? onInit;
  final VoidCallback? onReady;
  final VoidCallback? onDispose;
  final bool? enableLog;
  final LogWriterCallback? logWriterCallback;
  final Duration? transitionDuration;
  final bool? defaultGlobalState;
  final List<BrookPage>? getPages;
  final BrookPage? unknownRoute;
  final BrookRedirect? redirect;
  final RouteInformationProvider? routeInformationProvider;
  final RouteInformationParser<Object>? routeInformationParser;
  final RouterDelegate<Object>? routerDelegate;
  final BackButtonDispatcher? backButtonDispatcher;
  final List<NavigatorObserver>? navigatorObservers;
  final GlobalKey<NavigatorState>? navigatorKey;
  final GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey;
  final Map<String, Map<String, String>>? translationsKeys;
  final Translations? translations;
  final Locale? locale;
  final Locale? fallbackLocale;

  /// Whether a change of the device language (system settings) switches
  /// the app to it through `Brook.updateLocale`.
  /// `null` (the default): only when no [locale] was given, so an app that
  /// picks its own language keeps it.
  final bool? followDeviceLocale;

  /// The app's text direction, fixed. Wins over [directionFor].
  final TextDirection? textDirection;

  /// The text direction for a locale. Without it (and without
  /// [textDirection]) the app is left-to-right whatever the language.
  final TextDirection Function(Locale locale)? directionFor;

  /// See `Brook.onMissingTranslation`.
  final void Function(String key, Locale? locale)? onMissingTranslation;
  final String? initialRoute;
  final String? restorationScopeId;
  final CustomTransition? customTransition;
  final Widget? home;
  final bool testMode;
  final Key? unikey;
  final ThemeData? theme;
  final ThemeData? darkTheme;
  final ThemeMode? themeMode;
  final bool? defaultPopGesture;
  final bool defaultOpaqueRoute;
  final Duration defaultTransitionDuration;
  final Curve defaultTransitionCurve;
  final Curve defaultDialogTransitionCurve;
  final Duration defaultDialogTransitionDuration;
  final Map<String, String?> parameters;
  final SnackBarQueue snackBarQueue = SnackBarQueue();

  ConfigData({
    required this.routingCallback,
    required this.defaultTransition,
    this.randomTransitions,
    this.reduceMotion,
    this.transitionSpeed = 1,
    this.snackbarStyle,
    required this.onInit,
    required this.onReady,
    required this.onDispose,
    required this.enableLog,
    required this.logWriterCallback,
    required this.transitionDuration,
    required this.defaultGlobalState,
    required this.getPages,
    required this.unknownRoute,
    this.redirect,
    required this.routeInformationProvider,
    required this.routeInformationParser,
    required this.routerDelegate,
    required this.backButtonDispatcher,
    required this.navigatorObservers,
    required this.navigatorKey,
    required this.scaffoldMessengerKey,
    required this.translationsKeys,
    required this.translations,
    required this.locale,
    required this.fallbackLocale,
    this.followDeviceLocale,
    this.textDirection,
    this.directionFor,
    this.onMissingTranslation,
    required this.initialRoute,
    this.restorationScopeId,
    required this.customTransition,
    required this.home,
    this.theme,
    this.darkTheme,
    this.themeMode,
    this.unikey,
    this.testMode = false,
    this.defaultOpaqueRoute = true,
    this.defaultTransitionDuration = const Duration(milliseconds: 300),
    this.defaultTransitionCurve = Curves.easeOutQuad,
    this.defaultDialogTransitionCurve = Curves.easeOutQuad,
    this.defaultDialogTransitionDuration = const Duration(milliseconds: 300),
    this.parameters = const {},
    required this.defaultPopGesture,
  });

  ConfigData copyWith({
    ValueChanged<Routing?>? routingCallback,
    Transition? defaultTransition,
    List<Transition>? randomTransitions,
    bool? reduceMotion,
    double? transitionSpeed,
    SnackbarStyle? snackbarStyle,
    VoidCallback? onInit,
    VoidCallback? onReady,
    VoidCallback? onDispose,
    bool? enableLog,
    LogWriterCallback? logWriterCallback,
    Duration? transitionDuration,
    bool? defaultGlobalState,
    List<BrookPage>? getPages,
    BrookPage? unknownRoute,
    BrookRedirect? redirect,
    RouteInformationProvider? routeInformationProvider,
    RouteInformationParser<Object>? routeInformationParser,
    RouterDelegate<Object>? routerDelegate,
    BackButtonDispatcher? backButtonDispatcher,
    List<NavigatorObserver>? navigatorObservers,
    GlobalKey<NavigatorState>? navigatorKey,
    GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey,
    Map<String, Map<String, String>>? translationsKeys,
    Translations? translations,
    Locale? locale,
    Locale? fallbackLocale,
    bool? followDeviceLocale,
    TextDirection? textDirection,
    TextDirection Function(Locale locale)? directionFor,
    void Function(String key, Locale? locale)? onMissingTranslation,
    String? initialRoute,
    String? restorationScopeId,
    CustomTransition? customTransition,
    Widget? home,
    bool? testMode,
    Key? unikey,
    ThemeData? theme,
    ThemeData? darkTheme,
    ThemeMode? themeMode,
    bool? defaultPopGesture,
    bool? defaultOpaqueRoute,
    Duration? defaultTransitionDuration,
    Curve? defaultTransitionCurve,
    Curve? defaultDialogTransitionCurve,
    Duration? defaultDialogTransitionDuration,
    Map<String, String?>? parameters,
  }) {
    return ConfigData(
      routingCallback: routingCallback ?? this.routingCallback,
      defaultTransition: defaultTransition ?? this.defaultTransition,
      randomTransitions: randomTransitions ?? this.randomTransitions,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      transitionSpeed: transitionSpeed ?? this.transitionSpeed,
      snackbarStyle: snackbarStyle ?? this.snackbarStyle,
      onInit: onInit ?? this.onInit,
      onReady: onReady ?? this.onReady,
      onDispose: onDispose ?? this.onDispose,
      enableLog: enableLog ?? this.enableLog,
      logWriterCallback: logWriterCallback ?? this.logWriterCallback,
      transitionDuration: transitionDuration ?? this.transitionDuration,
      defaultGlobalState: defaultGlobalState ?? this.defaultGlobalState,
      getPages: getPages ?? this.getPages,
      unknownRoute: unknownRoute ?? this.unknownRoute,
      redirect: redirect ?? this.redirect,
      routeInformationProvider:
          routeInformationProvider ?? this.routeInformationProvider,
      routeInformationParser:
          routeInformationParser ?? this.routeInformationParser,
      routerDelegate: routerDelegate ?? this.routerDelegate,
      backButtonDispatcher: backButtonDispatcher ?? this.backButtonDispatcher,
      navigatorObservers: navigatorObservers ?? this.navigatorObservers,
      navigatorKey: navigatorKey ?? this.navigatorKey,
      scaffoldMessengerKey: scaffoldMessengerKey ?? this.scaffoldMessengerKey,
      translationsKeys: translationsKeys ?? this.translationsKeys,
      translations: translations ?? this.translations,
      locale: locale ?? this.locale,
      fallbackLocale: fallbackLocale ?? this.fallbackLocale,
      followDeviceLocale: followDeviceLocale ?? this.followDeviceLocale,
      textDirection: textDirection ?? this.textDirection,
      directionFor: directionFor ?? this.directionFor,
      onMissingTranslation: onMissingTranslation ?? this.onMissingTranslation,
      initialRoute: initialRoute ?? this.initialRoute,
      restorationScopeId: restorationScopeId ?? this.restorationScopeId,
      customTransition: customTransition ?? this.customTransition,
      home: home ?? this.home,
      testMode: testMode ?? this.testMode,
      unikey: unikey ?? this.unikey,
      theme: theme ?? this.theme,
      darkTheme: darkTheme ?? this.darkTheme,
      themeMode: themeMode ?? this.themeMode,
      defaultPopGesture: defaultPopGesture ?? this.defaultPopGesture,
      defaultOpaqueRoute: defaultOpaqueRoute ?? this.defaultOpaqueRoute,
      defaultTransitionDuration:
          defaultTransitionDuration ?? this.defaultTransitionDuration,
      defaultTransitionCurve:
          defaultTransitionCurve ?? this.defaultTransitionCurve,
      defaultDialogTransitionCurve:
          defaultDialogTransitionCurve ?? this.defaultDialogTransitionCurve,
      defaultDialogTransitionDuration:
          defaultDialogTransitionDuration ??
          this.defaultDialogTransitionDuration,
      parameters: parameters ?? this.parameters,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is ConfigData &&
        other.routingCallback == routingCallback &&
        other.defaultTransition == defaultTransition &&
        listEquals(other.randomTransitions, randomTransitions) &&
        other.reduceMotion == reduceMotion &&
        other.transitionSpeed == transitionSpeed &&
        other.snackbarStyle == snackbarStyle &&
        other.onInit == onInit &&
        other.onReady == onReady &&
        other.onDispose == onDispose &&
        other.enableLog == enableLog &&
        other.logWriterCallback == logWriterCallback &&
        other.transitionDuration == transitionDuration &&
        other.defaultGlobalState == defaultGlobalState &&
        listEquals(other.getPages, getPages) &&
        other.unknownRoute == unknownRoute &&
        other.redirect == redirect &&
        other.routeInformationProvider == routeInformationProvider &&
        other.routeInformationParser == routeInformationParser &&
        other.routerDelegate == routerDelegate &&
        other.backButtonDispatcher == backButtonDispatcher &&
        listEquals(other.navigatorObservers, navigatorObservers) &&
        other.navigatorKey == navigatorKey &&
        other.scaffoldMessengerKey == scaffoldMessengerKey &&
        mapEquals(other.translationsKeys, translationsKeys) &&
        other.translations == translations &&
        other.locale == locale &&
        other.fallbackLocale == fallbackLocale &&
        other.followDeviceLocale == followDeviceLocale &&
        other.textDirection == textDirection &&
        other.directionFor == directionFor &&
        other.onMissingTranslation == onMissingTranslation &&
        other.initialRoute == initialRoute &&
        other.restorationScopeId == restorationScopeId &&
        other.customTransition == customTransition &&
        other.home == home &&
        other.testMode == testMode &&
        other.unikey == unikey &&
        other.theme == theme &&
        other.darkTheme == darkTheme &&
        other.themeMode == themeMode &&
        other.defaultPopGesture == defaultPopGesture &&
        other.defaultOpaqueRoute == defaultOpaqueRoute &&
        other.defaultTransitionDuration == defaultTransitionDuration &&
        other.defaultTransitionCurve == defaultTransitionCurve &&
        other.defaultDialogTransitionCurve == defaultDialogTransitionCurve &&
        other.defaultDialogTransitionDuration ==
            defaultDialogTransitionDuration &&
        mapEquals(other.parameters, parameters);
  }

  @override
  int get hashCode {
    return routingCallback.hashCode ^
        defaultTransition.hashCode ^
        Object.hashAll(randomTransitions ?? const []) ^
        reduceMotion.hashCode ^
        transitionSpeed.hashCode ^
        snackbarStyle.hashCode ^
        onInit.hashCode ^
        onReady.hashCode ^
        onDispose.hashCode ^
        enableLog.hashCode ^
        logWriterCallback.hashCode ^
        transitionDuration.hashCode ^
        defaultGlobalState.hashCode ^
        getPages.hashCode ^
        unknownRoute.hashCode ^
        redirect.hashCode ^
        routeInformationProvider.hashCode ^
        routeInformationParser.hashCode ^
        routerDelegate.hashCode ^
        backButtonDispatcher.hashCode ^
        navigatorObservers.hashCode ^
        navigatorKey.hashCode ^
        scaffoldMessengerKey.hashCode ^
        translationsKeys.hashCode ^
        translations.hashCode ^
        locale.hashCode ^
        fallbackLocale.hashCode ^
        followDeviceLocale.hashCode ^
        textDirection.hashCode ^
        directionFor.hashCode ^
        onMissingTranslation.hashCode ^
        initialRoute.hashCode ^
        restorationScopeId.hashCode ^
        customTransition.hashCode ^
        home.hashCode ^
        testMode.hashCode ^
        unikey.hashCode ^
        theme.hashCode ^
        darkTheme.hashCode ^
        themeMode.hashCode ^
        defaultPopGesture.hashCode ^
        defaultOpaqueRoute.hashCode ^
        defaultTransitionDuration.hashCode ^
        defaultTransitionCurve.hashCode ^
        defaultDialogTransitionCurve.hashCode ^
        defaultDialogTransitionDuration.hashCode ^
        parameters.hashCode;
  }
}

class BrookRoot extends StatefulWidget {
  const BrookRoot({super.key, required this.config, required this.child});
  final ConfigData config;
  final Widget child;
  @override
  State<BrookRoot> createState() => BrookRootState();

  static bool get treeInitialized => BrookRootState._controller != null;

  static BrookRootState of(BuildContext context) {
    // Handles the case where the input context is a navigator element.
    BrookRootState? root;
    if (context is StatefulElement && context.state is BrookRootState) {
      root = context.state as BrookRootState;
    }
    root = context.findRootAncestorStateOfType<BrookRootState>() ?? root;
    assert(() {
      if (root == null) {
        throw FlutterError(
          'BrookRoot operation requested with a context that does not include a BrookRoot.\n'
          'The context used must be that of a '
          'widget that is a descendant of a BrookRoot widget.',
        );
      }
      return true;
    }());
    return root!;
  }
}

class BrookRootState extends State<BrookRoot> with WidgetsBindingObserver {
  static BrookRootState? _controller;
  static BrookRootState? get maybeController => _controller;
  static BrookRootState get controller {
    if (_controller == null) {
      throw Exception('BrookRoot is not part of the tree');
    } else {
      return _controller!;
    }
  }

  late ConfigData config;

  // One of its own for each root: a new app starts before the old one ends.
  void _onPointer(PointerEvent event) => TapOrigin.handle(event);

  @override
  void initState() {
    config = widget.config;
    appTransition = config.defaultTransition;
    randomTransitions = config.randomTransitions;
    transitionDuration = config.transitionDuration;
    reduceMotion = config.reduceMotion;
    transitionSpeed = config.transitionSpeed;
    snackbarStyle = config.snackbarStyle;
    _applyPendingTheme();
    BrookRootState._controller = this;
    Engine.instance.addObserver(this);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    onInit();
    super.initState();
  }

  /// What pages opened from now on use: those of the app, until it is rebuilt
  /// with others or `Brook.defaultTransition = ...` changes them. Not in
  /// [config], whose `copyWith` can't set one back to null.
  Transition? appTransition;
  List<Transition>? randomTransitions;
  Duration? transitionDuration;
  bool? reduceMotion;

  /// The look of snackbars shown from now on, kept like those above.
  SnackbarStyle? snackbarStyle;

  double _transitionSpeed = 1;
  double get transitionSpeed => _transitionSpeed;
  set transitionSpeed(double speed) {
    if (!speed.isFinite || speed <= 0) {
      throw ArgumentError.value(speed, 'transitionSpeed', 'is not above 0');
    }
    _transitionSpeed = speed;
  }

  /// Whether a page that opens now only fades: see [reduceMotion].
  bool get reducesMotion {
    final phone = Engine.instance.platformDispatcher.accessibilityFeatures;
    return reduceMotion ?? (phone.reduceMotion || phone.disableAnimations);
  }

  /// The app's `home`, read by the root page: a rebuilt [BrookApp] with
  /// another `home` shows it, as `MaterialApp(home:)` does.
  late final ValueNotifier<Widget?> _home = ValueNotifier(widget.config.home);

  /// A rebuilt [BrookApp] (a parent's build, or a test pumping another app
  /// in the same place) keeps its navigation state but takes a new `home`,
  /// new themes and a new `locale` / `fallbackLocale`. A theme set with
  /// `Brook.changeTheme` / `changeThemeMode`, or a language set with
  /// `Brook.updateLocale`, stays until the app passes a different one.
  @override
  void didUpdateWidget(covariant BrookRoot oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.config, previous = oldWidget.config;
    _home.value = next.home;
    if (next.theme != previous.theme ||
        next.darkTheme != previous.darkTheme ||
        next.themeMode != previous.themeMode) {
      config = config.copyWith(
        theme: next.theme != previous.theme ? next.theme : null,
        darkTheme: next.darkTheme != previous.darkTheme ? next.darkTheme : null,
        themeMode: next.themeMode != previous.themeMode ? next.themeMode : null,
      );
    }
    // The same for how pages open. Those open already keep theirs.
    if (next.defaultTransition != previous.defaultTransition) {
      appTransition = next.defaultTransition;
    }
    if (!listEquals(next.randomTransitions, previous.randomTransitions)) {
      randomTransitions = next.randomTransitions;
    }
    if (next.transitionDuration != previous.transitionDuration) {
      transitionDuration = next.transitionDuration;
    }
    if (next.reduceMotion != previous.reduceMotion) {
      reduceMotion = next.reduceMotion;
    }
    if (next.transitionSpeed != previous.transitionSpeed) {
      transitionSpeed = next.transitionSpeed;
    }
    if (next.snackbarStyle != previous.snackbarStyle) {
      snackbarStyle = next.snackbarStyle;
    }
    // The same rule for the language: a changed `locale` / `fallbackLocale`
    // is applied, and one set with `Brook.updateLocale` stays until the app
    // passes a different one. Set now, so this build already uses it (Obx
    // defers its own rebuild while a build is running); then rebuild
    // everything once, as updateLocale does, for `.tr` in const widgets.
    // Translations are not re-read: apps often pass a new `Translations`
    // object on every build, and re-adding them would rebuild every `.tr`.
    // The direction rule follows the app's current widget (a closure passed
    // in build is a new object each time; setting it notifies nobody, and
    // this rebuild already rebuilds the root Directionality).
    Brook.setTextDirectionRule(
      fixed: next.textDirection,
      directionFor: next.directionFor,
    );
    Brook.onMissingTranslation = next.onMissingTranslation;
    var languageChanged = false;
    if (next.locale != previous.locale && next.locale != null) {
      Brook.locale = next.locale;
      languageChanged = true;
    }
    if (next.fallbackLocale != previous.fallbackLocale &&
        next.fallbackLocale != null) {
      Brook.fallbackLocale = next.fallbackLocale;
      languageChanged = true;
    }
    if (languageChanged) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Brook.forceAppUpdate();
      });
    }
  }

  bool _routingReportScheduled = false;
  bool _stackChanged = false;
  int _overlaysReported = 0;
  Routing? _lastRouting;

  void _onStackChange() {
    _stackChanged = true;
    _scheduleRoutingReport();
  }

  void _onOverlayChange() => _scheduleRoutingReport();

  /// Reports once the navigator has applied the change (after the frame), so
  /// `route` is the route now on top, and several notifications of one
  /// change (a page and the dialogs closed with it) make one report.
  void _scheduleRoutingReport() {
    if (_routingReportScheduled) return;
    _routingReportScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _routingReportScheduled = false;
      if (mounted) _reportRouting();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _reportRouting() {
    final delegate = config.routerDelegate;
    if (delegate is! BrookDelegate) return;
    var routing = delegate.routing;
    final overlays = BrookOverlays.dialogs + BrookOverlays.bottomSheets;
    if (!_stackChanged && overlays != _overlaysReported) {
      // Only a dialog or sheet opened or closed: the page stayed.
      routing = routing.copyWith(
        isBack: overlays < _overlaysReported,
        removed: '',
      );
    }
    _stackChanged = false;
    _overlaysReported = overlays;
    if (_lastRouting == routing) return;
    _lastRouting = routing;
    config.routingCallback?.call(routing);
  }

  /// Tears down what the app itself set up: its navigator (pages close their
  /// scopes with their routes), overlays, snackbars and listeners.
  ///
  /// Dependencies in the root scope (app-wide `Dep` handles) and
  /// translations stay: apps set them up in `main()` before `runApp`, and a
  /// `BrookApp` unmounted and mounted again (a boot gate, a key change) must
  /// find them, as in GetX 4. Tests clear everything with `Brook.reset()`.
  void onClose() {
    _home.dispose();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    config.routerDelegate?.removeListener(_onStackChange);
    BrookOverlays.changes.removeListener(_onOverlayChange);
    // A BrookApp replaced by another one (a new key in the same place, as in
    // a test pumping a fresh app) is disposed after the new one has mounted:
    // the shared root and overlay count are the new app's by then.
    if (identical(_controller, this)) {
      BrookOverlays.reset();
      TapOrigin.clear();
      _controller = null;
    }
    config.onDispose?.call();
    config.snackBarQueue.disposeControllers();
    Engine.instance.removeObserver(this);
  }

  @override
  void deactivate() {
    config.snackBarQueue.pause();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    config.snackBarQueue.resume();
  }

  @override
  void dispose() {
    onClose();
    super.dispose();
  }

  void onInit() {
    if (config.getPages == null && config.home == null) {
      throw FlutterError('BrookApp needs getPages or home.');
    }

    if (config.routerDelegate == null) {
      final newDelegate = BrookDelegate.createDelegate(
        pages:
            config.getPages ??
            [
              BrookPage(
                // The home page is the root of the app.
                name: '/',
                page: () => ValueListenableBuilder<Widget?>(
                  valueListenable: _home,
                  builder: (_, home, _) => home ?? const SizedBox.shrink(),
                ),
              ),
            ],
        notFoundRoute: config.unknownRoute,
        redirect: config.redirect,
        navigatorKey: config.navigatorKey,
        navigatorObservers: config.navigatorObservers,
      );
      config = config.copyWith(routerDelegate: newDelegate);
    }

    final delegate = config.routerDelegate;
    if (delegate is BrookDelegate && delegate.redirect == null) {
      delegate.redirect = config.redirect;
    }
    if (delegate is BrookDelegate) {
      delegate.savesHistory = config.restorationScopeId != null && !kIsWeb;
    }

    // routingCallback hears about page changes and overlays opening or
    // closing, whether BrookRoot made the delegate or the app passed its own.
    if (config.routingCallback != null) {
      config.routerDelegate!.addListener(_onStackChange);
      BrookOverlays.changes.addListener(_onOverlayChange);
    }

    if (config.routeInformationParser == null) {
      final newRouteInformationParser =
          BrookInformationParser.createInformationParser(
            initialRoute:
                config.initialRoute ?? config.getPages?.first.name ?? '/',
            // An initialRoute the app asked for wins, even when '/' is a page.
            redirectRootToInitialRoute:
                config.initialRoute != null ||
                !rootDelegate.routeTable.contains('/'),
          );

      config = config.copyWith(
        routeInformationParser: newRouteInformationParser,
      );
    }

    final parser = config.routeInformationParser;
    if (parser is BrookInformationParser &&
        parser.delegate == null &&
        delegate is BrookDelegate) {
      parser.delegate = delegate;
    }

    if (config.locale != null) {
      Brook.locale = config.locale;
    } else if (Brook.locale == null && _followsDevice) {
      // An app that follows the device starts in its language (it used to
      // stay without a locale until the device language changed).
      Brook.locale = Brook.deviceLocale;
    }
    _applyDirectionRule();
    Brook.onMissingTranslation = config.onMissingTranslation;

    if (config.fallbackLocale != null) {
      Brook.fallbackLocale = config.fallbackLocale;
    }

    if (config.translations != null) {
      Brook.addTranslations(config.translations!.keys);
    } else if (config.translationsKeys != null) {
      Brook.addTranslations(config.translationsKeys!);
    }

    config.onInit?.call();

    Brook.isLogEnable = config.enableLog ?? kDebugMode;
    Brook.log = config.logWriterCallback ?? defaultLogWriterCallback;

    // defaultOpaqueRoute = config.opaqueRoute ?? true;
    // defaultPopGesture = config.popGesture ?? (iOS);
    // defaultTransitionDuration =
    //     config.transitionDuration ?? Duration(milliseconds: 300);

    // After the first frame, as GetX did. A post-frame callback leaves no
    // timer behind (a `Future` did, failing widget tests that pump once).
    Engine.instance.addPostFrameCallback((_) {
      if (config.restorationScopeId == null) {
        if (mounted) onReady();
      } else {
        _whenRestored(onReady);
      }
    });
  }

  /// Runs [ready] once there are pages: with a `restorationScopeId`, Flutter
  /// shows nothing until the system has given it the saved state.
  void _whenRestored(VoidCallback ready) {
    var waited = false;
    ServicesBinding.instance.restorationManager.rootBucket.then((_) {
      if (!waited) {
        if (mounted) ready();
        return;
      }
      Engine.instance.addPostFrameCallback((_) {
        if (mounted) ready();
      });
      Engine.instance.ensureVisualUpdate();
    });
    waited = true;
  }

  set parameters(Map<String, String?> newParameters) {
    config = config.copyWith(parameters: newParameters);
  }

  set testMode(bool isTest) {
    config = config.copyWith(testMode: isTest);
    BrookTestMode.active = isTest;
  }

  void onReady() {
    config.onReady?.call();
  }

  /// The transition of pages that name none: the app's `defaultTransition`,
  /// else its `customTransition` (null here), else the theme's.
  Transition? get defaultTransition =>
      appTransition ??
      (config.customTransition == null ? getThemeTransition() : null);

  /// Whether pages that name no transition get one of `randomTransitions`.
  bool get hasRandomTransitions => randomTransitions?.isNotEmpty ?? false;

  static final _random = math.Random();
  Transition? _lastRandom;

  /// One of the app's `randomTransitions`, not the one before; null without
  /// any.
  Transition? pickRandomTransition() {
    if (!hasRandomTransitions) return null;
    final all = randomTransitions!.toSet();
    if (all.length > 1) all.remove(_lastRandom);
    return _lastRandom = all.elementAt(_random.nextInt(all.length));
  }

  /// How long a page with this [transition] takes when it names no duration:
  /// the app's `transitionDuration`, else what suits the transition. Without
  /// one, that of [defaultTransition] if the page uses it ([isDefault]).
  Duration transitionDurationFor(
    Transition? transition, {
    CustomTransition? customTransition,
    bool isDefault = true,
  }) =>
      transitionDuration ??
      _outlineDuration(
        customTransition ??
            (isDefault && transition == null && defaultTransition == null
                ? config.customTransition
                : null),
      ) ??
      motionDuration(transition ?? (isDefault ? defaultTransition : null)) ??
      config.defaultTransitionDuration;

  static Duration? _outlineDuration(CustomTransition? transition) =>
      transition is OutlineTransition ? transition.duration : null;

  /// The [Transition] for the `pageTransitionsTheme` of the app's current
  /// theme. Null when it has a builder of its own for the platform: the
  /// pages then use that builder as it is.
  Transition? getThemeTransition() {
    // From the config: this widget is above the app's Theme.
    final theme = _currentTheme;
    final platform = theme?.platform ?? defaultTargetPlatform;
    const defaults = PageTransitionsTheme();
    final builder =
        (theme?.pageTransitionsTheme ?? defaults).builders[platform];
    return switch (builder) {
      CupertinoPageTransitionsBuilder() => Transition.cupertino,
      FadeUpwardsPageTransitionsBuilder() => Transition.fade,
      ZoomPageTransitionsBuilder()
          when builder == defaults.builders[platform] =>
        Transition.zoom,
      _ => null,
    };
  }

  /// Whether the app is in dark mode, by its own choice or the device's.
  bool get _inDarkMode => switch (config.themeMode) {
    ThemeMode.dark => true,
    ThemeMode.light => false,
    _ =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark,
  };

  /// The theme the app shows, null for Flutter's default one.
  ThemeData? get _currentTheme =>
      _inDarkMode ? config.darkTheme ?? config.theme : config.theme;

  bool get _followsDevice => config.followDeviceLocale ?? config.locale == null;

  void _applyDirectionRule() => Brook.setTextDirectionRule(
    fixed: config.textDirection,
    directionFor: config.directionFor,
  );

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (!_followsDevice) return;
    Brook.asap(() {
      final locale = Brook.deviceLocale;
      if (locale != null) {
        Brook.updateLocale(locale);
      }
    });
  }

  void setTheme(ThemeData value, {bool switchMode = true}) {
    _putTheme(value);
    // Without a darkTheme, the one theme shows in every mode.
    final dark = value.brightness == Brightness.dark;
    if (switchMode && config.darkTheme != null && dark != _inDarkMode) {
      config = config.copyWith(
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      );
    }
    update();
  }

  void _putTheme(ThemeData value) {
    if (config.darkTheme == null) {
      config = config.copyWith(theme: value);
    } else {
      if (value.brightness == Brightness.light) {
        config = config.copyWith(theme: value);
      } else {
        config = config.copyWith(darkTheme: value);
      }
    }
  }

  // `Brook.changeTheme` / `changeThemeMode` called while no BrookApp is
  // mounted (during boot, or between an unmount and a remount), kept for the
  // next one, as GetX 4 kept them in a controller that outlived the app.
  static final List<ThemeData> _pendingThemes = [];
  static ThemeMode? _pendingThemeMode;

  /// Changes the theme of the mounted app, or keeps it for the next one.
  /// Kept for the next one, it does not switch the mode.
  static void changeTheme(ThemeData value, {bool switchMode = true}) {
    final root = _controller;
    if (root == null) {
      _pendingThemes.add(value);
    } else {
      root.setTheme(value, switchMode: switchMode);
    }
  }

  /// Changes the theme mode of the mounted app, or keeps it for the next one.
  static void changeThemeMode(ThemeMode value) {
    final root = _controller;
    if (root == null) {
      _pendingThemeMode = value;
    } else {
      root.setThemeMode(value);
    }
  }

  /// Forgets theme choices kept for an app not mounted yet (`Brook.reset`).
  static void clearPendingTheme() {
    _pendingThemes.clear();
    _pendingThemeMode = null;
  }

  /// A kept choice is the latest intent, so it wins over the config the app
  /// mounts with; like `changeTheme` on a mounted app, it stays until the
  /// app passes a different theme.
  void _applyPendingTheme() {
    for (final theme in _pendingThemes) {
      _putTheme(theme);
    }
    final mode = _pendingThemeMode;
    if (mode != null) config = config.copyWith(themeMode: mode);
    clearPendingTheme();
  }

  void setThemeMode(ThemeMode value) {
    config = config.copyWith(themeMode: value);
    update();
  }

  void restartApp() {
    config = config.copyWith(unikey: UniqueKey());
    update();
  }

  void update() {
    context.visitAncestorElements((element) {
      element.markNeedsBuild();
      return false;
    });
  }

  GlobalKey<NavigatorState> get key => rootDelegate.navigatorKey;

  BrookDelegate get rootDelegate => config.routerDelegate as BrookDelegate;

  RouteInformationParser<Object> get informationParser =>
      config.routeInformationParser!;

  GlobalKey<NavigatorState>? addKey(GlobalKey<NavigatorState> newKey) {
    rootDelegate.navigatorKey = newKey;
    return key;
  }

  Map<String, BrookDelegate> keys = {};

  BrookDelegate? nestedKey(String? key) {
    if (key == null) {
      return rootDelegate;
    }
    keys.putIfAbsent(
      key,
      () => BrookDelegate(
        showHashOnUrl: true,
        pages: rootDelegate.routeTable.match(key).page?.children ?? [],
      ),
    );
    return keys[key];
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

/// The root `Directionality` of a [BrookApp] / `BrookCupertinoApp`: the
/// app's rule (`textDirection:` / `directionFor:`), else left-to-right.
/// Rebuilds when the locale changes.
class BrookRootDirection extends StatelessWidget {
  const BrookRootDirection({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Obx(
    () => Directionality(textDirection: Brook.textDirection, child: child),
  );
}

/// The locale handed to `MaterialApp` / `CupertinoApp`: `Brook.locale`
/// (what `.tr` uses), else the app's `locale:`. Reading it subscribes the
/// building `Obx`.
///
/// In debug, says once per locale when its language is not in
/// [supportedLocales] (and no resolution callback decides): Flutter then
/// shows Material / Cupertino strings in another language than `.tr`.
Locale? brookAppLocale(
  Locale? appLocale,
  Iterable<Locale> supportedLocales, {
  required bool appResolves,
}) {
  final locale = Brook.locale ?? appLocale;
  assert(() {
    if (locale != null &&
        !appResolves &&
        !_warnedLocales.contains(locale) &&
        !supportedLocales.any((l) => l.languageCode == locale.languageCode)) {
      _warnedLocales.add(locale);
      Brook.log(
        'Locale $locale is not in supportedLocales ($supportedLocales): '
        'Flutter shows Material and Cupertino strings for '
        '${supportedLocales.isEmpty ? 'its default' : supportedLocales.first} '
        'while .tr uses $locale.',
      );
    }
    return true;
  }());
  return locale;
}

final Set<Locale> _warnedLocales = {};
