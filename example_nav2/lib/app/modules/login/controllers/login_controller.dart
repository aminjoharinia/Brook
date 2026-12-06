import 'package:fluxy/fluxy.dart';

class LoginController extends FluxyController {}

/// Registered by the page's binding, closed with the page.
final loginController = Dep(() => LoginController());
