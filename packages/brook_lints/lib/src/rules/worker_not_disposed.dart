/// `brook_worker_not_disposed`: a `State` or Brook controller field holding a
/// worker (or a collection of them) that nothing disposes.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

import '../brook_types.dart';

/// The types a worker field holds: each has `dispose()`.
const workerTypes = {'Worker', 'Workers', 'Effect'};

/// Calls that dispose a worker (or that the rule accepts as doing so).
const _disposeCalls = {'dispose', 'cancel', 'close'};

/// Collection calls that put workers in a collection field.
const _addCalls = {'add', 'addAll', 'insert', 'insertAll'};

class WorkerNotDisposed extends AnalysisRule {
  static const LintCode code = LintCode(
    'brook_worker_not_disposed',
    "'{0}' holds {1} never disposed: it keeps running after this {2} is "
        'gone.',
    correctionMessage: 'Try disposing it in {3}().',
    severity: DiagnosticSeverity.WARNING,
  );

  WorkerNotDisposed()
    : super(
        name: 'brook_worker_not_disposed',
        description:
            'Reports a field of a State or a Brook controller / service '
            'that holds a Worker, Workers or Effect (or a collection of '
            'them) that nothing in the class disposes. Workers created in '
            "a controller's onInit / onReady, or passed to own(), are "
            'disposed with the controller.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addClassDeclaration(this, _Visitor(this));
  }
}

/// What kind of class holds the field.
enum Holder {
  state('State', 'dispose'),
  controller('controller', 'onClose');

  const Holder(this.label, this.disposeMethod);

  final String label;
  final String disposeMethod;
}

/// The holder kind of [element], or null when it is neither a `State` nor
/// a Brook controller / service.
Holder? holderOf(InterfaceElement? element) {
  if (element == null) return null;
  final type = element.thisType;
  if (implementsAny(type, 'flutter', {'State'})) return Holder.state;
  if (implementsAny(type, 'brook_state', {'BrookLifeCycleMixin'})) {
    return Holder.controller;
  }
  return null;
}

/// Whether [type] holds one worker (`one`), a collection of them
/// (`many`), or neither (null).
WorkerField? workerFieldKind(DartType type) {
  if (implementsAny(type, 'brook_state', workerTypes)) return WorkerField.one;
  if (type is! InterfaceType) return null;
  for (final t in [type, ...type.allSupertypes]) {
    if (t.element.name == 'Iterable' && isFrom(t.element, 'dart:core')) {
      final arg = t.typeArguments.single;
      return implementsAny(arg, 'brook_state', workerTypes)
          ? WorkerField.many
          : null;
    }
  }
  return null;
}

enum WorkerField { one, many }

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final AnalysisRule rule;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final holder = holderOf(node.declaredFragment?.element);
    if (holder == null) return;

    final fields = <FieldElement, (VariableDeclaration, WorkerField)>{};
    for (final member in node.body.members) {
      if (member is! FieldDeclaration || member.isStatic) continue;
      for (final v in member.fields.variables) {
        final field = v.declaredFragment?.element;
        if (field is! FieldElement) continue;
        final kind = workerFieldKind(field.type);
        if (kind != null) fields[field] = (v, kind);
      }
    }
    if (fields.isEmpty) return;

    final uses = _FieldUses(fields.keys.toSet(), holder);
    node.body.accept(uses);
    for (final MapEntry(key: field, value: (declaration, kind))
        in fields.entries) {
      final initializer = declaration.initializer;
      final createdByInitializer =
          initializer != null &&
          !_isEmptyStart(initializer) &&
          !_isOwnCall(initializer);
      if (!createdByInitializer && !uses.unownedWrites.contains(field)) {
        continue; // never filled outside onInit / onReady, or owned
      }
      if (uses.disposed.contains(field) || uses.escaped.contains(field)) {
        continue;
      }
      rule.reportAtToken(
        declaration.name,
        arguments: [
          declaration.name.lexeme,
          kind == WorkerField.one ? 'a worker that is' : 'workers that are',
          holder.label,
          holder.disposeMethod,
        ],
      );
    }
  }
}

