import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';

/// The looks to choose from. `ExampleApp` starts with [app].
enum SnackbarLook {
  app(
    SnackbarStyle(
      backgroundColor: Color(0xFF1B3A57),
      textColor: Colors.white,
      position: SnackPosition.bottom,
      margin: EdgeInsets.fromLTRB(16, 0, 16, 88),
      borderRadius: 12,
    ),
  ),
  sunset(
    SnackbarStyle(
      backgroundGradient: LinearGradient(
        colors: [Color(0xFFB3261E), Color(0xFF7A3E9D)],
      ),
      textColor: Colors.white,
      position: SnackPosition.top,
      margin: EdgeInsets.all(16),
      borderRadius: 24,
      animationDuration: Duration(milliseconds: 400),
    ),
  ),

  /// Brook's own look: see-through, at the top.
  plain(null);

  const SnackbarLook(this.style);
  final SnackbarStyle? style;
}

/// App-wide, as the look is for every snackbar of the app.
class MessagesController extends BrookController {
  final look = SnackbarLook.app.obs;
  final taps = 0.obs;

  /// The snackbars shown from now on look like this.
  void setLook(SnackbarLook value) {
    look.value = value;
    Brook.snackbarStyle = value.style;
  }
}

final messages = Dep(() => MessagesController());
