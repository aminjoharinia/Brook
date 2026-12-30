import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:material_ui/material_ui.dart';

/// How the snackbars of an app look: `snackbarStyle:` of [BrookApp], or
/// `Brook.snackbarStyle`.
///
/// ```dart
/// BrookApp(
///   snackbarStyle: const SnackbarStyle(
///     backgroundColor: Colors.indigo,
///     textColor: Colors.white,
///     borderRadius: 12,
///     position: SnackPosition.bottom,
///   ),
///   getPages: pages,
/// );
/// ```
///
/// It is for `Brook.snackbar` and `Brook.rawSnackbar`. What a call names
/// wins over it, and what neither names stays as each of the two has it. A
/// [BrookSnackBar] you make yourself (`Brook.showSnackbar`) does not use it.
@immutable
class SnackbarStyle with Equality {
  const SnackbarStyle({
    this.backgroundColor,
    this.backgroundGradient,
    this.textColor,
    this.leftBarIndicatorColor,
    this.position,
    this.snackStyle,
    this.margin,
    this.padding,
    this.maxWidth,
    this.borderRadius,
    this.borderColor,
    this.borderWidth,
    this.boxShadows,
    this.barBlur,
    this.animationDuration,
    this.forwardAnimationCurve,
    this.reverseAnimationCurve,
  });

  final Color? backgroundColor;

  /// Shown instead of [backgroundColor], unless a call names a
  /// `backgroundColor` and no gradient.
  final Gradient? backgroundGradient;

  /// The color of the title and the message.
  final Color? textColor;

  final Color? leftBarIndicatorColor;
  final SnackPosition? position;
  final SnackStyle? snackStyle;
  final EdgeInsets? margin;
  final EdgeInsets? padding;
  final double? maxWidth;
  final double? borderRadius;
  final Color? borderColor;
  final double? borderWidth;
  final List<BoxShadow>? boxShadows;

  /// See [BrookSnackBar.barBlur].
  final double? barBlur;

  /// How long it takes to slide in, and out.
  final Duration? animationDuration;
  final Curve? forwardAnimationCurve;
  final Curve? reverseAnimationCurve;

  @override
  List get props => [
    backgroundColor,
    backgroundGradient,
    textColor,
    leftBarIndicatorColor,
    position,
    snackStyle,
    margin,
    padding,
    maxWidth,
    borderRadius,
    borderColor,
    borderWidth,
    boxShadows,
    barBlur,
    animationDuration,
    forwardAnimationCurve,
    reverseAnimationCurve,
  ];
}
