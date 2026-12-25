import 'package:material_ui/material_ui.dart';

import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

import 'overlay_pop.dart';

extension OverlayExt on BrookInterface {
  Future<T> showOverlay<T>({
    required Future<T> Function() asyncFunction,
    Color opacityColor = Colors.black,
    Widget? loadingWidget,
    double opacity = .5,
  }) async {
    final navigatorState = Navigator.of(
      Brook.overlayContext!,
      rootNavigator: false,
    );
    final overlayState = navigatorState.overlay!;

    final overlayEntryOpacity = OverlayEntry(
      builder: (context) {
        return Opacity(
          opacity: opacity,
          child: Container(color: opacityColor),
        );
      },
    );
    final overlayEntryLoader = OverlayEntry(
      builder: (context) {
        return loadingWidget ??
            const Center(
              child: SizedBox(height: 90, width: 90, child: Text('Loading...')),
            );
      },
    );
    overlayState.insert(overlayEntryOpacity);
    overlayState.insert(overlayEntryLoader);

    try {
      return await asyncFunction();
    } finally {
      // Also when asyncFunction throws an Error (not only an Exception).
      overlayEntryLoader.remove();
      overlayEntryOpacity.remove();
    }
  }

  /// Returns true if a Snackbar, Dialog or BottomSheet is currently OPEN
  bool get isOverlaysOpen =>
      (isSnackbarOpen || isDialogOpen! || isBottomSheetOpen!);

  /// Returns true if there is no Snackbar, Dialog or BottomSheet open
  bool get isOverlaysClosed =>
      (!isSnackbarOpen && !isDialogOpen! && !isBottomSheetOpen!);

  void closeAllDialogsAndBottomSheets(String? id) {
    closeOverlaysOf(OverlayKind.values.toSet(), all: true, id: id);
  }

  /// Close the current overlay returning the [result], if provided
  void closeOverlay<T>({String? id, T? result}) {
    popTopOverlay(id, result);
  }

  void closeAllOverlays() {
    closeAllDialogsAndBottomSheets(null);
    closeAllSnackbars();
  }

  /// Closes the open snackbars, dialogs and bottom sheets; the flags leave a
  /// kind open.
  ///
  /// With [closeAll] false, only the snackbar on screen, the newest dialog and
  /// the newest bottom sheet close; snackbars waiting for their turn follow.
  /// The newest dialog or sheet it closes gets the [result].
  ///
  /// [id] is for when you are using nested navigation,
  /// as explained in documentation
  void close<T extends Object>({
    bool closeAll = true,
    bool closeSnackbar = true,
    bool closeDialog = true,
    bool closeBottomSheet = true,
    String? id,
    T? result,
  }) {
    if (closeSnackbar) {
      closeAll ? closeAllSnackbars() : closeCurrentSnackbar();
    }
    closeOverlaysOf(
      {
        if (closeDialog) OverlayKind.dialog,
        if (closeBottomSheet) OverlayKind.bottomSheet,
      },
      all: closeAll,
      id: id,
      result: result,
    );
  }
}
