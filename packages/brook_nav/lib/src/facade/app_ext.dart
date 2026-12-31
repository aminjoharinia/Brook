import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'package:brook_core/brook_core.dart';
import 'package:brook_state/locales.dart';
import 'package:brook_nav/brook_nav.dart';

import '../app/brook_root.dart';

/// App-wide state: locale, theme, the root context.
extension BrookAppExt on BrookInterface {
  /// Switches the app to [l].
  ///
  /// Every `Obx` showing `.tr` text updates on its own. With [rebuildAll]
  /// (the default) the whole app is also rebuilt through
  /// [forceAppUpdate], because a widget that reads `.tr` in a plain `build`
  /// method has no other way to learn that the language changed. Pass
  /// `rebuildAll: false` only when all translated text is inside `Obx` (or
  /// rebuilt some other way).
  Future<void> updateLocale(Locale l, {bool rebuildAll = true}) async {
    Brook.locale = l;
    if (rebuildAll) {
      await forceAppUpdate();
    } else {
      appUpdate();
    }
  }

  /// Rebuilds every widget of the app once, `const` ones included, for text
  /// read outside an `Obx` (a `.tr` in a plain `build`) after the language
  /// changed. Completes after that frame.
  ///
  /// It marks every element for a rebuild; unlike the hot-reload hook GetX
  /// used (`performReassemble`), it doesn't call `State.reassemble` or force
  /// a new layout and paint of every render object. Called while a frame is
  /// being built, it waits for the end of that frame.
  Future<void> forceAppUpdate() async {
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      await binding.endOfFrame;
    }
    final root = binding.rootElement;
    if (root == null) return;
    void mark(Element element) {
      element.markNeedsBuild();
      element.visitChildren(mark);
    }

    mark(root);
    await binding.endOfFrame;
  }

  void appUpdate() => rootController.update();

  /// Changes the active application theme to [theme].
  ///
  /// In an app with a `darkTheme`, a dark [theme] replaces that one and a
  /// light one replaces `theme`. If the app shows the other of the two, it
  /// switches to [theme], and no longer follows the device's dark mode until
  /// `changeThemeMode(ThemeMode.system)`. With [switchMode] false the mode
  /// stays, and [theme] shows once the app is in its mode: for new colors for
  /// both themes, say.
  ///
  /// [ThemeData] is the type exported by
  /// `package:material_ui/material_ui.dart`.
  ///
  /// Called before a [BrookApp] is mounted (during boot), the theme is kept
  /// and applied when the app mounts, without switching the mode.
  void changeTheme(ThemeData theme, {bool switchMode = true}) {
    BrookRootState.changeTheme(theme, switchMode: switchMode);
  }

  /// Changes whether the light or dark application theme is active.
  ///
  /// [ThemeMode] is the type exported by
  /// `package:material_ui/material_ui.dart`.
  ///
  /// Called before a [BrookApp] is mounted (during boot), the mode is kept
  /// and applied when the app mounts.
  void changeThemeMode(ThemeMode themeMode) {
    BrookRootState.changeThemeMode(themeMode);
  }

  /// give access to currentContext
  BuildContext? get context =>
      BrookRootState.maybeController?.key.currentContext;

  /// give access to current Overlay Context
  BuildContext? get overlayContext {
    final nav = BrookRootState.maybeController?.key.currentState;
    if (nav == null) return null;
    BuildContext? overlay;
    nav.overlay?.context.visitChildElements((element) {
      overlay = element;
    });
    return overlay;
  }

  /// give access to Theme.of(context)
  ThemeData get theme {
    var theme = ThemeData.fallback();
    if (context != null) {
      theme = Theme.of(context!);
    }
    return theme;
  }
}
