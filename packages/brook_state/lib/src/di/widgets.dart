import 'package:flutter/widgets.dart';

import 'scope.dart';

/// Gives [child] its own [BrookScope]: [dependencies] run inside it (a
/// `Dep.register()` / `Dep.put()` there registers in it), and everything in
/// it is closed when this widget goes.
///
/// `handle.of(context)` below it looks in this scope, then the enclosing
/// ones, then the root.
class DependencyScope extends StatefulWidget {
  const DependencyScope({
    super.key,
    this.name,
    this.dependencies,
    required this.child,
  });

  /// For logs and errors.
  final String? name;

  /// Registers the scope's dependencies (runs once, inside the scope).
  final void Function()? dependencies;

  final Widget child;

  /// The scope of the nearest [DependencyScope] (or a page with bindings)
  /// above [context], or null.
  static BrookScope? maybeOf(BuildContext context) {
    final element = context.getElementForInheritedWidgetOfExactType<
      ScopeProvider
    >();
    return (element?.widget as ScopeProvider?)?.scope;
  }

  /// [maybeOf], or the root scope.
  static BrookScope of(BuildContext context) =>
      maybeOf(context) ?? BrookScope.root;

  @override
  State<DependencyScope> createState() => _DependencyScopeState();
}

class _DependencyScopeState extends State<DependencyScope> {
  late final BrookScope _scope;

  @override
  void initState() {
    super.initState();
    _scope = BrookScope(
      name: widget.name,
      parent: DependencyScope.maybeOf(context),
    );
    final dependencies = widget.dependencies;
    if (dependencies != null) _scope.run(dependencies);
  }

  @override
  void dispose() {
    _scope.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScopeProvider(scope: _scope, child: widget.child);
}

/// Makes [scope] the scope of [child] for [DependencyScope.of] and
/// `Dep.of`. It doesn't close the scope; whoever made it does (a
/// page route closes its page scope when it's disposed).
class ScopeProvider extends InheritedWidget {
  const ScopeProvider({super.key, required this.scope, required super.child});

  final BrookScope scope;

  @override
  bool updateShouldNotify(ScopeProvider oldWidget) =>
      !identical(scope, oldWidget.scope);
}