/// `null`, `[]`, `{}`, `<Worker>[]`, `List.empty()` …: nothing to dispose
/// yet.
bool _isEmptyStart(Expression e) => switch (e) {
  NullLiteral() => true,
  ListLiteral(:final elements) => elements.isEmpty,
  SetOrMapLiteral(:final elements) => elements.isEmpty,
  _ => false,
};

bool _isOwnCall(Expression e) =>
    e is MethodInvocation && e.methodName.name == 'own';

/// The field [e] reads, if it is one of [fields] (`x`, `this.x`, `x!`,
/// `(x)`).
FieldElement? fieldRead(Expression e, Set<FieldElement> fields) {
  if (e is ParenthesizedExpression) return fieldRead(e.expression, fields);
  if (e is PostfixExpression && e.operator.lexeme == '!') {
    return fieldRead(e.operand, fields);
  }
  final Element? element = switch (e) {
    SimpleIdentifier() => e.element,
    PropertyAccess(:final target, :final propertyName)
        when target is ThisExpression =>
      propertyName.element,
    _ => null,
  };
  final variable = switch (element) {
    PropertyAccessorElement(:final variable) => variable,
    FieldElement() => element,
    _ => null,
  };
  return fields.contains(variable) ? variable as FieldElement : null;
}

/// How the class body uses the worker fields.
class _FieldUses extends RecursiveAstVisitor<void> {
  _FieldUses(this.fields, this.holder);

  final Set<FieldElement> fields;
  final Holder holder;

  /// `x.dispose()`, `for (final w in x) w.dispose()`, `x.forEach(…dispose…)`.
  final disposed = <FieldElement>{};

  /// Passed to a call (`own(x)`, `disposeAll(x)`): handled elsewhere.
  final escaped = <FieldElement>{};

  /// Assigned or added to outside a controller's `onInit` / `onReady`.
  final unownedWrites = <FieldElement>{};

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.realTarget;
    final field = target == null ? null : fieldRead(target, fields);
    if (field != null) {
      final name = node.methodName.name;
      if (_disposeCalls.contains(name)) disposed.add(field);
      if (name == 'forEach' && _disposesInside(node.argumentList)) {
        disposed.add(field);
      }
      if (_addCalls.contains(name) && !_autoOwned(node)) {
        unownedWrites.add(field);
      }
    }
    _noteArguments(node.argumentList);
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _noteArguments(node.argumentList);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    _noteArguments(node.argumentList);
    super.visitFunctionExpressionInvocation(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final written = switch (node.writeElement) {
      PropertyAccessorElement(:final variable) => variable,
      final e => e,
    };
    final lhs = node.leftHandSide;
    final onThis =
        lhs is SimpleIdentifier ||
        (lhs is PropertyAccess && lhs.target is ThisExpression);
    final field = onThis && fields.contains(written)
        ? written as FieldElement
        : null;
    if (field != null &&
        !_isEmptyStart(node.rightHandSide) &&
        !_isOwnCall(node.rightHandSide) &&
        !_autoOwned(node)) {
      unownedWrites.add(field);
    }
    super.visitAssignmentExpression(node);
  }

  @override
  void visitForStatement(ForStatement node) {
    final parts = node.forLoopParts;
    if (parts is ForEachParts) {
      final field = fieldRead(parts.iterable, fields);
      if (field != null && _disposesInside(node.body)) disposed.add(field);
    }
    super.visitForStatement(node);
  }

  void _noteArguments(ArgumentList list) {
    for (final arg in list.arguments) {
      final field = fieldRead(arg.argumentExpression, fields);
      if (field != null) escaped.add(field);
    }
  }

  /// Whether [node] runs directly in a controller's `onInit` / `onReady`
  /// (not in a closure there), where Brook owns what is created.
  bool _autoOwned(AstNode node) {
    if (holder != Holder.controller) return false;
    for (AstNode? p = node.parent; p != null; p = p.parent) {
      if (p is FunctionExpression) return false;
      if (p is MethodDeclaration) {
        final name = p.name.lexeme;
        return name == 'onInit' || name == 'onReady';
      }
    }
    return false;
  }
}

/// Whether [node] calls `dispose` / `cancel` / `close` (or tears one off).
bool _disposesInside(AstNode node) {
  var found = false;
  node.accept(_DisposeFinder(() => found = true));
  return found;
}

class _DisposeFinder extends RecursiveAstVisitor<void> {
  _DisposeFinder(this.onFound);

