/// Brook navigation: the router (`BrookApp`, `BrookPage`, `Brook.to` /
/// `toNamed` / `back` …), redirects, nested outlets, transitions, dialogs,
/// bottom sheets and snackbars.
library;

export 'package:brook_state/locales.dart' show Translations;

export 'src/app/brook_app.dart';
export 'src/app/brook_cupertino_app.dart';
export 'src/app/reset.dart';
export 'src/app/test_kit.dart';
export 'src/facade/app_ext.dart';
export 'src/facade/bottom_sheet_ext.dart';
export 'src/facade/dialog_ext.dart';
export 'src/facade/navigation_ext.dart';
export 'src/facade/overlay_ext.dart';
export 'src/facade/snackbar_ext.dart';
export 'src/facade/window_ext.dart';
export 'src/overlays/bottom_sheet_route.dart';
export 'src/overlays/overlay_tracker.dart';
export 'src/overlays/snackbar.dart';
export 'src/overlays/snackbar_controller.dart';
export 'src/overlays/snackbar_style.dart';
export 'src/router/brook_delegate.dart';
export 'src/router/brook_navigator.dart';
export 'src/router/information_parser.dart';
export 'src/router/navigation_interface.dart';
export 'src/router/route_observer.dart';
export 'src/router/router_outlet.dart';
export 'src/router/url_strategy/url_strategy.dart';
export 'src/routing/brook_page.dart';
export 'src/routing/brook_route.dart';
export 'src/routing/nav_request.dart';
export 'src/routing/nav_stack.dart';
export 'src/routing/page_settings.dart';
export 'src/routing/restorable_arguments.dart';
export 'src/routing/route_match.dart';
export 'src/routing/route_table.dart';
export 'src/transitions/circular_reveal_clipper.dart';
export 'src/transitions/custom_transition.dart';
export 'src/transitions/default_transitions.dart';
export 'src/transitions/motion_transitions.dart'
    show DepthTransition, LiquidTransition, LiquidClipper, TapRevealTransition;
export 'src/transitions/outline_icon.dart';
export 'src/transitions/outline_transition.dart' show OutlineTransition;
export 'src/transitions/page_route.dart';
export 'src/transitions/transition.dart';
export 'src/transitions/transition_mixin.dart';
