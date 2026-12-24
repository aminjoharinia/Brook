/// `brook_lints [directory]`: every brook_lints finding in a project, or a
/// failure when some file could not be checked.
library;

import 'dart:io';

import 'package:analyzer_plugin/protocol/protocol_common.dart';
import 'package:brook_lints/src/check.dart';
import 'package:path/path.dart' as p;

const _usage = '''
Usage: brook_lints [directory]

Checks a project (the current directory by default) with the brook_lints rules
and waits for every file, which "dart analyze" does not always do for plugins.

Exit codes: 0 nothing found (or only infos), 1 warnings or errors found,
2 not everything could be checked, 64 wrong arguments.''';

Future<void> main(List<String> args) async {
  if (args.contains('-h') || args.contains('--help')) {
    stdout.writeln(_usage);
    return;
  }
  if (args.length > 1 || args.any((a) => a.startsWith('-'))) {
    stderr.writeln(_usage);
    exitCode = 64;
    return;
  }
  final root = p.normalize(p.absolute(args.isEmpty ? '.' : args.single));
  final CheckResult result;
  try {
    result = await checkProject(root);
  } on CheckException catch (e) {
    stderr.writeln('brook_lints: $e');
    exitCode = 2;
    return;
  }

  for (final f in result.findings) {
    final at = f.location;
    stdout.writeln(
      '${f.severity.name.toLowerCase()} - '
      '${p.relative(at.file, from: root)}:${at.startLine}:${at.startColumn} - '
      '${f.message} ${f.correction ?? ''} - ${f.code}',
    );
  }
  final count = result.findings.length;
  stdout.writeln(
    '${count == 0 ? 'No issues' : '$count issue${count == 1 ? '' : 's'}'} '
    'found in ${result.checked} files.',
  );
  if (!result.isComplete) {
    for (final failure in result.failures) {
      stderr.writeln('A rule failed: $failure');
    }
    if (result.unchecked.isNotEmpty) {
      stderr.writeln('Not checked:');
      for (final file in result.unchecked) {
        stderr.writeln('  ${p.relative(file, from: root)}');
      }
    }
    exitCode = 2;
  } else if (result.findings.any(
    (f) => f.severity != AnalysisErrorSeverity.INFO,
  )) {
    exitCode = 1;
  }
}
