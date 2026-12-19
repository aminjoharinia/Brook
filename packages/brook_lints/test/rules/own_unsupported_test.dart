import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
// ignore: implementation_imports
import 'package:analyzer_testing/src/analysis_rule/pub_package_resolution.dart'
    show ExpectedDiagnostic;
import 'package:brook_lints/src/rules/own_unsupported.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../stubs.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(OwnUnsupportedTest);
  });
}

@reflectiveTest
class OwnUnsupportedTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = OwnUnsupported();
    addBrookStubs(this);
    super.setUp();
  }

  /// A controller whose class body is [body], after the imports.
  String controller(String body) =>
      '''
// ignore_for_file: unused_import, unused_element, unused_local_variable
import 'dart:async';
import 'package:brook_state/brook_state.dart';

class Box { void dispose() {} }
class Search extends ChangeNotifier {}

class C extends BrookController {
$body
}
''';

  /// The diagnostic on [snippet] inside [source].
  ExpectedDiagnostic at(String source, String snippet) =>
      lint(source.indexOf(snippet), snippet.length);

  Future<void> test_ownedTypes() async {
    await assertNoDiagnostics(
      controller('''
  final count = Rx<int>();
  late final rows = own(RxList<String>());
  late final total = own(Computed<int>());
  late final search = own(Search());
  void f(StreamSubscription<int> sub) {
    own(sub);
  }
  @override
  void onInit() {
    super.onInit();
    own(ever(count, (_) {}));
    own(Effect());
    own(Workers());
    own(Timer(Duration.zero, () {}));
  }
'''),
    );
  }

  Future<void> test_mayBeOwnedAtRunTime() async {
    await assertNoDiagnostics(
      controller('''
  void f(Object a, dynamic b, Listenable c, Sink<int> d, RxInterface<int> e,
      ScheduledReaction g) {
    own(a);
    own(b);
    own(c);
    own(d);
    own(e);
    own(g);
  }
  T g<T extends Object>(T x) => own(x);
'''),
    );
  }

  Future<void> test_unsupportedClass() async {
    final source = controller('''
  late final box = own(Box());
''');
    await assertDiagnostics(source, [at(source, 'Box()')]);
  }

  Future<void> test_closure() async {
    final source = controller('''
  @override
  void onInit() {
    super.onInit();
    own(() => print('closed'));
  }
''');
    await assertDiagnostics(source, [at(source, "() => print('closed')")]);
  }

  Future<void> test_futureAndString() async {
    final source = controller('''
  void f(Future<void> job) {
    own(job);
    own('text');
  }
''');
    await assertDiagnostics(source, [
      lint(source.indexOf('own(job)') + 4, 3),
      at(source, "'text'"),
    ]);
  }

  Future<void> test_service() async {
    final source = '''
import 'package:brook_state/brook_state.dart';

class Box {}

class S extends BrookService {
  late final box = own(Box());
}
''';
    await assertDiagnostics(source, [at(source, 'Box()')]);
  }

  Future<void> test_otherOwn() async {
    await assertNoDiagnostics('''
class Pool {
  T own<T>(T x) => x;
}

class Box {}

void f(Pool p) => p.own(Box());
''');
  }
}
