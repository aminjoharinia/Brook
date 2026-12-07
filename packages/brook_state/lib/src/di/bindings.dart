/// What a page's `binding` / `bindings` take. [dependencies] runs inside
/// the page's scope when the page is first built: `Dep.register()` /
/// `Dep.put()` there give the page its own instances, closed with the page.
///
/// ```dart
/// final product = Dep(() => ProductController());
///
/// class ProductBinding extends Binding {
///   @override
///   void dependencies() => product.register();
/// }
/// ```
// ignore: one_member_abstracts
abstract class Binding {
  void dependencies();
}
