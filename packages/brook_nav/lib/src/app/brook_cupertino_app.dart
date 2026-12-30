import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:brook_core/brook_core.dart';
import 'package:brook_state/brook_state.dart';
import 'package:brook_nav/brook_nav.dart';

import 'brook_root.dart';

class BrookCupertinoApp extends StatelessWidget {
  final GlobalKey<NavigatorState>? navigatorKey;
  final Widget? home;
  final Map<String, WidgetBuilder>? routes;
  final String? initialRoute;
  final RouteFactory? onGenerateRoute;
  final InitialRouteListFactory? onGenerateInitialRoutes;
  final RouteFactory? onUnknownRoute;
  final List<NavigatorObserver>? navigatorObservers;
  final TransitionBuilder? builder;
  final String title;
  final GenerateAppTitle? onGenerateTitle;
  final CustomTransition? customTransition;
  final Color? color;
  final Map<String, Map<String, String>>? translationsKeys;
  final Translations? translations;

  /// The app's text direction, fixed. Wins over [directionFor].
  ///
  /// The language never sets the direction by itself: without this and
  /// [directionFor] the app is left-to-right in every language (Persian
  /// text is often left-to-right). `Brook.textDirection` reads the result.
  final TextDirection? textDirection;

  /// The text direction for a locale, for apps that want it to follow the
  /// language, e.g. `(l) => rtlLanguages.contains(l.languageCode) ?
  /// TextDirection.rtl : TextDirection.ltr`.
  final TextDirection Function(Locale locale)? directionFor;

  /// Called when `.tr` finds a key in no dictionary, once per key until the
  /// locale or the dictionaries change. For logging (wrap it in `kDebugMode`
  /// for debug only); see `Brook.onMissingTranslation`.
  final void Function(String key, Locale? locale)? onMissingTranslation;
  final Locale? locale;

  /// Whether a change of the device language (system settings) switches
  /// the app to it through `Brook.updateLocale`.
  /// `null` (the default): only when no [locale] was given, so an app that
  /// picks its own language keeps it.
  final bool? followDeviceLocale;
  final Locale? fallbackLocale;
  final Iterable<LocalizationsDelegate<dynamic>>? localizationsDelegates;
  final LocaleListResolutionCallback? localeListResolutionCallback;
  final LocaleResolutionCallback? localeResolutionCallback;
  final Iterable<Locale> supportedLocales;
  final bool showPerformanceOverlay;
  final bool checkerboardRasterCacheImages;
  final bool checkerboardOffscreenLayers;
  final bool showSemanticsDebugger;
  final bool debugShowCheckedModeBanner;
  final Map<LogicalKeySet, Intent>? shortcuts;
  final ThemeData? highContrastTheme;
  final ThemeData? highContrastDarkTheme;
  final Map<Type, Action<Intent>>? actions;
  final Function(Routing?)? routingCallback;
  final Transition? defaultTransition;

  /// Each page that names no transition opens with one of these, picked anew
  /// for every page and never the same twice in a row; it goes back the way it
  /// came. [Transition.all] has every one. Wins over [defaultTransition] and
  /// [customTransition].
  final List<Transition>? randomTransitions;

  /// Whether pages open with a quick fade instead of their transition. Null
  /// (the default) asks the phone: its "reduce motion" setting. See
  /// `Brook.reduceMotion`.
  final bool? reduceMotion;

  /// How fast pages open and close, times their own duration: 1.5 is one and
  /// a half times as fast, .5 half as fast. See `Brook.transitionSpeed`.
  final double transitionSpeed;

  /// How `Brook.snackbar` and `Brook.rawSnackbar` look, unless a call says
  /// otherwise. See `Brook.snackbarStyle`.
  final SnackbarStyle? snackbarStyle;
  final bool? opaqueRoute;
  final VoidCallback? onInit;
  final VoidCallback? onReady;
  final VoidCallback? onDispose;
  final bool? enableLog;
  final LogWriterCallback? logWriterCallback;
  final bool? popGesture;

  /// How long pages that name no duration take. 300 ms when null.
  final Duration? transitionDuration;
  @Deprecated('It never had an effect. Remove it.')
  final bool? defaultGlobalState;
  final List<BrookPage>? getPages;
  final BrookPage? unknownRoute;

