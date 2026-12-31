import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The content of `Brook.defaultDialog`: it scrolls when it does not fit.
///
/// An `Expanded` or a `Flexible`, also one that an `Obx` or another widget
/// builds, gets the height there is instead, as in a `Column`, and scrolls
/// itself.
class DialogContent extends StatelessWidget {
  const DialogContent({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _Available(
    child: SingleChildScrollView(primary: false, child: _Slot(child: child)),
  );
}

/// Around the scroll view: knows the height there is, which a scroll view
/// does not tell its child. (A LayoutBuilder would, but a dialog asks its
/// content for its intrinsic width, and that throws.)
class _Available extends SingleChildRenderObjectWidget {
  const _Available({required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAvailable();
}

class _RenderAvailable extends RenderProxyBox {
  _RenderSlot? _slot;

  @override
  void performLayout() {
    final slot = _slot;
    // The constraints the scroll view gives the slot stay the same when the
    // height changes (the keyboard opens), so it would keep its old height.
    if (slot != null &&
        slot.attached &&
        slot._available != constraints.maxHeight) {
      invokeLayoutCallback<BoxConstraints>((_) => slot.markNeedsLayout());
    }
    super.performLayout();
  }
}

/// In the scroll view: takes an `Expanded` as a `Column` does.
class _Slot extends SingleChildRenderObjectWidget {
  const _Slot({required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSlot();
}

class _RenderSlot extends RenderProxyBox {
  double _available = double.infinity;

  @override
  void setupParentData(RenderObject child) {
    // What Expanded and Flexible write to.
    if (child.parentData is! FlexParentData) {
      child.parentData = FlexParentData();
    }
  }

  BoxConstraints _childConstraints(BoxConstraints constraints) {
    final data = child!.parentData! as FlexParentData;
    if ((data.flex ?? 0) == 0 || !_available.isFinite) return constraints;
    final tight = (data.fit ?? FlexFit.tight) == FlexFit.tight;
    return constraints.copyWith(
      minHeight: tight ? _available : 0,
      maxHeight: _available,
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      child!.getDryLayout(_childConstraints(constraints));

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => child!.getDryBaseline(_childConstraints(constraints), baseline);

  @override
  void performLayout() {
    var ancestor = parent;
    while (ancestor is! _RenderAvailable) {
      ancestor = ancestor!.parent;
    }
    ancestor._slot = this;
    _available = ancestor.constraints.maxHeight;
    child!.layout(_childConstraints(constraints), parentUsesSize: true);
    size = child!.size;
  }
}
