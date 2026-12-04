/// `fluxy_rx_in_build`: an Rx, `Computed`, effect or worker created while a
/// widget builds, so a new one replaces it on every build.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

import '../fluxy_types.dart';

/// Classes whose instances hold reactive state.
const reactiveTypes = {'FluxyListenable', 'Computed', 'Effect'};

/// Top-level functions that create an effect or a worker.
const creatingFunctions = {
  'effect', 'ever', 'everAll', 'once', 'debounce', 'interval', //
};

/// Fluxy widgets whose builder closure runs on every build.
const builderWidgets = {
  'Obx', 'ObxValue', 'FluxyX', 'FluxyBuilder', 'MixinBuilder', //
  'ValueBuilder',
};

class RxInBuild extends AnalysisRule {
  static const LintCode code = LintCode(
    'fluxy_rx_in_build',
    "'{0}' creates a new {1} each time this {2} runs: {3}.",
    correctionMessage: 'Try creating it once: in a controller, or a State '
        'field.',
    severity: DiagnosticSeverity.WARNING,
  );

  RxInBuild()
      : super(
          name: 'fluxy_rx_in_build',
          description: 'Reports .obs, Rx / Computed / Effect constructors, '
              'effect() and workers (ever, debounce ...) called directly in '
              'a build method or a builder closure (Obx, FluxyX, a closure '
              'taking a BuildContext): they run again on every build. Code '
              'in closures that run later (onPressed ...) is not reported, '
              "nor `x ??= 0.obs`, nor ObxValue's initial data.",
        );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
      RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(this);
    registry
      ..addPrefixedIdentifier(this, visitor)
      ..addPropertyAccess(this, visitor)
      ..addInstanceCreationExpression(this, visitor)
      ..addMethodInvocation(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final AnalysisRule rule;

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (_isObs(node.identifier)) _check(node, 'Rx');
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    if (_isObs(node.propertyName)) _check(node, 'Rx');
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.staticType;
    if (type == null || !implementsAny(type, 'fluxy_state', reactiveTypes)) {
      return;
    }
    final name = node.constructorName.type.name.lexeme;
    _check(node, name == 'Computed' || name == 'Effect' ? name : 'Rx');
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target != null) return;
    final name = node.methodName.name;
    if (!creatingFunctions.contains(name)) return;
    final element = node.methodName.element;
    if (element is! TopLevelFunctionElement ||
        !isFrom(element, 'fluxy_state')) {
      return;
    }
    _check(node, name == 'effect' ? 'Effect' : 'worker');
  }

  void _check(Expression node, String what) {
    final where = buildContextOf(node);
    if (where == null) return;
    final effect = what == 'worker' || what == 'Effect'
        ? 'the earlier ones keep running'
        : 'its value and listeners start over';
    rule.reportAtNode(node, arguments: [_shorten(node), what, where, effect]);
  }
}

String _shorten(Expression node) {
  final s = node.toSource();
  return s.length <= 30 ? s : '${s.substring(0, 27)}...';
}

/// Whether [name] is the `.obs` getter of a fluxy_state extension.
bool _isObs(SimpleIdentifier name) {
  if (name.name != 'obs') return false;
  final element = name.element;
  return element != null &&
      element.enclosingElement is ExtensionElement &&
      isFrom(element, 'fluxy_state');
}

/// Where [node] runs while a widget builds: `'build method'`, `'Obx
/// builder'` …, or null when it runs at another time (a closure called
/// later, a field initializer, `x ??= …`).
String? buildContextOf(AstNode node) {
  AstNode child = node;
  for (var p = node.parent; p != null; child = p, p = p.parent) {
    if (p is AssignmentExpression &&
        p.operator.type == TokenType.QUESTION_QUESTION_EQ &&
        identical(child, p.rightHandSide)) {
      return null; // created once, kept
    }
    if (_isObxValueData(child)) return null;
    if (p is FunctionExpression) {
      if (p.parent is FunctionDeclaration) return null; // local function
      return _builderName(p);
    }
    if (p is MethodDeclaration) {
      return p.name.lexeme == 'build' && _takesBuildContext(p.parameters)
          ? 'build method'
          : null;
    }
    if (p is FunctionDeclaration ||
        p is ConstructorDeclaration ||
        p is FieldDeclaration ||
        p is TopLevelVariableDeclaration) {
      return null;
    }
  }
  return null;
}

/// `ObxValue(builder, data)`: the second argument is its documented
/// initial state; the widget keeps the first one it gets, so a new one made
/// on a later build is dropped.
bool _isObxValueData(AstNode node) {
  final list = node.parent;
  if (list is! ArgumentList || node is NamedArgument) return false;
  final creation = list.parent;
  return creation is InstanceCreationExpression &&
      _isFluxyWidget(creation, {'ObxValue'}) &&
      list.arguments.indexOf(node as Argument) == 1;
}

/// The kind of builder [f] is, or null when it is a closure called later.
String? _builderName(FunctionExpression f) {
  if (_takesBuildContext(f.parameters)) return 'builder';
  AstNode? arg = f.parent;
  if (arg is NamedArgument) {
    if (arg.name.lexeme != 'builder') return null;
    arg = arg.parent;
  } else if (arg is ArgumentList && arg.arguments.firstOrNull != f) {
    return null;
  }
  final creation = arg?.parent;
  if (arg is! ArgumentList || creation is! InstanceCreationExpression) {
    return null;
  }
  if (!_isFluxyWidget(creation, builderWidgets)) return null;
  return '${creation.constructorName.type.name.lexeme} builder';
}

bool _isFluxyWidget(InstanceCreationExpression creation, Set<String> names) {
  final element = creation.constructorName.type.element;
  return element != null &&
      names.contains(element.name) &&
      isFrom(element, 'fluxy_state');
}

bool _takesBuildContext(FormalParameterList? parameters) =>
    parameters?.parameters.any((p) {
      final type = p.declaredFragment?.element.type;
      return type != null && implementsAny(type, 'flutter', {'BuildContext'});
    }) ??
    false;
