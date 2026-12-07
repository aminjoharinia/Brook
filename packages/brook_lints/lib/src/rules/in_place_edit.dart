/// `brook_in_place_edit`: a write into an object read out of an Rx (an item
/// of an `RxList` / `RxMap`, or its `.value` / `.peek`), which changes the
/// data without telling the Rx, so nothing rebuilds.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:analyzer_plugin/utilities/range_factory.dart';

import '../brook_types.dart';

/// Calls that change a List / Map / Set in place.
const mutatingMethods = {
  'add', 'addAll', 'addEntries', 'insert', 'insertAll', 'putIfAbsent', //
  'remove', 'removeAt', 'removeLast', 'removeRange', 'removeWhere',
  'retainWhere', 'clear', 'setAll', 'setRange', 'replaceRange', 'fillRange',
  'sort', 'shuffle', 'update', 'updateAll',
};

/// On a `dynamic` receiver these names are too common outside collections
/// (`TextEditingController.clear`, `Timer` …): only reported on a typed
/// List / Map / Set.
const _ambiguousOnDynamic = {'clear', 'remove', 'update'};

/// Calls after the edit that make the Rx notify anyway.
const _notifyingAfter = {'refresh', 'trigger'};

class InPlaceEdit extends AnalysisRule {
  static const LintCode code = LintCode(
    'brook_in_place_edit',
    "This changes {0} in place: '{1}' is not told, so widgets reading it do "
        'not rebuild.',
    correctionMessage: "Try writing a new value through '{1}': patch, setIn "
        '/ updateIn, replaceItem, or an assignment to an item.',
    severity: DiagnosticSeverity.WARNING,
  );

  InPlaceEdit()
      : super(
          name: 'brook_in_place_edit',
          description: 'Reports assignments, ++ / -- and List / Map / Set '
              "edits on an object read out of an Rx (rows[i]['qty'] = 3, "
              'rows[i].tags.add(t), list.value.add(x), map.peek[k] = v): '
              'the Rx does not notify. Writes through the Rx itself '
              '(rows[i] = v, rows.add(v), rx.value = v) and writes to an Rx '
              'inside an item are fine. Not reported when the same block '
              'later calls refresh() / trigger() on that Rx, nor in test/.',
        );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
      RuleVisitorRegistry registry, RuleContext context) {
    // Tests poke at state in place on purpose (aliasing checks, fixtures).
    if (context.isInTestDirectory) return;
    final visitor = _Visitor(this);
    registry
      ..addAssignmentExpression(this, visitor)
      ..addPostfixExpression(this, visitor)
      ..addPrefixExpression(this, visitor)
      ..addMethodInvocation(this, visitor);
  }
}

/// Where an edited object came from: [rx] (the Rx expression) and how it
/// was read out of it.
class RxRoot {
  RxRoot(this.rx, {required this.raw});

  final Expression rx;

  /// Through `.value` / `.peek` (the whole collection) rather than an item.
  final bool raw;

  String get what => raw
      ? "the value of '${rx.toSource()}'"
      : "an item of '${rx.toSource()}'";
}

bool _isRx(DartType? type) =>
    type != null && implementsAny(type, 'brook_state', {'BrookListenable'});

bool _isRxCollection(DartType? type) =>
    type != null &&
    implementsAny(type, 'brook_state', {'RxList', 'RxMap', 'RxSet'});

Expression _strip(Expression e) => switch (e) {
      ParenthesizedExpression(:final expression) => _strip(expression),
      PostfixExpression(:final operand, :final operator)
          when operator.type == TokenType.BANG =>
        _strip(operand),
      _ => e,
    };

/// The Rx [e] reads an object out of, walking down its targets: `rows[i]`,
/// `rows.first`, `rows.firstWhere(…)`, `rx.value`, `rx.peek`, with any
/// property / index reads on top (`rows[i].tags`). Null when [e] is not
/// read out of an Rx, or is an Rx itself.
RxRoot? findRxRoot(Expression e) {
  e = _strip(e);
  switch (e) {
    case IndexExpression(:final realTarget):
      final target = _strip(realTarget);
      if (_isRxCollection(target.staticType)) return RxRoot(target, raw: false);
      return findRxRoot(target);
    case PropertyAccess(:final realTarget, :final propertyName):
      return _property(_strip(realTarget), propertyName.name);
    case PrefixedIdentifier(:final prefix, :final identifier):
      return _property(prefix, identifier.name);
    case MethodInvocation(:final realTarget?, :final methodName)
        when const {'elementAt', 'firstWhere', 'lastWhere', 'singleWhere'}
                .contains(methodName.name) &&
            _isRxCollection(_strip(realTarget).staticType):
      return RxRoot(_strip(realTarget), raw: false);
    default:
      return null;
  }
}

