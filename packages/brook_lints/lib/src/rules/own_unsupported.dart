/// `brook_own_unsupported`: `own(x)` with a type `own` cannot dispose.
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

/// What `BrookLifeCycleMixin.own` disposes (keep in step with
/// `_disposerFor` in brook_state's `lib/src/di/lifecycle.dart`).
const ownedBrookTypes = {
  'Effect', 'Worker', 'Workers', 'BrookListenable', //
  'ListNotifierSingleMixin',
};
const ownedFlutterTypes = {'ChangeNotifier'};
const ownedAsyncTypes = {'StreamSubscription', 'StreamController', 'Timer'};

/// Supertypes of the owned types: a value of one of these static types may
/// be an owned type at run time, so it is not reported.
const _maybeOwned = {
  'dart:core': {'Object', 'Sink'},
  'dart:async': {'EventSink', 'StreamSink', 'StreamConsumer'},
  'flutter': {'Listenable', 'ValueListenable'},
  'brook_state': {'RxInterface', 'ScheduledReaction'},
};

class OwnUnsupported extends AnalysisRule {
  static const LintCode code = LintCode(
    'brook_own_unsupported',
    "own() cannot dispose a '{0}': it throws when the controller starts.",
    correctionMessage:
        'Try onDispose(() => ...), or own() an Effect, Worker, Rx, Computed, '
        'ChangeNotifier, StreamSubscription, StreamController or Timer.',
    severity: DiagnosticSeverity.WARNING,
  );

  OwnUnsupported()
      : super(
          name: 'brook_own_unsupported',
          description:
              "Reports own(x) on a Brook controller or service when the type "
              "of x is not one own() knows how to dispose.",
        );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
      RuleVisitorRegistry registry, RuleContext context) {
    registry.addMethodInvocation(this, _Visitor(this));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final AnalysisRule rule;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name != 'own') return;
    if (!isBrookOwn(node.methodName.element)) return;
    final args = node.argumentList.arguments;
    if (args.length != 1 || args.first is NamedArgument) return;
    final arg = args.first.argumentExpression;
    final type = arg.staticType;
    if (type == null || !_unsupported(type)) return;
    rule.reportAtNode(arg,
        arguments: [type.getDisplayString()]);
  }
}

/// Whether [element] is `own` of Brook's lifecycle mixin.
bool isBrookOwn(Element? element) =>
    element is MethodElement &&
    element.enclosingElement?.name == 'BrookLifeCycleMixin' &&
    isFrom(element, 'brook_state');

bool _unsupported(DartType type) {
  if (type is FunctionType) return true; // own(() => ...) meant onDispose
  if (type is! InterfaceType) return false; // dynamic, type parameters ...
  if (implementsAny(type, 'brook_state', ownedBrookTypes) ||
      implementsAny(type, 'flutter', ownedFlutterTypes) ||
      implementsAny(type, 'dart:async', ownedAsyncTypes)) {
    return false;
  }
  for (final MapEntry(key: package, value: names) in _maybeOwned.entries) {
    if (names.contains(type.element.name) && isFrom(type.element, package)) {
      return false;
    }
  }
  return true;
}

/// `own(f);` → `onDispose(f);`, and `own(x);` → `onDispose(() =>
/// x.dispose());` (or `close` / `cancel`, whichever `x` has) when `x` is a
/// name or a chain of names. Only for a statement: `own` returns its
/// argument, `onDispose` returns nothing.
class OwnToOnDispose extends ResolvedCorrectionProducer {
  static const _kind = FixKind(
    'brook.fix.ownToOnDispose',
    DartFixKindPriority.standard,
    'Use onDispose(...) instead',
  );

  OwnToOnDispose({required super.context});

  @override
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => _kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final arg = node;
    if (arg is! Expression) return;
    final invocation = arg.parent?.parent;
    if (invocation is! MethodInvocation ||
        invocation.parent is! ExpressionStatement) {
      return;
    }
    final type = arg.staticType;
    final String replacement;
    if (type is FunctionType) {
      replacement = arg.toSource();
    } else if (type is InterfaceType) {
      final method = ['dispose', 'close', 'cancel'].firstWhere(
        (m) => _callableWithoutArgs(type, m),
        orElse: () => '',
      );
      // Only a name or a chain of names: anything else (`own(Box())`)
      // would run again, later, inside the closure.
      if (method.isEmpty || !_isNameChain(arg)) return;
      replacement = '() => ${arg.toSource()}.$method()';
    } else {
      return;
    }
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(
          range.node(invocation.methodName), 'onDispose');
      builder.addSimpleReplacement(range.node(arg), replacement);
    });
  }
}

/// `box`, `this.box`, `a.b.c`: reading it twice gives the same object.
bool _isNameChain(Expression e) => switch (e) {
      Identifier() => true,
      ThisExpression() => true,
      PropertyAccess(:final target?, isNullAware: false) =>
        _isNameChain(target),
      _ => false,
    };

bool _callableWithoutArgs(InterfaceType type, String name) {
  final method = type.lookUpMethod(name, type.element.library);
  if (method == null || method.isStatic) return false;
  return !method.formalParameters.any((p) => p.isRequired);
}
