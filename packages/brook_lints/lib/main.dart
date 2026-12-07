/// The analyzer plugin entry point: the analysis server imports this file
/// and reads [plugin].
library;

import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';

import 'src/rules/discarded_worker.dart';
import 'src/rules/in_place_edit.dart';
import 'src/rules/own_unsupported.dart';
import 'src/rules/rx_in_build.dart';
import 'src/rules/worker_not_disposed.dart';

final plugin = BrookLintsPlugin();

class BrookLintsPlugin extends Plugin {
  @override
  String get name => 'brook_lints';

  @override
  void register(PluginRegistry registry) {
    registry.registerWarningRule(OwnUnsupported());
    registry.registerFixForRule(OwnUnsupported.code, OwnToOnDispose.new);
    // Off until enabled under plugins: brook_lints: diagnostics:.
    registry.registerLintRule(DiscardedWorker());
    registry.registerFixForRule(DiscardedWorker.code, OwnDiscardedWorker.new);
    registry.registerWarningRule(InPlaceEdit());
    registry.registerFixForRule(InPlaceEdit.code, WriteThroughRx.new);
    registry.registerWarningRule(RxInBuild());
    registry.registerWarningRule(WorkerNotDisposed());
    registry.registerFixForRule(
        WorkerNotDisposed.code, DisposeWorkerField.new);
  }
}
