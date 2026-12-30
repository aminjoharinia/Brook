/// How the arguments of a page are saved for state restoration, for
/// `BrookPage(restorableArguments: ...)`.
///
/// ```dart
/// BrookPage(
///   name: productRoute.name,
///   page: () => const ProductView(),
///   restorableArguments: RestorableArguments<Product>(
///     save: (product) => product.toJson(),
///     restore: (saved) => Product.fromJson(saved),
///   ),
/// )
/// ```
///
/// Text, numbers, booleans and no arguments at all need none.
class RestorableArguments<A> {
  const RestorableArguments({required this.save, required this.restore});

  /// Gives something `jsonEncode` takes. Keep it small, an id rather than all
  /// of the data: the system limits how much an app can save.
  final Object? Function(A arguments) save;

  /// Makes the arguments again from what `jsonDecode` gives back.
  final A Function(dynamic saved) restore;

  /// Whether [save] takes [arguments].
  bool accepts(Object? arguments) => arguments is A;

  Object? saveAny(Object? arguments) => save(arguments as A);
}