RxRoot? _property(Expression target, String name) {
  if (_isRx(target.staticType)) {
    if (name == 'value' || name == 'peek') return RxRoot(target, raw: true);
    if (_isRxCollection(target.staticType) &&
        const {'first', 'last', 'single'}.contains(name)) {
      return RxRoot(target, raw: false);
    }
    return null;
  }
  return findRxRoot(target);
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final AnalysisRule rule;

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    _checkWrite(node, node.leftHandSide);
  }

  @override
  void visitPostfixExpression(PostfixExpression node) {
    final op = node.operator.type;
    if (op == TokenType.PLUS_PLUS || op == TokenType.MINUS_MINUS) {
      _checkWrite(node, node.operand);
    }
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    final op = node.operator.type;
    if (op == TokenType.PLUS_PLUS || op == TokenType.MINUS_MINUS) {
      _checkWrite(node, node.operand);
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    if (!mutatingMethods.contains(name)) return;
    final target = node.realTarget;
    if (target == null || node.isCascaded) return;
    final receiver = _strip(target);
    final type = receiver.staticType;
    if (type == null || _isRx(type)) return; // the Rx notifies itself
    final typed = implementsAny(type, 'dart:core', {'Iterable', 'Map'});
    if (!typed && !(type is DynamicType && !_ambiguousOnDynamic.contains(name))) {
      return;
    }
    // `rows[i].add(x)`, `rows.value.add(x)` (the receiver is the raw value).
    final root = findRxRoot(receiver);
    if (root == null) return;
    _report(node, root);
  }

  /// [node] writes to [target] (`target = …`, `target++`).
  void _checkWrite(Expression node, Expression target) {
    final lhs = _strip(target);
    final Expression object;
    switch (lhs) {
      case IndexExpression(:final realTarget):
        object = _strip(realTarget);
      case PropertyAccess(:final realTarget):
        object = _strip(realTarget);
      case PrefixedIdentifier(:final prefix):
        object = prefix;
      default:
        return;
    }
    // `rows[i] = v`, `rx.value = v`, `rows[i].count.value = 3`: written
    // through an Rx, which notifies.
    if (_isRx(object.staticType)) return;
    final root = findRxRoot(object);
    if (root == null) return;
    _report(node, root);
  }

  void _report(Expression node, RxRoot root) {
    if (_notifiedLater(node, root)) return;
    rule.reportAtNode(node, arguments: [root.what, root.rx.toSource()]);
  }
}

/// Whether a later statement of the block holding [node] calls `refresh()`
/// / `trigger(…)` on the same Rx.
bool _notifiedLater(AstNode node, RxRoot root) {
  final statement = node.thisOrAncestorOfType<Statement>();
  final block = statement?.parent;
  if (statement == null || block is! Block) return false;
  final rx = root.rx.toSource();
  final finder = _NotifyFinder(rx);
  var after = false;
  for (final s in block.statements) {
    if (identical(s, statement)) {
      after = true;
    } else if (after) {
      s.accept(finder);
      if (finder.found) return true;
    }
  }
  return false;
}

class _NotifyFinder extends RecursiveAstVisitor<void> {
  _NotifyFinder(this.rx);

  final String rx;
  bool found = false;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (_notifyingAfter.contains(node.methodName.name) &&
        node.realTarget?.toSource() == rx) {
      found = true;
    }
    super.visitMethodInvocation(node);
  }
}

/// `rx[i][k] = v` → `rx.patch(i, {k: v})` (an `RxList` / `RxMap` of maps,
/// `k` a String), and `doc[a][b]…[z] = v` → `doc.setIn([a, b, …, z], v)`
/// (an `RxMap<String, dynamic>`, String / int steps).
class WriteThroughRx extends ResolvedCorrectionProducer {
  static const _kind = FixKind(
    'brook.fix.writeThroughRx',
    DartFixKindPriority.standard,
    "Use '{0}' instead",
  );

  WriteThroughRx({required super.context});

  String _helper = '';

  @override
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => _kind;

  @override
  List<String> get fixArguments => [_helper];

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final assignment = node;
    if (assignment is! AssignmentExpression ||
        assignment.operator.type != TokenType.EQ) {
      return;
    }
    // The index chain down to the Rx: rx[a][b]…
    final steps = <Expression>[];
    Expression e = _strip(assignment.leftHandSide);
    while (e is IndexExpression && !e.isCascaded) {
      steps.insert(0, e.index);
      e = _strip(e.realTarget);
      if (_isRxCollection(e.staticType)) break;
    }
    final rx = e;
    if (steps.length < 2 || !_isRxCollection(rx.staticType)) return;
    final value = assignment.rightHandSide.toSource();
    final rxSource = rx.toSource();

    bool isString(Expression s) =>
        s.staticType?.isDartCoreString ?? false;
    bool isStep(Expression s) =>
        isString(s) || (s.staticType?.isDartCoreInt ?? false);

    final String replacement;
    if (steps.length == 2 &&
        isString(steps[1]) &&
        implementsAny(rx.staticType!, 'brook_state', {'RxList', 'RxMap'})) {
      _helper = 'patch';
      replacement = '$rxSource.patch(${steps[0].toSource()}, '
          '{${steps[1].toSource()}: $value})';
    } else if (_isStringKeyedRxMap(rx.staticType!) &&
        isString(steps.first) &&
        steps.every(isStep)) {
      _helper = 'setIn';
      replacement = '$rxSource.setIn('
          '[${steps.map((s) => s.toSource()).join(', ')}], $value)';
    } else {
      return;
    }
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(range.node(assignment), replacement);
    });
  }
}

/// `RxMap<String, dynamic>` (what `setIn` extends).
bool _isStringKeyedRxMap(DartType type) {
  if (type is! InterfaceType) return false;
  for (final t in [type, ...type.allSupertypes]) {
    if (t.element.name == 'RxMap' && isFrom(t.element, 'brook_state')) {
      return t.typeArguments.length == 2 &&
          t.typeArguments[0].isDartCoreString &&
          t.typeArguments[1] is DynamicType;
    }
  }
  return false;
}
