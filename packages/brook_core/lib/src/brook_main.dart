import 'brook_interface.dart';

class _BrookImpl extends BrookInterface {}

/// The Brook object: navigation, dialogs, snackbars, locale, test resets
/// and the other app-wide helpers, added to it by each Brook package
/// through extensions on [BrookInterface] (`Brook.to(...)`, `Brook.back()`,
/// `Brook.reset()`, ...). No context needed.
// ignore: non_constant_identifier_names
final Brook = _BrookImpl();
