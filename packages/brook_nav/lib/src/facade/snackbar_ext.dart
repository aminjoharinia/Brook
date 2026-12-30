import 'package:material_ui/material_ui.dart';

import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

import '../app/brook_root.dart';

extension ExtensionSnackbar on BrookInterface {
  /// How [snackbar] and [rawSnackbar] look, unless a call says otherwise: the
  /// app's `snackbarStyle`, until this changes it. Null for Brook's own look.
  ///
  /// Set it to change the snackbars shown from now on. It stays until the app
  /// is rebuilt with another `snackbarStyle`.
  SnackbarStyle? get snackbarStyle => rootController.snackbarStyle;
  set snackbarStyle(SnackbarStyle? style) =>
      rootController.snackbarStyle = style;

  /// A snackbar at the bottom, dark and without margins unless the app has a
  /// [snackbarStyle]. What is given here wins over that style.
  SnackbarController rawSnackbar({
    String? title,
    String? message,
    Widget? titleText,
    Widget? messageText,
    Widget? icon,
    bool instantInit = true,
    bool shouldIconPulse = true,
    double? maxWidth,
    EdgeInsets? margin,
    EdgeInsets? padding,
    double? borderRadius,
    Color? borderColor,
    double? borderWidth,
    Color? backgroundColor,
    Color? textColor,
    Color? leftBarIndicatorColor,
    List<BoxShadow>? boxShadows,
    Gradient? backgroundGradient,
    Widget? mainButton,
    OnTap? onTap,
    Duration? duration = const Duration(seconds: 3),
    bool isDismissible = true,
    DismissDirection? dismissDirection,
    bool showProgressIndicator = false,
    AnimationController? progressIndicatorController,
    Color? progressIndicatorBackgroundColor,
    Animation<Color>? progressIndicatorValueColor,
    SnackPosition? snackPosition,
    SnackStyle? snackStyle,
    Curve? forwardAnimationCurve,
    Curve? reverseAnimationCurve,
    Duration? animationDuration,
    SnackbarStatusCallback? snackbarStatus,
    double? barBlur,
    double overlayBlur = 0.0,
    Color? overlayColor,
    Form? userInputForm,
  }) {
    final style = BrookRootState.maybeController?.snackbarStyle;
    final getSnackBar = BrookSnackBar(
      snackbarStatus: snackbarStatus,
      title: title,
      message: message,
      titleText: titleText,
      messageText: messageText,
      textColor: textColor ?? style?.textColor,
      snackPosition: snackPosition ?? style?.position ?? SnackPosition.bottom,
      borderRadius: borderRadius ?? style?.borderRadius ?? 0,
      margin: margin ?? style?.margin ?? EdgeInsets.zero,
      duration: duration,
      barBlur: barBlur ?? style?.barBlur ?? 0,
      backgroundColor:
          backgroundColor ?? style?.backgroundColor ?? const Color(0xFF303030),
      icon: icon,
      shouldIconPulse: shouldIconPulse,
      maxWidth: maxWidth ?? style?.maxWidth,
      padding: padding ?? style?.padding ?? const EdgeInsets.all(16),
      borderColor: borderColor ?? style?.borderColor,
      borderWidth: borderWidth ?? style?.borderWidth ?? 1,
      leftBarIndicatorColor:
          leftBarIndicatorColor ?? style?.leftBarIndicatorColor,
      boxShadows: boxShadows ?? style?.boxShadows,
      // A color in the call wins over the style's gradient, which would hide it.
      backgroundGradient:
          backgroundGradient ??
          (backgroundColor == null ? style?.backgroundGradient : null),
      mainButton: mainButton,
      onTap: onTap,
      isDismissible: isDismissible,
      dismissDirection: dismissDirection,
      showProgressIndicator: showProgressIndicator,
      progressIndicatorController: progressIndicatorController,
      progressIndicatorBackgroundColor: progressIndicatorBackgroundColor,
      progressIndicatorValueColor: progressIndicatorValueColor,
      snackStyle: snackStyle ?? style?.snackStyle ?? SnackStyle.floating,
      forwardAnimationCurve:
          forwardAnimationCurve ??
          style?.forwardAnimationCurve ??
          Curves.easeOutCirc,
      reverseAnimationCurve:
          reverseAnimationCurve ??
          style?.reverseAnimationCurve ??
          Curves.easeOutCirc,
      animationDuration:
          animationDuration ??
          style?.animationDuration ??
          const Duration(seconds: 1),
      overlayBlur: overlayBlur,
      overlayColor: overlayColor,
      userInputForm: userInputForm,
    );

    final controller = SnackbarController(getSnackBar);

    if (instantInit) {
      controller.show();
    } else {
      Engine.instance.addPostFrameCallback((_) {
        controller.show();
      });
    }
    return controller;
  }

