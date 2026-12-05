part of '../rx_types.dart';

/// This class is the foundation for all reactive (Rx) classes that makes Fluxy
/// so powerful.
/// This interface is the contract that `_RxImpl<T>` uses in all it's
/// subclass.
abstract class RxInterface<T> implements ValueListenable<T> {
  /// Close the Rx Variable
  void close();

  /// Calls `callback` with current value, when the value changes.
  StreamSubscription<T> listen(void Function(T event) onData,
      {Function? onError, void Function()? onDone, bool? cancelOnError});
}

class ObxError {
  const ObxError();
  @override
  String toString() {
    return """
      [Fluxy] the improper use of an Obx has been detected.
      You should only use Obx or FluxyX for the specific widget that will be updated.
      If you are seeing this error, you probably did not read any observable variables inside Obx / FluxyX
      or read them outside the scope that Fluxy considers suitable for an update
      (example: Obx => HeavyWidget => variableObservable).
      If you need to update a parent widget and a child widget, wrap each one in an Obx / FluxyX.
      """;
  }
}
