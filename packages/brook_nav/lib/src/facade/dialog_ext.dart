import 'package:material_ui/material_ui.dart';

import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

import '../overlays/dialog_route.dart';
import 'overlay_pop.dart';

extension ExtensionDialog on BrookInterface {
  /// Show a dialog.
  /// You can pass a [transitionDuration] and/or [transitionCurve],
  /// overriding the defaults when the dialog shows up and closes.
  /// When the dialog closes, uses those animations in reverse.
  Future<T?> dialog<T>(
    Widget widget, {
    bool barrierDismissible = true,
    Color? barrierColor,
    bool useSafeArea = true,
    GlobalKey<NavigatorState>? navigatorKey,
    Object? arguments,
    Duration? transitionDuration,
    Curve? transitionCurve,
    String? name,
    RouteSettings? routeSettings,
    String? id,
  }) {
    assert(debugCheckHasMaterialLocalizations(context!));

    return generalDialog<T>(
      pageBuilder: (buildContext, animation, secondaryAnimation) {
        // No theme captured here: an open dialog follows the app's.
        return useSafeArea ? SafeArea(child: widget) : widget;
      },
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context!).modalBarrierDismissLabel,
      barrierColor: barrierColor ?? Colors.black54,
      transitionDuration: transitionDuration ?? defaultDialogTransitionDuration,
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: animation.drive(
            CurveTween(curve: transitionCurve ?? defaultDialogTransitionCurve),
          ),
          child: child,
        );
      },
      navigatorKey: navigatorKey,
      routeSettings:
          routeSettings ?? RouteSettings(arguments: arguments, name: name),
      id: id,
    );
  }

  /// Api from showGeneralDialog with no context
  Future<T?> generalDialog<T>({
    required RoutePageBuilder pageBuilder,
    bool barrierDismissible = false,
    String? barrierLabel,
    Color barrierColor = const Color(0x80000000),
    Duration transitionDuration = const Duration(milliseconds: 200),
    RouteTransitionsBuilder? transitionBuilder,
    GlobalKey<NavigatorState>? navigatorKey,
    RouteSettings? routeSettings,
    String? id,
  }) {
    assert(!barrierDismissible || barrierLabel != null);
    final key = navigatorKey ?? Brook.nestedKey(id)?.navigatorKey;
    final nav =
        key?.currentState ??
        Navigator.of(
          overlayContext!,
          rootNavigator: true,
        ); //overlay context will always return the root navigator
    return nav.push<T>(
      BrookDialogRoute<T>(
        pageBuilder: pageBuilder,
        barrierDismissible: barrierDismissible,
        barrierLabel: barrierLabel,
        barrierColor: barrierColor,
        transitionDuration: transitionDuration,
        transitionBuilder: transitionBuilder,
        settings: routeSettings,
      ),
    );
  }

  /// Custom UI Dialog. Its [content] (or [middleText]) scrolls when it does
  /// not fit on the screen; the buttons stay below it. A [content] that is an
  /// `Expanded` or a `Flexible` gets the height there is, and scrolls itself.
  Future<T?> defaultDialog<T>({
    String title = "Alert",
    EdgeInsetsGeometry? titlePadding,
    TextStyle? titleStyle,
    Widget? content,
    String? id,
    EdgeInsetsGeometry? contentPadding,
    VoidCallback? onConfirm,
    VoidCallback? onCancel,
    VoidCallback? onCustom,
    Color? cancelTextColor,
    Color? confirmTextColor,
    String? textConfirm,
    String? textCancel,
    String? textCustom,
    Widget? confirm,
    Widget? cancel,
    Widget? custom,
    Color? backgroundColor,
    bool barrierDismissible = true,
    Color? buttonColor,
    String middleText = "\n",
    TextStyle? middleTextStyle,
    double radius = 20.0,
    List<Widget>? actions,

    // onWillPop Scope
    PopInvokedWithResultCallback<T>? onWillPop,

    // the navigator used to push the dialog
    GlobalKey<NavigatorState>? navigatorKey,
  }) {
    var leanCancel = onCancel != null || textCancel != null;
    var leanConfirm = onConfirm != null || textConfirm != null;
    // A copy: the caller's list may be const, or used again.
    actions = [...?actions];

    if (cancel != null) {
      actions.add(cancel);
    } else {
      if (leanCancel) {
        actions.add(
          // Its own context: Cancel closes this dialog, on whichever
          // navigator it is, and nothing under it.
          Builder(
            builder: (context) => TextButton(
              style: TextButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  side: BorderSide(
                    color:
                        buttonColor ?? Theme.of(context).colorScheme.secondary,
                    width: 2,
                    style: BorderStyle.solid,
                  ),
                  borderRadius: BorderRadius.circular(radius),
                ),
              ),
              onPressed: () {
                if (onCancel == null) {
                  Navigator.of(context).pop();
                } else {
                  onCancel.call();
                }
              },
              child: Text(
                textCancel ?? "Cancel",
                style: TextStyle(
                  color:
                      cancelTextColor ??
                      Theme.of(context).colorScheme.secondary,
                ),
              ),
            ),
          ),
        );
      }
    }
    if (confirm != null) {
      actions.add(confirm);
    } else {
      if (leanConfirm) {
        actions.add(
          Builder(
            builder: (context) => TextButton(
              style: TextButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                backgroundColor:
                    buttonColor ?? Theme.of(context).colorScheme.secondary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(radius),
                ),
              ),
              child: Text(
                textConfirm ?? "Ok",
                style: TextStyle(
                  color:
                      confirmTextColor ?? Theme.of(context).colorScheme.surface,
                ),
              ),
              onPressed: () {
                onConfirm?.call();
              },
            ),
          ),
        );
      }
    }

    Widget baseAlertDialog = Builder(
      builder: (context) {
        return AlertDialog(
          titlePadding: titlePadding ?? const EdgeInsets.all(8),
          contentPadding: contentPadding ?? const EdgeInsets.all(8),

          backgroundColor:
              backgroundColor ?? DialogTheme.of(context).backgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(radius)),
          ),
          title: Text(title, textAlign: TextAlign.center, style: titleStyle),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Scrolls when it does not fit, so the buttons stay in reach. An
              // Expanded or a Flexible only works right in the Column.
              if (content is Flexible)
                content
              else
                Flexible(
                  child: SingleChildScrollView(
                    primary: false,
                    child:
                        content ??
                        Text(
                          middleText,
                          textAlign: TextAlign.center,
                          style: middleTextStyle,
                        ),
                  ),
                ),
              const SizedBox(height: 16),
              ButtonTheme(
                minWidth: 78.0,
                height: 34.0,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: actions!,
                ),
              ),
            ],
          ),
          buttonPadding: EdgeInsets.zero,
        );
      },
    );

    return dialog<T>(
      onWillPop != null
          ? PopScope<T>(
              onPopInvokedWithResult: (didPop, result) =>
                  onWillPop(didPop, result),
              child: baseAlertDialog,
            )
          : baseAlertDialog,
      barrierDismissible: barrierDismissible,
      navigatorKey: navigatorKey,
      id: id,
    );
  }

  /// Closes every open dialog, on the navigator for [id] or (when null) on
  /// any. Bottom sheets stay.
  void closeAllDialogs({String? id}) {
    closeOverlaysOf(const {OverlayKind.dialog}, all: true, id: id);
  }

  /// Closes the newest open dialog, returning a [result], if provided. A
  /// bottom sheet above it stays. [id] picks a nested navigator; without it,
  /// the dialog can be on any.
  void closeDialog<T>({String? id, T? result}) {
    closeOverlaysOf(
      const {OverlayKind.dialog},
      all: false,
      id: id,
      result: result,
    );
  }

  /// Whether a dialog is open, on any navigator.
  bool? get isDialogOpen => BrookOverlays.dialogs > 0;
}
