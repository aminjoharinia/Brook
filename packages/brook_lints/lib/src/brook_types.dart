/// Recognising Brook, Flutter and SDK declarations by name and library, so
/// the rules work whichever Brook file declares them.
library;

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

/// Whether [element] is declared in a library of package [package]
/// (`brook_state`) or in the SDK library [package] (`dart:async`).
bool isFrom(Element? element, String package) {
  final uri = element?.library?.uri;
  if (uri == null) return false;
  if (package.startsWith('dart:')) return uri.toString() == package;
  return uri.scheme == 'package' &&
      uri.pathSegments.isNotEmpty &&
      uri.pathSegments.first == package;
}

/// Whether [type] or one of its supertypes is a class named one of [names]
/// declared in [package].
bool implementsAny(DartType type, String package, Set<String> names) {
  if (type is! InterfaceType) return false;
  bool match(InterfaceType t) =>
      names.contains(t.element.name) && isFrom(t.element, package);
  return match(type) || type.allSupertypes.any(match);
}
