import 'package:material_ui/material_ui.dart';

import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

import 'overlay_pop.dart';

extension ExtensionBottomSheet on BrookInterface {
  Future<T?> bottomSheet<T>(
    Widget bottomsheet, {
    Color? backgroundColor,
    double? elevation,
    @Deprecated('It never had an effect. Remove it; the sheet stays the same.')
    bool persistent = true,
    ShapeBorder? shape,
    Clip? clipBehavior,
    Color? barrierColor,
    bool? ignoreSafeArea,
    bool isScrollControlled = false,
    bool useRootNavigator = false,
    bool isDismissible = true,
    bool enableDrag = true,
    RouteSettings? settings,
    Duration? enterBottomSheetDuration,
    Duration? exitBottomSheetDuration,
    Curve? curve,
  }) {
    return Navigator.of(overlayContext!, rootNavigator: useRootNavigator).push(
      BrookModalBottomSheetRoute<T>(
        builder: (_) => bottomsheet,
        theme: Theme.of(key.currentContext!),
        isScrollControlled: isScrollControlled,

        barrierLabel: MaterialLocalizations.of(key.currentContext!)
            .modalBarrierDismissLabel,

        backgroundColor: backgroundColor ?? Colors.transparent,
        elevation: elevation,
        shape: shape,
        removeTop: ignoreSafeArea ?? true,
        clipBehavior: clipBehavior,
        isDismissible: isDismissible,
        modalBarrierColor: barrierColor,
        settings: settings,
        enableDrag: enableDrag,
        enterBottomSheetDuration:
            enterBottomSheetDuration ?? const Duration(milliseconds: 250),
        exitBottomSheetDuration:
            exitBottomSheetDuration ?? const Duration(milliseconds: 200),
        curve: curve,
      ),
    );
  }

  void closeBottomSheet<T>({String? id, T? result}) {
    // Stop if there is no bottomsheet open
    if (isBottomSheetOpen == null || !isBottomSheetOpen!) return;

    closeOverlay(id: id, result: result);
  }

  void closeAllBottomSheets({String? id}) {
    while (isBottomSheetOpen!) {
      if (!popTopOverlay(id)) break;
    }
  }

  /// Whether a bottom sheet is open, on any navigator.
  bool? get isBottomSheetOpen => BrookOverlays.bottomSheets > 0;
}
