/// The analyzer plugin entry point: the analysis server imports this file
/// and reads [plugin].
library;

import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';

import 'src/rules/own_unsupported.dart';

final plugin = FluxyLintsPlugin();

class FluxyLintsPlugin extends Plugin {
  @override
  String get name => 'fluxy_lints';

  @override
  void register(PluginRegistry registry) {
    registry.registerWarningRule(OwnUnsupported());
    registry.registerFixForRule(OwnUnsupported.code, OwnToOnDispose.new);
  }
}
