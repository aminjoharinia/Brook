import 'package:flutter/widgets.dart';

import '../../../get_rx/src/rx_types/rx_types.dart';
import '../simple/simple_builder.dart';

typedef WidgetCallback = Widget Function();

/// The [ObxWidget] is the base for all GetX reactive widgets
///
/// See also:
/// - [Obx]
/// - [ObxValue]
abstract class ObxWidget extends ObxStatelessWidget {
  const ObxWidget({super.key});
}

/// The simplest reactive widget in GetX.
///
/// Just pass your Rx variable in the root scope of the callback to have it
/// automatically registered for changes.
///
/// final _name = "GetX".obs;
/// Obx(() => Text( _name.value )),... ;
class Obx extends ObxWidget {
  final WidgetCallback builder;

  const Obx(this.builder, {super.key});

  @override
  Widget build(BuildContext context) {
    return builder();
  }
}

/// Similar to Obx, but manages a local state.
/// Pass the initial data in constructor.
/// Useful for simple local states, like toggles, visibility, themes,
/// button states, etc.
///  Sample:
///    ObxValue((data) => Switch(
///      value: data.value,
///      onChanged: (flag) => data.value = flag,
///    ),
///    false.obs,
///   ),
///
/// The first [data] is kept for as long as the widget stays in the tree, like
/// a [State] field: a parent rebuild that passes a new `false.obs` does not
/// start the value over. To switch to another Rx, give the widget a new [key].
/// The kept Rx is not closed when the widget leaves the tree.
class ObxValue<T extends RxInterface> extends ObxWidget {
  final Widget Function(T) builder;

  /// The initial data; only the first one an element sees is used.
  final T data;

  const ObxValue(this.builder, this.data, {super.key});

  @override
  StatelessElement createElement() => _ObxValueElement<T>(this);

  @override
  Widget build(BuildContext context) =>
      builder((context as _ObxValueElement<T>).data);
}

class _ObxValueElement<T extends RxInterface> extends ObxElement {
  _ObxValueElement(ObxValue<T> super.widget) : data = widget.data;

  final T data;
}
