// ignore: one_member_abstracts
abstract class BindingsInterface<T> {
  T dependencies();
}

/// [Bindings] should be extended or implemented.
/// When using `FluxyApp`, all `FluxyPage`s and navigation
/// methods (like Fluxy.to()) have a `binding` property that takes an
/// instance of Bindings to manage the
/// dependencies() (via Fluxy.put()) for the Route you are opening.
// ignore: one_member_abstracts
@Deprecated('Use Binding instead')
abstract class Bindings extends BindingsInterface<void> {
  @override
  void dependencies();
}

typedef BindingBuilderCallback = void Function();
