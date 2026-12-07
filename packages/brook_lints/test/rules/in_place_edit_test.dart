import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
// ignore: implementation_imports
import 'package:analyzer_testing/src/analysis_rule/pub_package_resolution.dart'
    show ExpectedDiagnostic;
import 'package:brook_lints/src/rules/in_place_edit.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../stubs.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(InPlaceEditTest);
  });
}

@reflectiveTest
class InPlaceEditTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = InPlaceEdit();
    addBrookStubs(this);
    super.setUp();
  }

  static const _header = '''
// ignore_for_file: unused_local_variable
import 'package:brook_state/brook_state.dart';

final rows = RxList<Map<String, dynamic>>();
final untyped = RxList<dynamic>();
final models = RxList<Model>();
final doc = RxMap<String, dynamic>();
final book = RxMap<int, List<String>>();
final settings = Rx<Map<String, int>>();
final model = Rx<Model>();
''';

  /// A function whose body is [body].
  String code(String body) => '''
$_header
void f(int i, String k, Object? v) {
$body
}
''';

  ExpectedDiagnostic at(String source, String snippet) =>
      lint(source.indexOf(snippet, _header.length), snippet.length);

  Future<void> test_itemWrites() async {
    final source = code('''
  rows[i]['qty'] = 3;
  untyped[i]['tags'].add('x');
  models[i].count++;
  models.first.count = 1;
  models.firstWhere((m) => m.count > 0).tags.add('y');
  doc['a']['b'] = v;
  book[i]!.add('z');
''');
    await assertDiagnostics(source, [
      at(source, "rows[i]['qty'] = 3"),
      at(source, "untyped[i]['tags'].add('x')"),
      at(source, 'models[i].count++'),
      at(source, 'models.first.count = 1'),
      at(source, "models.firstWhere((m) => m.count > 0).tags.add('y')"),
      at(source, "doc['a']['b'] = v"),
      at(source, "book[i]!.add('z')"),
    ]);
  }

  Future<void> test_rawValueWrites() async {
    final source = code('''
  rows.value.add({});
  rows.peek[i] = {};
  settings.value['dark'] = 1;
  model.value.count = 2;
''');
    await assertDiagnostics(source, [
      at(source, 'rows.value.add({})'),
      at(source, 'rows.peek[i] = {}'),
      at(source, "settings.value['dark'] = 1"),
      at(source, 'model.value.count = 2'),
    ]);
  }

  Future<void> test_writesThroughTheRx() async {
    await assertNoDiagnostics(code('''
  rows[i] = {'qty': 3};
  rows.add({});
  doc['a'] = v;
  settings.value = {'dark': 1};
  models[i].hits.value = 3;
  final copy = Map.of(rows[i]);
  copy['qty'] = 4;
  final local = <String, int>{};
  local['a'] = 1;
'''));
  }

  Future<void> test_ambiguousOnDynamic() async {
    await assertNoDiagnostics(code('''
  untyped[i]['controller'].clear();
  untyped[i]['timer'].update();
'''));
  }

  Future<void> test_notifiedLater() async {
    await assertNoDiagnostics(code('''
  rows[i]['qty'] = 3;
  if (i > 0) {
    // ignore: invalid_use_of_protected_member
    rows.refresh();
  }
'''));
  }

  Future<void> test_notifiedLaterOtherRx() async {
    final source = code('''
  rows[i]['qty'] = 3;
  // ignore: invalid_use_of_protected_member
  untyped.refresh();
''');
    await assertDiagnostics(source, [at(source, "rows[i]['qty'] = 3")]);
  }
}
