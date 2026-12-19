import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
// ignore: implementation_imports
import 'package:analyzer_testing/src/analysis_rule/pub_package_resolution.dart'
    show ExpectedDiagnostic;
import 'package:brook_lints/src/rules/discarded_worker.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../stubs.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(DiscardedWorkerTest);
  });
}

@reflectiveTest
class DiscardedWorkerTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = DiscardedWorker();
    addBrookStubs(this);
    super.setUp();
  }

  static const _header = '''
// ignore_for_file: unused_local_variable, unused_element, unused_import
import 'package:flutter/widgets.dart';
import 'package:brook_state/brook_state.dart';

final count = Rx<int>();
''';

  ExpectedDiagnostic at(String source, String snippet) =>
      lint(source.indexOf(snippet, _header.length), snippet.length);

  Future<void> test_topLevel() async {
    final source =
        '''
$_header
void start() {
  ever(count, (_) {});
  count.listen((_) {});
}
void start2() => debounce(count, (_) {});
''';
    await assertDiagnostics(source, [
      at(source, 'ever(count, (_) {})'),
      at(source, 'count.listen((_) {})'),
      at(source, 'debounce(count, (_) {})'),
    ]);
  }

  Future<void> test_kept() async {
    await assertNoDiagnostics('''
$_header
final kept = ever(count, (_) {});
Worker make() => ever(count, (_) {});
void start() {
  final w = effect(() {});
  Button(onPressed: () => ever(count, (_) {}));
}
''');
  }

  Future<void> test_controller() async {
    final source =
        '''
$_header
class C extends BrookController {
  @override
  void onInit() {
    super.onInit();
    ever(count, (_) {});
    effect(() {});
    own(debounce(count, (_) {}));
    count.listen((_) {});
    Future(() {
      ever(count, (_) {});
    });
  }
  void start() {
    once(count, (_) {});
  }
}
''';
    await assertDiagnostics(source, [
      at(source, 'count.listen((_) {})'),
      lint(
        source.indexOf('ever(count, (_) {})', source.indexOf('Future(')),
        'ever(count, (_) {})'.length,
      ),
      at(source, 'once(count, (_) {})'),
    ]);
  }
}
