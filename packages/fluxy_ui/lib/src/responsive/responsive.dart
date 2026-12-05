import 'package:flutter/widgets.dart';

/// A window size class, from the width of the window the app is drawn in.
enum ScreenType { watch, phone, tablet, desktop }

/// Where one [ScreenType] ends and the next begins, in logical pixels of
/// window width. A width below [phone] is a watch, from [phone] a phone,
/// from [tablet] a tablet, from [desktop] a desktop.
@immutable
class ScreenBreakpoints {
  final double phone;
  final double tablet;
  final double desktop;

  const ScreenBreakpoints({
    this.phone = 300,
    this.tablet = 600,
    this.desktop = 1200,
  }) : assert(phone <= tablet && tablet <= desktop);

  ScreenType typeFor(double width) {
    if (width >= desktop) return ScreenType.desktop;
    if (width >= tablet) return ScreenType.tablet;
    if (width >= phone) return ScreenType.phone;
    return ScreenType.watch;
  }

  @override
  bool operator ==(Object other) =>
      other is ScreenBreakpoints &&
      other.phone == phone &&
      other.tablet == tablet &&
      other.desktop == desktop;

  @override
  int get hashCode => Object.hash(phone, tablet, desktop);
}

/// Gives the widgets below it other [ScreenBreakpoints] than the defaults.
class ScreenBreakpointsScope extends InheritedWidget {
  final ScreenBreakpoints breakpoints;

  const ScreenBreakpointsScope({
    super.key,
    required this.breakpoints,
    required super.child,
  });

  /// The nearest [ScreenBreakpointsScope]' value, or the defaults.
  static ScreenBreakpoints of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ScreenBreakpointsScope>()
          ?.breakpoints ??
      const ScreenBreakpoints();

  @override
  bool updateShouldNotify(ScreenBreakpointsScope oldWidget) =>
      breakpoints != oldWidget.breakpoints;
}

/// Screen size helpers that read the window through [MediaQuery], so the
/// widget calling them rebuilds when the window is resized or split.
extension ResponsiveContext on BuildContext {
  /// The [ScreenType] of the window's width, by the nearest [ScreenBreakpointsScope].
  ScreenType get screenType =>
      ScreenBreakpointsScope.of(this).typeFor(MediaQuery.sizeOf(this).width);

  /// The value given for the current [screenType]. When that one is not
  /// given: the nearest smaller screen type's value, then the nearest
  /// larger one's. At least one value must be given.
  T responsive<T>({T? watch, T? phone, T? tablet, T? desktop}) {
    final values = [watch, phone, tablet, desktop];
    assert(values.any((v) => v != null), 'responsive() needs a value');
    return _pick(values, screenType.index) as T;
  }

  /// [percent] % of the window height: `context.hp(50)`.
  double hp(num percent) => MediaQuery.sizeOf(this).height * percent / 100;

  /// [percent] % of the window width: `context.wp(30)`.
  double wp(num percent) => MediaQuery.sizeOf(this).width * percent / 100;
}

/// Builds the widget for the current [ScreenType].
///
/// When the builder for the current type is not given, the nearest smaller
/// type's builder is used, then the nearest larger one's:
///
/// ```dart
/// ScreenTypeBuilder(
///   phone: (context) => const ListPage(),
///   desktop: (context) => const ListAndDetailPage(),
/// ) // a tablet gets ListPage, a watch ListPage too
/// ```
class ScreenTypeBuilder extends StatelessWidget {
  final WidgetBuilder? watch;
  final WidgetBuilder? phone;
  final WidgetBuilder? tablet;
  final WidgetBuilder? desktop;

  const ScreenTypeBuilder({
    super.key,
    this.watch,
    this.phone,
    this.tablet,
    this.desktop,
  }) : assert(
         watch != null || phone != null || tablet != null || desktop != null,
         'ScreenTypeBuilder needs a builder',
       );

  @override
  Widget build(BuildContext context) {
    final builder = _pick([
      watch,
      phone,
      tablet,
      desktop,
    ], context.screenType.index) as WidgetBuilder;
    return builder(context);
  }
}

/// [values] in [ScreenType] order: the one at [index], else the nearest
/// below it, else the nearest above it.
Object? _pick(List<Object?> values, int index) {
  for (var i = index; i >= 0; i--) {
    if (values[i] != null) return values[i];
  }
  for (var i = index + 1; i < values.length; i++) {
    if (values[i] != null) return values[i];
  }
  return null;
}
