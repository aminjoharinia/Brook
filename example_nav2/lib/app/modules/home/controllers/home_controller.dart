import 'package:fluxy/fluxy.dart';

class HomeController extends FluxyController {}

/// Registered by the page's binding, closed with the page.
final homeController = Dep(() => HomeController());
