import 'package:fluxy/fluxy.dart';

class ProfileController extends FluxyController {}

/// Registered by the page's binding, closed with the page.
final profileController = Dep(() => ProfileController());
