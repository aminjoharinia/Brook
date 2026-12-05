import 'package:flutter/widgets.dart';

import 'package:fluxy_core/fluxy_core.dart';
import 'package:fluxy_state/fluxy_state.dart';

/// FluxyView is a great way of quickly access your Controller
/// without having to call `Fluxy.find<AwesomeController>()` yourself.
///
/// Sample:
/// ```
/// class AwesomeController extends FluxyController {
///   final String title = 'My Awesome View';
/// }
///
/// class AwesomeView extends FluxyView<AwesomeController> {
///   /// if you need you can pass the tag for
///   /// Fluxy.find<AwesomeController>(tag:"myTag");
///   @override
///   final String tag = "myTag";
///
///   AwesomeView({Key key}):super(key:key);
///
///   @override
///   Widget build(BuildContext context) {
///     return Container(
///       padding: EdgeInsets.all(20),
///       child: Text( controller.title ),
///     );
///   }
/// }
///``
abstract class FluxyView<T> extends StatelessWidget {
  const FluxyView({super.key});

  final String? tag = null;

  T get controller => Fluxy.find<T>(tag: tag)!;

  @override
  Widget build(BuildContext context);
}