  final void Function() onFound;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (_disposeCalls.contains(node.methodName.name)) onFound();
    super.visitMethodInvocation(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    // A tear-off: `workers.forEach(disposeWorker)` is not recognised, but
    // `(w) => w.dispose()` and `w.dispose` (PrefixedIdentifier) are.
    if (_disposeCalls.contains(node.name) &&
        node.parent is PrefixedIdentifier) {
      onFound();
    }
    super.visitSimpleIdentifier(node);
  }
}

/// Adds the disposal to `dispose()` (State) / `onClose()` (controller),
/// before its `super` call, creating the method when the class has none.
class DisposeWorkerField extends ResolvedCorrectionProducer {
  static const _kind = FixKind(
    'brook.fix.disposeWorkerField',
    DartFixKindPriority.standard,
    "Dispose '{0}' in {1}()",
  );

  DisposeWorkerField({required super.context});

  String _name = '';
  String _method = '';

  @override
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => _kind;

  @override
  List<String> get fixArguments => [_name, _method];

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final declaration = node;
    if (declaration is! VariableDeclaration) return;
    final field = declaration.declaredFragment?.element;
    final classNode = declaration.thisOrAncestorOfType<ClassDeclaration>();
    if (field is! FieldElement || classNode == null) return;
    final holder = holderOf(classNode.declaredFragment?.element);
    final kind = workerFieldKind(field.type);
    if (holder == null || kind == null) return;
    _name = declaration.name.lexeme;
    _method = holder.disposeMethod;

    final nullable = field.type.nullabilitySuffix == NullabilitySuffix.question;
    final statement = switch (kind) {
      WorkerField.one => '$_name${nullable ? '?' : ''}.dispose();',
      WorkerField.many when nullable => '$_name?.forEach((w) => w.dispose());',
      WorkerField.many =>
        'for (final w in $_name) {\n'
            '{indent}  w.dispose();\n'
            '{indent}}',
    };

    final content = unitResult.content;
    String indentAt(int offset) {
      final lineStart = content.lastIndexOf('\n', offset - 1) + 1;
      var end = lineStart;
      while (end < content.length &&
          (content[end] == ' ' || content[end] == '\t')) {
        end++;
      }
      return content.substring(lineStart, end);
    }

    MethodDeclaration? method;
    for (final m in classNode.body.members) {
      if (m is MethodDeclaration &&
          m.name.lexeme == _method &&
          !m.isStatic &&
          m.parameters?.parameters.isEmpty == true) {
        method = m;
      }
    }

    final memberIndent = indentAt(declaration.offset);
    await builder.addDartFileEdit(file, (builder) {
      final body = method?.body;
      if (body is BlockFunctionBody) {
        final statements = body.block.statements;
        final superCall = statements.where(_isSuperCall(_method)).firstOrNull;
        if (superCall != null) {
          final indent = indentAt(superCall.offset);
          builder.addSimpleInsertion(
            superCall.offset,
            '${statement.replaceAll('{indent}', indent)}\n$indent',
          );
        } else if (statements.isEmpty) {
          final indent = '$memberIndent  ';
          builder.addSimpleInsertion(
            body.block.leftBracket.end,
            '\n$indent${statement.replaceAll('{indent}', indent)}\n$memberIndent',
          );
        } else {
          final indent = indentAt(statements.last.offset);
          builder.addSimpleInsertion(
            statements.last.end,
            '\n$indent${statement.replaceAll('{indent}', indent)}',
          );
        }
      } else if (method == null) {
        final indent = '$memberIndent  ';
        final close = classNode.body is BlockClassBody
            ? (classNode.body as BlockClassBody).rightBracket.offset
            : null;
        if (close == null) return;
        builder.addSimpleInsertion(
          close,
          '\n$memberIndent@override\n'
          '${memberIndent}void $_method() {\n'
          '$indent${statement.replaceAll('{indent}', indent)}\n'
          '${indent}super.$_method();\n'
          '$memberIndent}\n',
        );
      }
    });
  }
}

bool Function(Statement) _isSuperCall(String method) =>
    (s) =>
        s is ExpressionStatement &&
        s.expression is MethodInvocation &&
        (s.expression as MethodInvocation).target is SuperExpression &&
        (s.expression as MethodInvocation).methodName.name == method;