  SnackbarController showSnackbar(BrookSnackBar snackbar) {
    final controller = SnackbarController(snackbar);
    controller.show();
    return controller;
  }

  /// A snackbar with a [title] and a [message], at the top and see-through
  /// unless the app has a [snackbarStyle]. What is given here wins over that
  /// style.
  SnackbarController snackbar(
    String title,
    String message, {
    Color? colorText,
    Duration? duration = const Duration(seconds: 3),

    /// with instantInit = false you can put snackbar on initState
    bool instantInit = true,
    SnackPosition? snackPosition,
    Widget? titleText,
    Widget? messageText,
    Widget? icon,
    bool? shouldIconPulse,
    double? maxWidth,
    EdgeInsets? margin,
    EdgeInsets? padding,
    double? borderRadius,
    Color? borderColor,
    double? borderWidth,
    Color? backgroundColor,
    Color? leftBarIndicatorColor,
    List<BoxShadow>? boxShadows,
    Gradient? backgroundGradient,
    TextButton? mainButton,
    OnTap? onTap,
    OnHover? onHover,
    bool? isDismissible,
    bool? showProgressIndicator,
    DismissDirection? dismissDirection,
    AnimationController? progressIndicatorController,
    Color? progressIndicatorBackgroundColor,
    Animation<Color>? progressIndicatorValueColor,
    SnackStyle? snackStyle,
    Curve? forwardAnimationCurve,
    Curve? reverseAnimationCurve,
    Duration? animationDuration,
    double? barBlur,
    double? overlayBlur,
    SnackbarStatusCallback? snackbarStatus,
    Color? overlayColor,
    Form? userInputForm,
  }) {
    final style = BrookRootState.maybeController?.snackbarStyle;
    final textColor =
        colorText ?? style?.textColor ?? iconColor ?? Colors.black;
    final getSnackBar = BrookSnackBar(
      snackbarStatus: snackbarStatus,
      titleText:
          titleText ??
          Text(
            title,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
      messageText:
          messageText ??
          Text(
            message,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w300,
              fontSize: 14,
            ),
          ),
      snackPosition: snackPosition ?? style?.position ?? SnackPosition.top,
      borderRadius: borderRadius ?? style?.borderRadius ?? 15,
      margin:
          margin ?? style?.margin ?? const EdgeInsets.symmetric(horizontal: 10),
      duration: duration,
      barBlur: barBlur ?? style?.barBlur ?? 7,
      backgroundColor:
          backgroundColor ??
          style?.backgroundColor ??
          Colors.grey.withValues(alpha: 0.2),
      icon: icon,
      shouldIconPulse: shouldIconPulse ?? true,
      maxWidth: maxWidth ?? style?.maxWidth,
      padding: padding ?? style?.padding ?? const EdgeInsets.all(16),
      borderColor: borderColor ?? style?.borderColor,
      borderWidth: borderWidth ?? style?.borderWidth ?? 1,
      leftBarIndicatorColor:
          leftBarIndicatorColor ?? style?.leftBarIndicatorColor,
      boxShadows: boxShadows ?? style?.boxShadows,
      // A color in the call wins over the style's gradient, which would hide it.
      backgroundGradient:
          backgroundGradient ??
          (backgroundColor == null ? style?.backgroundGradient : null),
      mainButton: mainButton,
      onTap: onTap,
      onHover: onHover,
      isDismissible: isDismissible ?? true,
      dismissDirection: dismissDirection,
      showProgressIndicator: showProgressIndicator ?? false,
      progressIndicatorController: progressIndicatorController,
      progressIndicatorBackgroundColor: progressIndicatorBackgroundColor,
      progressIndicatorValueColor: progressIndicatorValueColor,
      snackStyle: snackStyle ?? style?.snackStyle ?? SnackStyle.floating,
      forwardAnimationCurve:
          forwardAnimationCurve ??
          style?.forwardAnimationCurve ??
          Curves.easeOutCirc,
      reverseAnimationCurve:
          reverseAnimationCurve ??
          style?.reverseAnimationCurve ??
          Curves.easeOutCirc,
      animationDuration:
          animationDuration ??
          style?.animationDuration ??
          const Duration(seconds: 1),
      overlayBlur: overlayBlur ?? 0.0,
      overlayColor: overlayColor ?? Colors.transparent,
      userInputForm: userInputForm,
    );

    final controller = SnackbarController(getSnackBar);

    if (instantInit) {
      controller.show();
    } else {
      Engine.instance.addPostFrameCallback((_) {
        controller.show();
      });
    }
    return controller;
  }

  /// check if snackbar is open
  bool get isSnackbarOpen =>
      SnackbarController.isSnackbarBeingShown; //routing.isSnackbar;

  void closeAllSnackbars() {
    SnackbarController.cancelAllSnackbars();
  }

  Future<void> closeCurrentSnackbar() async {
    await SnackbarController.closeCurrentSnackbar();
  }
}
