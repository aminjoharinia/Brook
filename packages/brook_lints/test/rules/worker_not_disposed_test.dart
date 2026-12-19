import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
// ignore: implementation_imports
import 'package:analyzer_testing/src/analysis_rule/pub_package_resolution.dart'
    show ExpectedDiagnostic;
import 'package:brook_lints/src/rules/worker_not_disposed.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../stubs.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(WorkerNotDisposedTest);
  });
}

@reflectiveTest
class WorkerNotDisposedTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = WorkerNotDisposed();
    addBrookStubs(this);
    super.setUp();
  }

  static const _imports = '''
// ignore_for_file: unused_field, unused_element, unused_import
import 'package:flutter/widgets.dart';
import 'package:brook_state/brook_state.dart';

final count = Rx<int>();
void disposeAll(List<Worker> workers) {}

class Page extends StatefulWidget {}
''';

  /// A `State` whose class body is [body].
  String state(String body) =>
      '''
$_imports
class _PageState extends State<Page> {
$body
}
''';

  /// A controller whose class body is [body].
  String controller(String body) =>
      '''
$_imports
class C extends BrookController {
$body
}
''';

  /// The diagnostic on the field named [name] (its first mention).
  ExpectedDiagnostic at(String source, String name) =>
      lint(source.indexOf(RegExp('\\b$name\\b')), name.length);

  // ------------------------------------------------------------- State

  Future<void> test_state_notDisposed() async {
    final source = state('''
  late final Worker _w;
  @override
  void initState() {
    super.initState();
    _w = ever(count, (_) {});
  }
''');
    await assertDiagnostics(source, [at(source, '_w')]);
  }

  Future<void> test_state_disposed() async {
    await assertNoDiagnostics(
      state('''
  late final Worker _w;
  Worker? _maybe;
  Effect? _effect;
  @override
  void initState() {
    super.initState();
    _w = ever(count, (_) {});
    _maybe = ever(count, (_) {});
    _effect = Effect();
  }
  @override
  void dispose() {
    _w.dispose();
    this._maybe?.dispose();
    _effect?.dispose();
    super.dispose();
  }
'''),
    );
  }

  Future<void> test_state_initializer() async {
    final source = state('''
  late final _w = ever(count, (_) {});
''');
    await assertDiagnostics(source, [at(source, '_w')]);
  }

  Future<void> test_state_list() async {
    final source = state('''
  final List<Worker> _workers = [];
  final _done = <Worker>[];
  final _each = <Worker>[];
  final _passed = <Worker>[];
  @override
  void initState() {
    super.initState();
    _workers.add(ever(count, (_) {}));
    _done.addAll([ever(count, (_) {})]);
    _each.add(ever(count, (_) {}));
    _passed.add(ever(count, (_) {}));
  }
  @override
  void dispose() {
    for (final w in _done) {
      w.dispose();
    }
    _each.forEach((w) => w.dispose());
    disposeAll(_passed);
    super.dispose();
  }
''');
    await assertDiagnostics(source, [at(source, '_workers')]);
  }

  Future<void> test_state_neverFilled() async {
    await assertNoDiagnostics(
      state('''
  Worker? _w;
  final List<Worker> _ws = [];
  static Worker? shared;
  void start() {
    shared = ever(count, (_) {});
  }
'''),
    );
  }

  Future<void> test_otherClass() async {
    await assertNoDiagnostics('''
$_imports
class Plain {
  late final Worker w = ever(count, (_) {});
}
''');
  }

  // -------------------------------------------------------- controller

  Future<void> test_controller_onInitOwns() async {
    await assertNoDiagnostics(
      controller('''
  late final Worker _w;
  final List<Worker> _ws = [];
  Worker? _r;
  late final Worker _owned = own(ever(count, (_) {}));
  @override
  void onInit() {
    super.onInit();
    _w = ever(count, (_) {});
    _ws.add(ever(count, (_) {}));
  }
  void onReady() {
    if (true) _r = ever(count, (_) {});
  }
'''),
    );
  }

  Future<void> test_controller_notOwned() async {
    final source = controller('''
  Worker? _later;
  Worker? _start;
  late final Worker _field = ever(count, (_) {});
  @override
  void onInit() {
    super.onInit();
    Future(() => _later = ever(count, (_) {}));
  }
  void start() {
    _start = ever(count, (_) {});
  }
''');
    await assertDiagnostics(source, [
      at(source, '_later'),
      at(source, '_start'),
      at(source, '_field'),
    ]);
  }

  Future<void> test_controller_onClose() async {
    await assertNoDiagnostics(
      controller('''
  Worker? _start;
  void start() {
    _start = ever(count, (_) {});
  }
  @override
  void onClose() {
    _start?.dispose();
    super.onClose();
  }
'''),
    );
  }

  Future<void> test_controller_ownedLater() async {
    await assertNoDiagnostics(
      controller('''
  Worker? _start;
  void start() {
    _start = ever(count, (_) {});
    own(_start!);
  }
'''),
    );
  }
}
