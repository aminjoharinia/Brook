import 'dart:convert';
import 'dart:io';

import 'package:brook_lints/src/check.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Real files and the real plugin server: what `brook_lints <dir>` runs.
void main() {
  late Directory temp;
  late String app;

  void write(String path, String content) => File(p.join(temp.path, path))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  void writePackageConfig(List<String> packages) => write(
    'app/.dart_tool/package_config.json',
    jsonEncode({
      'configVersion': 2,
      'packages': [
        for (final name in packages)
          {
            'name': name,
            'rootUri': name == 'app' ? '../' : '../../$name',
            'packageUri': 'lib/',
            'languageVersion': '3.12',
          },
      ],
    }),
  );

  const mistake = '''
import 'package:brook_state/brook_state.dart';
final rows = RxList<Map<String, int>>();
void edit() {
  rows[0]['qty'] = 1;
}
''';

  setUp(() {
    // Resolved: macOS temp folders are behind a symlink.
    temp = Directory(
      Directory.systemTemp
          .createTempSync('brook_lints_check')
          .resolveSymbolicLinksSync(),
    );
    app = p.join(temp.path, 'app');
    write('brook_state/lib/brook_state.dart', '''
abstract class BrookListenable {}
class RxList<E> implements BrookListenable {
  E operator [](int i) => throw '';
  void operator []=(int i, E v) {}
}
''');
    write('app/pubspec.yaml', 'name: app\n');
    writePackageConfig(['app', 'brook_state']);
  });
  tearDown(() => temp.deleteSync(recursive: true));

  List<String> found(CheckResult result) => [
    for (final f in result.findings)
      '${p.relative(f.location.file, from: app)}:${f.location.startLine} '
          '${f.code} ${f.severity.name}',
  ];

  test('reports a mistake and checks every file', () async {
    write('app/lib/a.dart', mistake);
    write('app/lib/b.dart', 'class B {}\n');
    final result = await checkProject(app);
    expect(found(result), ['lib/a.dart:4 brook_in_place_edit WARNING']);
    expect(result.checked, 2);
    expect(result.isComplete, isTrue);
  });

  // `dart analyze` starts a second plugin for the nested package and stops
  // when that one is done, dropping what the first finds later.
  test('a nested package does not hide mistakes, and is checked', () async {
    write('app/lib/a.dart', mistake);
    write('app/lib/nested/pubspec.yaml', 'name: nested\n');
    write('app/lib/nested/analysis_options.yaml', '# its own options\n');
    write('app/lib/nested/b.dart', mistake);
    final result = await checkProject(app);
    expect(found(result), [
      'lib/a.dart:4 brook_in_place_edit WARNING',
      'lib/nested/b.dart:4 brook_in_place_edit WARNING',
    ]);
    expect(result.isComplete, isTrue);
  });

  test('follows analysis_options.yaml and ignore comments', () async {
    write('app/analysis_options.yaml', '''
analyzer:
  exclude:
    - lib/generated/**
plugins:
  brook_lints:
    version: any
    diagnostics:
      brook_in_place_edit: info
''');
    write('app/lib/a.dart', mistake);
    write('app/lib/generated/g.dart', mistake);
    write(
      'app/lib/ignored.dart',
      mistake.replaceFirst(
        '  rows',
        '  // ignore: brook_lints/brook_in_place_edit\n  rows',
      ),
    );
    final result = await checkProject(app);
    expect(found(result), ['lib/a.dart:4 brook_in_place_edit INFO']);
    expect(result.checked, 2);
  });

  test('a rule turned off reports nothing', () async {
    write('app/analysis_options.yaml', '''
plugins:
  brook_lints:
    version: any
    diagnostics:
      brook_in_place_edit: false
''');
    write('app/lib/a.dart', mistake);
    expect(found(await checkProject(app)), isEmpty);
  });

  test('parts are checked with their library', () async {
    write(
      'app/lib/a.dart',
      mistake.replaceFirst('final', "part 'p.dart';\nfinal"),
    );
    write('app/lib/p.dart', '''
part of 'a.dart';
void editPart() {
  rows[1]['qty'] = 2;
}
''');
    final result = await checkProject(app);
    expect(found(result), [
      'lib/a.dart:5 brook_in_place_edit WARNING',
      'lib/p.dart:3 brook_in_place_edit WARNING',
    ]);
    expect(result.isComplete, isTrue);
  });

  test('says so when it cannot check, instead of "no issues"', () async {
    Matcher fails(String text) => throwsA(
      isA<CheckException>().having((e) => e.message, 'message', contains(text)),
    );
    await expectLater(checkProject(app), fails('No Dart files'));
    write('app/lib/a.dart', mistake);
    writePackageConfig(['app']);
    await expectLater(checkProject(app), fails('does not depend on Brook'));
    Directory(p.join(app, '.dart_tool')).deleteSync(recursive: true);
    await expectLater(checkProject(app), fails('pub get'));
    await expectLater(checkProject(p.join(app, 'nope')), fails('No such'));
  });
}