  /// Brings the page history back when the system closed the app in the
  /// background and the user returns to it. Any text will do, such as `'app'`;
  /// null turns it off.
  ///
  /// Pages opened by their name come back, through the redirects, with their
  /// arguments (see `BrookPage.restorableArguments`). One that cannot, such as
  /// `Brook.to(() => Page())`, is left out with all pages above it.
  final String? restorationScopeId;

  /// Runs before every navigation to an address, including the first one
  /// the app opens at; see [BrookRedirect]. For example, to send `/` and
  /// unknown addresses to a start page that depends on sign-in:
  /// `redirect: (r) => r.isUnknown || r.path == '/' ? startRoute() : null`.
  final BrookRedirect? redirect;
  final RouteInformationProvider? routeInformationProvider;
  final RouteInformationParser<Object>? routeInformationParser;
  final RouterDelegate<Object>? routerDelegate;
  final RouterConfig<Object>? routerConfig;
  final BackButtonDispatcher? backButtonDispatcher;
  final CupertinoThemeData? theme;
  final bool useInheritedMediaQuery;
  final ScrollBehavior? scrollBehavior;

  const BrookCupertinoApp({
    super.key,
    this.theme,
    this.navigatorKey,
    this.home,
    Map<String, Widget Function(BuildContext)> this.routes =
        const <String, WidgetBuilder>{},
    this.initialRoute,
    this.onGenerateRoute,
    this.onGenerateInitialRoutes,
    this.onUnknownRoute,
    List<NavigatorObserver> this.navigatorObservers =
        const <NavigatorObserver>[],
    this.builder,
    this.translationsKeys,
    this.translations,
    this.textDirection,
    this.directionFor,
    this.onMissingTranslation,
    this.title = '',
    this.onGenerateTitle,
    this.color,
    this.customTransition,
    this.onInit,
    this.onDispose,
    this.locale,
    this.followDeviceLocale,
    this.scrollBehavior,
    this.fallbackLocale,
    this.localizationsDelegates,
    this.localeListResolutionCallback,
    this.localeResolutionCallback,
    this.supportedLocales = const <Locale>[Locale('en', 'US')],
    this.showPerformanceOverlay = false,
    this.checkerboardRasterCacheImages = false,
    this.checkerboardOffscreenLayers = false,
    this.showSemanticsDebugger = false,
    this.debugShowCheckedModeBanner = true,
    this.shortcuts,
    this.useInheritedMediaQuery = false,
    this.unknownRoute,
    this.restorationScopeId,
    this.redirect,
    this.routingCallback,
    this.defaultTransition,
    this.randomTransitions,
    this.reduceMotion,
    this.transitionSpeed = 1,
    this.snackbarStyle,
    this.onReady,
    this.getPages,
    this.opaqueRoute,
    this.enableLog = kDebugMode,
    this.logWriterCallback,
    this.popGesture,
    this.transitionDuration,
    @Deprecated('It never had an effect. Remove it.') this.defaultGlobalState,
    this.highContrastTheme,
    this.highContrastDarkTheme,
    this.actions,
  }) : routeInformationProvider = null,
       backButtonDispatcher = null,
       routeInformationParser = null,
       routerDelegate = null,
       routerConfig = null;

  const BrookCupertinoApp.router({
    super.key,

    /// Where the app opens when started at `/`, even when `/` is a page.
    this.initialRoute,
    this.theme,
    this.routeInformationProvider,
    this.routeInformationParser,
    this.routerDelegate,
    this.routerConfig,
    this.backButtonDispatcher,
    this.builder,
    this.title = '',
    this.onGenerateTitle,
    this.useInheritedMediaQuery = false,
    this.color,
    this.highContrastTheme,
    this.highContrastDarkTheme,
    this.locale,
    this.followDeviceLocale,
    this.localizationsDelegates,
    this.localeListResolutionCallback,
    this.localeResolutionCallback,
    this.supportedLocales = const <Locale>[Locale('en', 'US')],
    this.showPerformanceOverlay = false,
    this.checkerboardRasterCacheImages = false,
    this.checkerboardOffscreenLayers = false,
    this.showSemanticsDebugger = false,
    this.debugShowCheckedModeBanner = true,
    this.shortcuts,
    this.scrollBehavior,
    this.actions,
    this.customTransition,
    this.translationsKeys,
    this.translations,
    this.textDirection,
    this.directionFor,
    this.onMissingTranslation,
    this.fallbackLocale,
    this.routingCallback,
    this.defaultTransition,
    this.randomTransitions,
    this.reduceMotion,
    this.transitionSpeed = 1,
    this.snackbarStyle,
    this.opaqueRoute,
    this.onInit,
    this.onReady,
    this.onDispose,
    this.enableLog = kDebugMode,
    this.logWriterCallback,
    this.popGesture,
    this.transitionDuration,
    @Deprecated('It never had an effect. Remove it.') this.defaultGlobalState,
    this.getPages,
    this.navigatorObservers,
    this.unknownRoute,
    this.restorationScopeId,
    this.redirect,
  }) : navigatorKey = null,
       onGenerateRoute = null,
       home = null,
       onGenerateInitialRoutes = null,
       onUnknownRoute = null,
       routes = null;

