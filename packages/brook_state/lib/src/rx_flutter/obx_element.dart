import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../simple/list_notifier.dart';
import 'rebuild_trace.dart';

/// The element behind [Obx], [ObxValue] and [Observer]: rebuilds when an Rx
/// its last build read changes.
class ObxElement = StatelessElement with StatelessObserverComponent;

/// An [Obx] whose builder gets the [BuildContext].
class Observer extends ObxStatelessWidget {
  final WidgetBuilder builder;

  const Observer({super.key, required this.builder});

  @override
  Widget build(BuildContext context) => builder(context);
}

/// A StatelessWidget than can listen reactive changes.
abstract class ObxStatelessWidget extends StatelessWidget {
  /// Initializes [key] for subclasses.
  const ObxStatelessWidget({super.key});
  @override
  StatelessElement createElement() => ObxElement(this);
}

/// a Component that can track changes in a reactive variable
mixin StatelessObserverComponent on StatelessElement {
  List<Disposer>? disposers = <Disposer>[];

  /// The Rx values read on the last build; values no longer read are
  /// unsubscribed after each build.
  /// Matched by position like a `Computed`'s sources: a rebuild that reads
  /// the same values in the same order costs no lookup and no allocation.
  late final TrackedSources subscriptions = TrackedSources()
    ..listen(getUpdate, versions: false);

  /// Reused by every build.
  late final NotifyData _notifyData = NotifyData(
    disposers: disposers!,
    subscriptions: subscriptions,
    updater: getUpdate,
  );

  bool _updateScheduled = false;

  void getUpdate() {
    if (disposers == null || _updateScheduled) return;
    // Outside the build phase (a tap, a timer, a stream, an animation tick)
    // mark it dirty right away: markNeedsBuild already coalesces and
    // ignores an inactive element. It used to schedule a microtask (and a
    // closure) per element on every change.
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      if (mounted) markNeedsBuild();
      return;
    }
    // During a build (an Rx written while another widget builds), marking
    // now could assert: one microtask per element however many Rx values
    // change before it runs.
    _updateScheduled = true;
    // Checked again when the microtask runs: the element may have been
    // unmounted in between, and markNeedsBuild on a defunct element asserts.
    scheduleMicrotask(() {
      _updateScheduled = false;
      if (disposers != null && mounted) markNeedsBuild();
    });
  }

  @override
  Widget build() {
    assert(RebuildTracer.beforeBuild(this, subscriptions));
    final result = Notifier.instance.append(_notifyData, super.build);
    assert(RebuildTracer.afterBuild(this, subscriptions));
    return result;
  }

  @override
  void unmount() {
    super.unmount();
    subscriptions.dispose();
    for (final disposer in disposers!) {
      disposer();
    }
    disposers!.clear();
    disposers = null;
  }
}
