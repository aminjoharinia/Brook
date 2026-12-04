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
abstract class BuildContext {}
abstract class Widget {}
abstract class StatelessWidget extends Widget {
  Widget build(BuildContext context);
}
abstract class StatefulWidget extends Widget {}
abstract class State<T extends StatefulWidget> {
  void initState() {}
  void dispose() {}
  Widget build(BuildContext context) => Text('');
}
class Builder extends Widget {
  Builder({required Widget Function(BuildContext) builder});
}
class Button extends Widget {
  Button({void Function()? onPressed, Widget? child});
}
class Text extends Widget {
  Text(String s);
}
''');
  test.newPackage('fluxy_state').addFile('lib/fluxy_state.dart', r'''
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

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
  T get value => throw 0;
  set value(T v) {}
  T get peek => throw 0;
  StreamSubscription<T> listen(void Function(T) onData) => throw 0;
  void refresh() {}
  void close() {}
}
class Rx<T> extends FluxyListenable<T> {
  Rx([T? initial]);
}
class RxInt extends Rx<int> {
  RxInt(int v);
}
extension IntObs on int {
  RxInt get obs => RxInt(this);
}
extension ListObs<E> on List<E> {
  RxList<E> get obs => RxList<E>();
}
class RxList<E> extends FluxyListenable<List<E>> {
  E operator [](int i) => throw 0;
  void operator []=(int i, E v) {}
  void add(E e) {}
  E get first => throw 0;
  E firstWhere(bool Function(E) test) => throw 0;
}
class RxMap<K, V> extends FluxyListenable<Map<K, V>> {
  V? operator [](Object? key) => throw 0;
  void operator []=(K key, V v) {}
}
class RxSet<E> extends FluxyListenable<Set<E>> {}
class Model {
  int count = 0;
  List<String> tags = [];
  final hits = Rx<int>();
}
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
Worker debounce<T>(RxInterface<T> rx, void Function(T) f) => Worker();
Worker once<T>(RxInterface<T> rx, void Function(T) f) => Worker();
Effect effect(void Function() fn) => Effect();

class Obx extends Widget {
  Obx(Widget Function() builder);
}
class ObxValue<T extends RxInterface> extends Widget {
  ObxValue(Widget Function(T) builder, T data);
}
class FluxyX<T extends FluxyLifeCycleMixin> extends Widget {
  FluxyX({required Widget Function(T) builder});
}
''');
}