  @override
  Widget build(BuildContext context) {
    return BrookRoot(
      config: ConfigData(
        backButtonDispatcher: backButtonDispatcher,
        customTransition: customTransition,
        defaultGlobalState: defaultGlobalState,
        defaultTransition: defaultTransition,
        randomTransitions: randomTransitions,
        reduceMotion: reduceMotion,
        transitionSpeed: transitionSpeed,
        snackbarStyle: snackbarStyle,
        enableLog: enableLog,
        fallbackLocale: fallbackLocale,
        getPages: getPages,
        home: home,
        initialRoute: initialRoute,
        restorationScopeId: restorationScopeId,
        locale: locale,
        followDeviceLocale: followDeviceLocale,
        textDirection: textDirection,
        directionFor: directionFor,
        onMissingTranslation: onMissingTranslation,
        logWriterCallback: logWriterCallback,
        navigatorKey: navigatorKey,
        navigatorObservers: navigatorObservers,
        onDispose: onDispose,
        onInit: onInit,
        onReady: onReady,
        routeInformationParser: routeInformationParser,
        routeInformationProvider: routeInformationProvider,
        routerDelegate: routerDelegate,
        routingCallback: routingCallback,
        scaffoldMessengerKey: GlobalKey<ScaffoldMessengerState>(),
        transitionDuration: transitionDuration,
        translations: translations,
        translationsKeys: translationsKeys,
        unknownRoute: unknownRoute,
        redirect: redirect,
        defaultPopGesture: popGesture,
      ),
      child: Builder(
        builder: (context) {
          final controller = BrookRoot.of(context);
          return Obx(
            () => CupertinoApp.router(
              routerDelegate: controller.config.routerDelegate,
              routeInformationParser: controller.config.routeInformationParser,
              backButtonDispatcher: backButtonDispatcher,
              routeInformationProvider: routeInformationProvider,
              routerConfig: routerConfig,
              restorationScopeId: restorationScopeId,
              key: controller.config.unikey,
              builder: (context, child) => BrookRootDirection(
                child: builder == null
                    ? (child ?? const Material())
                    : builder!(context, child ?? const Material()),
              ),
              title: title,
              onGenerateTitle: onGenerateTitle,
              color: color,
              theme: theme,
              locale: brookAppLocale(
                locale,
                supportedLocales,
                appResolves:
                    localeResolutionCallback != null ||
                    localeListResolutionCallback != null,
              ),
              // After the app's own, which win.
              localizationsDelegates: [
                ...?localizationsDelegates,
                const _FallbackMaterialLocalizations(),
              ],
              localeListResolutionCallback: localeListResolutionCallback,
              localeResolutionCallback: localeResolutionCallback,
              supportedLocales: supportedLocales,
              showPerformanceOverlay: showPerformanceOverlay,
              checkerboardRasterCacheImages: checkerboardRasterCacheImages,
              checkerboardOffscreenLayers: checkerboardOffscreenLayers,
              showSemanticsDebugger: showSemanticsDebugger,
              debugShowCheckedModeBanner: debugShowCheckedModeBanner,
              shortcuts: shortcuts,
              scrollBehavior: scrollBehavior,
            ),
          );
        },
      ),
    );
  }
}

/// Material's texts for `Brook.dialog` and `Brook.bottomSheet`, which a
/// CupertinoApp has none of: the English ones, in every language, unless the
/// app gives a delegate of its own (`GlobalMaterialLocalizations.delegate`).
class _FallbackMaterialLocalizations
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _FallbackMaterialLocalizations();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      DefaultMaterialLocalizations.load(locale);

  @override
  bool shouldReload(_FallbackMaterialLocalizations old) => false;
}
