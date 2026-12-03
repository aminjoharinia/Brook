import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';

/// Just enough of fluxy_state and flutter for the rules to resolve: the
/// tests do not depend on Flutter.
void addFluxyStubs(AnalysisRuleTest test) {
  test.newPackage('flutter').addFile('lib/foundation.dart', r'''
abstract class Listenable {}
abstract class ValueListenable<T> extends Listenable {}
mixin class ChangeNotifier implements Listenable {
  void dispose() {}
}
''');
  test.newPackage('flutter').addFile('lib/widgets.dart', r'''
export 'foundation.dart';
abstract class Widget {}
abstract class StatefulWidget extends Widget {}
abstract class State<T extends StatefulWidget> {
  void initState() {}
  void dispose() {}
}
''');
  test.newPackage('fluxy_state').addFile('lib/fluxy_state.dart', r'''
import 'dart:async';
import 'package:flutter/foundation.dart';

export 'package:flutter/foundation.dart';

class Worker { void dispose() {} }
class Workers { void dispose() {} }
abstract class ScheduledReaction {}
class Effect implements ScheduledReaction { void dispose() {} }
abstract class RxInterface<T> {}
class ListNotifier implements Listenable {}
mixin ListNotifierSingleMixin on Listenable { void dispose() {} }
class ListNotifierSingle = ListNotifier with ListNotifierSingleMixin;
class FluxyListenable<T> extends ListNotifierSingle implements RxInterface<T> {
  void close() {}
}
class Rx<T> extends FluxyListenable<T> {}
class RxList<E> extends FluxyListenable<List<E>> {}
class Computed<T> extends ListNotifierSingle {}

mixin FluxyLifeCycleMixin {
  void onInit() {}
  void onClose() {}
  T own<T extends Object>(T resource) => resource;
  void onDispose(void Function() cleanup) {}
}
abstract class FluxyController extends ListNotifier with FluxyLifeCycleMixin {}
abstract class FluxyService with FluxyLifeCycleMixin {}

Worker ever<T>(RxInterface<T> rx, void Function(T) f) => Worker();
''');
}
