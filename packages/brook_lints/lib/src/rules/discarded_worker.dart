/// `brook_discarded_worker` (opt-in): the worker, effect or subscription a
/// call returns is thrown away, so nothing can ever stop it.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:analyzer_plugin/utilities/range_factory.dart';

import '../brook_types.dart';
import 'worker_not_disposed.dart' show Holder, holderOf;

/// Top-level brook_state functions returning a `Worker` / `Effect`.
const workerFunctions = {
  'ever', 'everAll', 'once', 'debounce', 'interval', 'effect', 'watchRx', //
};

class DiscardedWorker extends AnalysisRule {
  static const LintCode code = LintCode(
    'brook_discarded_worker',
    "The {0} '{1}' returns is thrown away: nothing can stop it, so it runs "
        'for as long as {2} lives.',
    correctionMessage:
        'Try keeping it and disposing it, or own(...) it in a '
        'controller.',
  );

  DiscardedWorker()
    : super(
        name: 'brook_discarded_worker',
        description:
            'Reports a statement that throws away the Worker / '
            'Effect of ever, everAll, once, debounce, interval, effect or '
            'watchRx, or the StreamSubscription of an Rx listen(). Workers '
            "and effects made directly in a controller's onInit / onReady "
            'are owned by the controller and not reported (subscriptions '
            'are). Off by default: app-lifetime watchers are a valid '
            'reason to discard one.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addMethodInvocation(this, _Visitor(this));
  }
}

/// What [node] creates (`'worker'`, `'effect'`, `'subscription'`), or null.
String? createdBy(MethodInvocation node) {
  final name = node.methodName.name;
  final element = node.methodName.element;
  if (node.realTarget == null &&
      workerFunctions.contains(name) &&
      element is TopLevelFunctionElement &&
      isFrom(element, 'brook_state')) {
    return name == 'effect' ? 'effect' : 'worker';
  }
  final target = node.realTarget;
  if ((name == 'listen' || name == 'listenAndPump') &&
      target != null &&
      target.staticType != null &&
      implementsAny(target.staticType!, 'brook_state', {'BrookListenable'})) {
    return 'subscription';
  }
  return null;
}

/// Whether [node]'s value is thrown away: a statement of its own, or the
/// body of a `void` arrow function.
bool isDiscarded(Expression node) {
  final parent = node.parent;
  if (parent is ExpressionStatement) return true;
  if (parent is ExpressionFunctionBody) {
    final function = parent.parent;
    final type = switch (function) {
      FunctionExpression(:final declaredFragment?) =>
        declaredFragment.element.returnType,
      MethodDeclaration(:final declaredFragment?) =>
        declaredFragment.element.returnType,
      _ => null,
    };
    if (function is FunctionExpression &&
        function.parent is! FunctionDeclaration) {
      return false; // `onPressed: () => ever(...)`: up to the parameter type
    }
    return type is VoidType;
  }
  return false;
}

/// The class around [node] when it is a Brook controller / service.
ClassDeclaration? controllerAround(AstNode node) {
  final c = node.thisOrAncestorOfType<ClassDeclaration>();
  return c != null && holderOf(c.declaredFragment?.element) == Holder.controller
      ? c
      : null;
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final AnalysisRule rule;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final what = createdBy(node);
    if (what == null || !isDiscarded(node)) return;
    if (what != 'subscription' && _inOnInitOrOnReady(node)) return;
    final controller = controllerAround(node);
    rule.reportAtNode(
      node,
      arguments: [
        what,
        node.methodName.name,
        controller != null ? 'the controller' : 'the app',
      ],
    );
  }
}

/// Directly in a controller's `onInit` / `onReady` (not in a closure).
bool _inOnInitOrOnReady(AstNode node) {
  if (controllerAround(node) == null) return false;
  for (var p = node.parent; p != null; p = p.parent) {
    if (p is FunctionExpression) return false;
    if (p is MethodDeclaration) {
      final name = p.name.lexeme;
      return name == 'onInit' || name == 'onReady';
    }
  }
  return false;
}

/// `ever(...);` → `own(ever(...));` inside a controller / service.
class OwnDiscardedWorker extends ResolvedCorrectionProducer {
  static const _kind = FixKind(
    'brook.fix.ownDiscardedWorker',
    DartFixKindPriority.standard,
    'Wrap in own(...)',
  );

  OwnDiscardedWorker({required super.context});

  @override
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => _kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final invocation = node;
    if (invocation is! MethodInvocation ||
        controllerAround(invocation) == null) {
      return;
    }
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleInsertion(range.node(invocation).offset, 'own(');
      builder.addSimpleInsertion(range.node(invocation).end, ')');
    });
  }
}
