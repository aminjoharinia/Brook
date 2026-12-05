/// What a page's `binding` / `bindings` take. Extend [Binding] (returns a
/// list of `Bind`s); a class implementing `BindingsInterface<void>` whose
/// `dependencies()` calls `Fluxy.put` / `lazyPut` works too.
// ignore: one_member_abstracts
abstract class BindingsInterface<T> {
  T dependencies();
}
