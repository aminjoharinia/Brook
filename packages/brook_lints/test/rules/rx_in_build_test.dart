import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
// ignore: implementation_imports
import 'package:analyzer_testing/src/analysis_rule/pub_package_resolution.dart'
    show ExpectedDiagnostic;
import 'package:brook_lints/src/rules/rx_in_build.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../stubs.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(RxInBuildTest);
  });
}

@reflectiveTest
class RxInBuildTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = RxInBuild();
    addBrookStubs(this);
    super.setUp();
  }

  static const _imports = '''
// ignore_for_file: unused_local_variable, unused_element, unused_field
import 'package:flutter/widgets.dart';
import 'package:brook_state/brook_state.dart';

final shared = 0.obs;
''';

  /// A StatelessWidget whose build body is [body] (statements).
  String build(String body) =>
      '''
$_imports
class W extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
$body
  }
}
''';

  /// The diagnostic on [snippet], searched after the shared imports.
  ExpectedDiagnostic at(String source, String snippet) =>
      lint(source.indexOf(snippet, _imports.length), snippet.length);

  Future<void> test_obsInBuild() async {
    final source = build('''
    final count = 0.obs;
    final rows = <String>[].obs;
    return Text('\${count.value}');
''');
    await assertDiagnostics(source, [
      at(source, '0.obs'),
      at(source, '<String>[].obs'),
    ]);
  }

  Future<void> test_constructorsAndFunctions() async {
    final source = build('''
    final a = Rx<int>(0);
    final b = Computed<int>();
    final c = effect(() {});
    final d = ever(shared, (_) {});
    return Text('');
''');
    await assertDiagnostics(source, [
      at(source, 'Rx<int>(0)'),
      at(source, 'Computed<int>()'),
      at(source, 'effect(() {})'),
      at(source, 'ever(shared, (_) {})'),
    ]);
  }

  Future<void> test_builders() async {
    final source = build('''
    return Builder(builder: (context) {
      final a = 1.obs;
      return Obx(() {
        final b = 2.obs;
        return Obx(() {
          final d = debounce(shared, (_) {});
          return Text('');
        });
      });
    });
''');
    await assertDiagnostics(source, [
      at(source, '1.obs'),
      at(source, '2.obs'),
      at(source, 'debounce(shared, (_) {})'),
    ]);
  }

  Future<void> test_later() async {
    await assertNoDiagnostics(
      build('''
    void local() {
      final a = 1.obs;
    }
    return Button(
      onPressed: () {
        final b = 2.obs;
      },
      child: ObxValue((RxInt v) => Text(''), 3.obs),
    );
'''),
    );
  }

  Future<void> test_cachedAndOutside() async {
    await assertNoDiagnostics('''
$_imports
class Page extends StatefulWidget {}

class _PageState extends State<Page> {
  final count = 0.obs;
  RxInt? _lazy;
  late final total = Computed<int>();

  @override
  void initState() {
    super.initState();
    final w = ever(count, (_) {});
  }

  @override
  Widget build(BuildContext context) {
    _lazy ??= 1.obs;
    return Text('');
  }
}

class C extends BrookController {
  final n = 0.obs;
  Widget build() => Obx(() => Text(''));
}
''');
  }

  Future<void> test_stateBuild() async {
    final source =
        '''
$_imports
class Page extends StatefulWidget {}

class _PageState extends State<Page> {
  @override
  Widget build(BuildContext context) => Obx(() => Text('\${5.obs.value}'));
}
''';
    await assertDiagnostics(source, [at(source, '5.obs')]);
  }
}
