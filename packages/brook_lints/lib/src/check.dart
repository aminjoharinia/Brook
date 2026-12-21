/// Runs the plugin's rules over a whole project in this process, without the
/// Dart analysis server.
///
/// `dart analyze` stops at the server's first "analysis finished". A plugin
/// can still be working then, and what it finds later is dropped: the output
/// says "No issues found!". [checkProject] hosts the same plugin server, but
/// waits until every file has been reported, and says which ones were not.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

// The entry point the analysis server generates for a plugin imports this
// library too; there is no public one.
// ignore: implementation_imports
import 'package:analysis_server_plugin/src/plugin_server.dart';
import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/file_system/physical_file_system.dart';
// ignore: implementation_imports
import 'package:analyzer/src/analysis_options/analysis_options.dart' as options;
import 'package:analyzer_plugin/channel/channel.dart';
import 'package:analyzer_plugin/protocol/protocol.dart';
import 'package:analyzer_plugin/protocol/protocol_common.dart';
import 'package:analyzer_plugin/protocol/protocol_constants.dart';
import 'package:analyzer_plugin/protocol/protocol_generated.dart';
import 'package:path/path.dart' as p;

import '../main.dart' as brook_lints;

const _pluginName = 'brook_lints';

/// The project cannot be checked at all; [message] says what to do.
class CheckException implements Exception {
  CheckException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CheckResult {
  CheckResult({
    required this.checked,
    required this.findings,
    required this.unchecked,
    required this.failures,
  });

  /// How many files were checked.
  final int checked;

  /// What the rules found, by file and line.
  final List<AnalysisError> findings;

  /// Files the rules never reported on, not even "nothing found".
  final List<String> unchecked;

  /// Rules or requests that crashed.
  final List<String> failures;

  /// Whether "no findings" can be believed.
  bool get isComplete => unchecked.isEmpty && failures.isEmpty;
}

/// Checks every Dart file `dart analyze` would analyze in [directory], with
/// the rules and severities its `analysis_options.yaml` sets for the plugin
/// (the defaults when it does not list the plugin).
///
/// Nested packages are checked with the settings of [directory].
///
/// Gives up on the files still missing after [patience] without any progress.
Future<CheckResult> checkProject(
  String directory, {
  String? sdkPath,
  Duration patience = const Duration(seconds: 20),
}) async {
  final root = p.normalize(p.absolute(directory));
  if (!Directory(root).existsSync()) {
    throw CheckException('No such directory: $root');
  }
  _requireBrook(root);
  sdkPath ??= p.dirname(p.dirname(Platform.resolvedExecutable));

  final resources = PhysicalResourceProvider.INSTANCE;
  final collection = AnalysisContextCollection(
    includedPaths: [root],
    resourceProvider: resources,
    sdkPath: sdkPath,
  );
  final waiting = <String>{};
  final PluginConfiguration configuration;
  try {
    for (final context in collection.contexts) {
      waiting.addAll(
        context.contextRoot.analyzedFiles().where((f) => f.endsWith('.dart')),
      );
    }
    if (waiting.isEmpty) throw CheckException('No Dart files in $root');
    // Any file of the root's own context has the root's options.
    final context = collection.contextFor(root);
    configuration = _configuration(
      context.getAnalysisOptionsForFile(
        resources.getFile(p.join(root, 'pubspec.yaml')),
      ) as options.AnalysisOptionsImpl,
    );
  } finally {
    await collection.dispose();
  }
  if (!configuration.enabled) {
    throw CheckException('$_pluginName is disabled in analysis_options.yaml');
  }

  final total = waiting.length;
  final channel = _Channel();
  final byFile = <String, List<AnalysisError>>{};
  final failures = <String>[];
  final done = Completer<void>();
  var quietTicks = 0;
  channel.onNotification = (notification) {
    quietTicks = 0;
    switch (notification.event) {
      case ANALYSIS_NOTIFICATION_ERRORS:
        final params = AnalysisErrorsParams.fromNotification(notification);
        byFile[params.file] = params.errors;
        waiting.remove(params.file);
        if (waiting.isEmpty && !done.isCompleted) done.complete();
      case PLUGIN_NOTIFICATION_ERROR:
        final params = PluginErrorParams.fromNotification(notification);
        failures.add('${params.message}\n${params.stackTrace}');
    }
  };

  final server = PluginServer.new2(
    resourceProvider: resources,
    plugins: {_pluginName: brook_lints.plugin},
  );
  await server.initialize();
  server.start(channel);
  // Ticks, not a deadline: the analysis runs in this isolate, and a tick
  // cannot pass while it is busy with a large library.
  const tick = Duration(milliseconds: 250);
  final maxTicks = patience.inMilliseconds ~/ tick.inMilliseconds;
  Timer? timer;
  try {
    await channel.request(
      PluginVersionCheckParams('', sdkPath, '1.0.0').toRequest('version'),
    );
    await channel.request(
      AnalysisSetConfigurationsParams({
        root: {_pluginName: configuration},
      }).toRequest('configurations'),
    );
    timer = Timer.periodic(tick, (_) {
      if (++quietTicks >= maxTicks && !done.isCompleted) done.complete();
    });
    await channel.request(
      AnalysisSetAnalysisRootsParams([root], []).toRequest('roots'),
    );
    await done.future;
  } finally {
    timer?.cancel();
    await channel.request(PluginShutdownParams().toRequest('shutdown'));
  }

  final findings = [for (final errors in byFile.values) ...errors]
    ..sort((a, b) {
      final byPath = a.location.file.compareTo(b.location.file);
      return byPath != 0 ? byPath : a.location.offset - b.location.offset;
    });
  return CheckResult(
    checked: total - waiting.length,
    findings: findings,
    unchecked: waiting.toList()..sort(),
    failures: failures,
  );
}

PluginConfiguration _configuration(
  options.AnalysisOptionsImpl analysisOptions,
) {
  for (final options.PluginConfiguration c
      in analysisOptions.pluginConfigurations) {
    if (c.name != _pluginName) continue;
    return PluginConfiguration(c.isEnabled, {
      for (final MapEntry(:key, :value) in c.diagnosticConfigs.entries)
        key: value.severity.name,
    });
  }
  return PluginConfiguration(true, {});
}

/// Without resolved packages no type is recognised and nothing would ever be
/// found, which looks like a clean project.
void _requireBrook(String root) {
  for (var dir = root; ; dir = p.dirname(dir)) {
    final file = File(p.join(dir, '.dart_tool', 'package_config.json'));
    if (file.existsSync()) {
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final packages = json['packages'] as List<dynamic>;
      if (packages.any((e) => (e as Map)['name'] == 'brook_state')) return;
      throw CheckException(
        '$root does not depend on Brook (no brook_state in ${file.path})',
      );
    }
    if (dir == p.dirname(dir)) break;
  }
  throw CheckException(
    'The packages of $root are not resolved: run "flutter pub get" there first',
  );
}

/// Connects [checkProject] to the plugin server it hosts.
// ignore: subtype_of_disallowed_type
class _Channel implements PluginCommunicationChannel {
  late void Function(Request) _onRequest;
  late void Function(Notification) onNotification;
  final _pending = <String, Completer<void>>{};

  Future<void> request(Request request) {
    final completer = _pending[request.id] = Completer<void>();
    _onRequest(request);
    return completer.future;
  }

  @override
  void listen(
    void Function(Request request) onRequest, {
    Function? onError,
    void Function()? onDone,
  }) => _onRequest = onRequest;

  @override
  void sendNotification(Notification notification) =>
      onNotification(notification);

  @override
  void sendResponse(Response response) {
    final completer = _pending.remove(response.id);
    final error = response.error;
    if (error == null) {
      completer?.complete();
    } else {
      completer?.completeError(
        CheckException('${response.id}: ${error.message}\n${error.stackTrace}'),
      );
    }
  }

  @override
  void close() {}
}
