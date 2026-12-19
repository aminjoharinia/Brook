import 'dart:async';

import 'package:brook_core/brook_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../simple/list_notifier.dart';
import 'rx_computed.dart';
import 'rx_notifier.dart';

/// How much `Brook.traceRebuilds` prints.
enum RebuildTrace {
  /// Nothing.
  off,

  /// The rebuilds an Rx caused, with the value and who wrote it. The rest is
  /// counted: `Obx`es that only rebuilt with one above them, equal ones (the
  /// tiles of a list), and one that keeps rebuilding (an animation).
  changes,

  /// Every rebuild on its own, as it happens.
  all,
}

/// `Brook.traceRebuilds`.
extension BrookRebuildTraceExt on BrookInterface {
  /// Debug builds: prints why each `Obx` (and `Observer`, `ObxValue`,
  /// `ObxStatelessWidget`) rebuilds: the value that changed, what it was when
  /// the widget last built, and the code that wrote it.
  ///
  /// ```dart
  /// void main() {
  ///   Brook.traceRebuilds = .changes; // before runApp
  ///   runApp(const MyApp());
  /// }
  /// // ↻ Obx (lib/counter_page.dart:14:9) rebuilt
  /// //     count: 0 → 1
  /// //       written by CounterController.increment (package:app/counter_controller.dart:6:5)
  /// //     + 4 Obx below it
  /// ```
  ///
  /// See [RebuildTrace] for the levels, and [traceRebuildsOnly] to follow one
  /// page or controller.
  ///
  /// An Rx does not know the name of the field it is in: without a name it is
  /// shown by its type and where it was created, if it was created while
  /// tracing. `0.obs.named('count')` names it.
  ///
  /// Every write then records a stack trace, so turn it on only while looking
  /// for a rebuild. In profile and release builds it stays off and costs
  /// nothing.
  RebuildTrace get traceRebuilds => RebuildTracer.level;

  set traceRebuilds(RebuildTrace level) {
    assert(() {
      RebuildTracer.level = level;
      return true;
    }());
  }

  /// Limits [traceRebuilds] to these pages (any widget) and controllers; empty
  /// (the default) means everything.
  ///
  /// ```dart
  /// Brook.traceRebuildsOnly = {HomePage, CartController};
  /// ```
  ///
  /// A widget's type keeps the rebuilds below such a widget (a dialog it opens
  /// is not below it). A controller's type keeps the rebuilds caused by its
  /// values, on any page: the ones created by its field initializers,
  /// constructor and `onInit`, if tracing was on by then. Types are compared
  /// exactly: a subclass is another type.
  Set<Type> get traceRebuildsOnly => RebuildTracer.only;

  set traceRebuildsOnly(Set<Type> types) {
    assert(() {
      RebuildTracer.only = Set.unmodifiable(types);
      return true;
    }());
  }
}

/// Names an Rx, a `Computed` or a controller for `Brook.traceRebuilds`.
extension RxDebugName<R extends ListNotifierSingleMixin> on R {
  /// The name `Brook.traceRebuilds` shows for it. Returns it, so it fits in a
  /// declaration: `final count = 0.obs.named('count');`. Does nothing in
  /// profile and release builds.
  R named(String name) {
    assert(() {
      RebuildTracer._names[this] = name;
      return true;
    }());
    return this;
  }
}

/// The last write of a notifier.
class _Write {
  _Write(this.version, this.stack);

  /// [Notifier.currentGlobalVersion] right after it.
  final int version;
  final StackTrace stack;
}

/// A value an observer read on its last build, as it was then.
class _Seen {
  _Seen(this.notifier, this.version, this.text);
  final ListNotifierSingleMixin notifier;

  /// Null when that build was not traced.
  final int? version;
  final String? text;
}

/// An observer's last build.
class _Build {
  _Build(this.widget, this.endedAt, this.seen, this.writtenInside);

  /// Null when that build was not traced.
  final Widget? widget;

  /// [Notifier.currentGlobalVersion] when it ended: later writes are reasons
  /// for the next build.
  final int endedAt;

  /// So are these, written during it when it had already read them. (Other
  /// writes during it are not: a controller it created, filling in its
  /// values.)
  final Set<ListNotifierSingleMixin> writtenInside;
  final List<_Seen> seen;
}

/// One rebuild to print.
class _Report {
  _Report(this.key, this.head, this.body, this.causes);

  /// What repeats are counted for: the element.
  final Object key;

  /// `Obx (lib/page.dart:3:4)`.
  final String head;

  /// What follows 'rebuilt'.
  final String body;

  /// The values that changed.
  final List<ListNotifierSingleMixin> causes;

  /// How many observers below it rebuilt only because it did.
  int below = 0;
}

/// How often an observer rebuilt lately.
class _Repeat {
  int shown = 0;
  int hidden = 0;
  int below = 0;
  late _Report last;
  final causes = Set<ListNotifierSingleMixin>.identity();
}

/// What `Brook.traceRebuilds` runs. Every call into it is inside an `assert`.
///
/// All it knows is kept beside the traced objects (in [Expando]s), so they
/// carry no field for it.
abstract final class RebuildTracer {
  static RebuildTrace _level = RebuildTrace.off;
  static RebuildTrace get level => _level;
  static set level(RebuildTrace value) {
    if (value == _level) return;
    // What was held back so far.
    _flushFrame();
    flushRepeats();
    _repeats.clear();
    final was = _enabled;
    _level = value;
    if (was == _enabled) return;
    _enabledAt = Notifier.currentGlobalVersion;
    _writes = Expando();
    _builds = Expando();
  }

  static bool get _enabled => _level != RebuildTrace.off;

  static Set<Type> only = const {};

  static int _enabledAt = 0;
  static Expando<_Write> _writes = Expando();
  static Expando<_Build> _builds = Expando();

  // Kept when tracing is turned off and on again.
  static final _names = Expando<String>();
  static final _created = Expando<StackTrace>();

  /// [notifier] was created.
  static bool created(ListNotifierSingleMixin notifier) {
    if (_enabled) {
      _created[notifier] = StackTrace.current;
      if (_making.isNotEmpty) _making.last.add(notifier);
    }
    return true;
  }

  /// The values created so far by each instance being made (one can make
  /// another).
  static final _making = <List<ListNotifierSingleMixin>>[];

  /// The type of the controller (or other `Dep`) that created a value.
  static final _owners = Expando<Type>();

  /// An instance is about to be built or started.
  static bool making() {
    _making.add([]);
    return true;
  }

  /// It was: [instance], or null when that threw.
  static bool made(Object? instance) {
    final values = _making.removeLast();
    if (instance != null) {
      for (final value in values) {
        _owners[value] ??= instance.runtimeType;
      }
    }
    return true;
  }

  /// [notifier] was given a new value (its version already went up).
  static bool written(ListNotifierSingleMixin notifier) {
    if (_enabled) {
      _writes[notifier] = _Write(
        Notifier.currentGlobalVersion,
        StackTrace.current,
      );
      final building = _building;
      if (building != null &&
          building.debugSubscribed.any((from) => _follows(from, notifier))) {
        _writtenInside.add(notifier);
      }
    }
    return true;
  }

  /// What the observer that is building reads; null outside builds.
  static TrackedSources? _building;
  static Set<ListNotifierSingleMixin> _writtenInside = Set.identity();

  static bool _follows(
    ListNotifierSingleMixin from,
    ListNotifierSingleMixin source,
  ) {
    if (identical(from, source)) return true;
    return from is DerivedValue &&
        (from as DerivedValue).debugSources.any((s) => _follows(s, source));
  }

  /// [element] is about to build. Prints why, unless it is its first build.
  static bool beforeBuild(Element element, TrackedSources sources) {
    if (!_enabled) return true;
    var last = _builds[element];
    if (last == null && !sources.isEmpty) {
      // It was built before tracing was turned on.
      last = _Build(null, _enabledAt, [
        for (final notifier in sources.sourceNotifiers)
          _Seen(notifier, null, null),
      ], Set.identity());
    }
    if (last != null) {
      final build = last;
      Notifier.instance.untrack(() => _report(element, build));
    }
    _building = sources;
    _writtenInside = Set.identity();
    return true;
  }

  /// [element] has built, reading [sources].
  static bool afterBuild(Element element, TrackedSources sources) {
    final traced = identical(_building, sources);
    _building = null;
    if (!_enabled || !traced) return true;
    final endedAt = Notifier.currentGlobalVersion;
    Notifier.instance.untrack(() {
      _builds[element] = _Build(element.widget, endedAt, [
        for (final notifier in sources.sourceNotifiers)
          _Seen(notifier, _version(notifier), _text(notifier)),
      ], _writtenInside);
    });
    return true;
  }

  static void _report(Element element, _Build last) {
    final changed = [
      for (final seen in last.seen)
        if (_changed(seen, last)) seen,
    ];
    final all = _level == RebuildTrace.all;
    // Null when the last build was not traced: then not known.
    final replaced = last.widget == null
        ? changed.isEmpty
        : !identical(last.widget, element.widget);
    final withParentOnly = replaced && changed.isEmpty;

    // What is above it, where that matters.
    var inPage = only.contains(element.widget.runtimeType);
    _Report? above;
    var aboveHidden = false;
    final look = withParentOnly && !all;
    if (look || (only.isNotEmpty && !inPage)) {
      element.visitAncestorElements((ancestor) {
        if (only.contains(ancestor.widget.runtimeType)) inPage = true;
        if (look && above == null && !aboveHidden) {
          above = _frame[ancestor];
          aboveHidden = above == null && _hidden.contains(ancestor);
        }
        return (look && above == null && !aboveHidden) ||
            (only.isNotEmpty && !inPage);
      });
    }
    if (look && above != null) {
      above!.below++;
      return;
    }
    final wanted =
        only.isEmpty ||
        inPage ||
        changed.any((seen) => _isOfWanted(seen.notifier, last));
    if (!wanted) {
      if (!all && !withParentOnly) {
        _hidden.add(element);
        _scheduleFlush();
      }
      return;
    }
    if (look) {
      _withParents++;
      _scheduleFlush();
      return;
    }

    final head = StringBuffer('${element.widget.runtimeType}');
    final at = _creationLocation(element.widget);
    if (at != null) head.write(' ($at)');
    final out = StringBuffer();
    for (final seen in changed) {
      final notifier = seen.notifier;
      out.write('\n    ${_label(notifier)}: ${_change(seen)}');
      if (notifier is DerivedValue) {
        final roots = <ListNotifierSingleMixin>{};
        _changedRoots(notifier, last, roots, Set.identity());
        for (final root in roots) {
          final text = _text(root);
          out.write(
            '\n      because ${_label(root)} changed'
            '${text == null ? '' : ' (now ${_cut(text)})'}',
          );
          _writer(out, root, '        ', null);
        }
      } else {
        _writer(out, notifier, '      ', seen.version);
      }
    }
    if (replaced) {
      out.write(
        changed.isNotEmpty
            ? '\n    its parent rebuilt too'
            : ' with its parent (no Rx it read changed)',
      );
    } else if (changed.isEmpty) {
      out.write(
        ': no Rx it read changed, but an inherited widget it uses '
        '(Theme, MediaQuery ...) did, or a hot reload',
      );
    }
    final report = _Report(element, '$head', '$out', [
      for (final seen in changed) seen.notifier,
    ]);
    if (all) {
      _print([report]);
    } else {
      _frame[element] = report;
      _scheduleFlush();
    }
  }

  /// Whether [notifier], or a value behind it that changed, belongs to a type
  /// in [only].
  static bool _isOfWanted(ListNotifierSingleMixin notifier, _Build last) {
    final values = {notifier};
    if (notifier is DerivedValue) {
      _changedRoots(notifier, last, values, Set.identity());
    }
    return values.any((value) {
      if (only.contains(value.runtimeType)) return true; // itself one
      final owner = _owners[value];
      if (owner != null) return only.contains(owner);
      // Not made by a `Dep` (`dep.put(Cart())`): the constructor it is in.
      final stack = _created[value];
      final className = stack == null ? null : _appFrame(stack)?.className;
      return className != null && only.any((type) => '$type' == className);
    });
  }

  // ---------------------------------------------------------------------
  // Printing [RebuildTrace.changes]: once per frame, so what rebuilt with
  // something is counted on it.

  static final _frame = <Element, _Report>{};

  /// Rebuilt in this frame for a value [only] leaves out.
  static final _hidden = <Element>{};

  /// How many rebuilt with a parent that is not an observer (a `setState`).
  static int _withParents = 0;
  static bool _flushScheduled = false;

  static void _scheduleFlush() {
    if (_flushScheduled) return;
    _flushScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _flushScheduled = false;
      _flushFrame();
    });
  }

  static void _flushFrame() {
    if (_withParents > 0) {
      _frameReports.add(
        _Report(
          _parents,
          '$_withParents Obx',
          ' with their parents (no Rx they read changed)',
          const [],
        ),
      );
    }
    _frameReports.addAll(_frame.values);
    _frame.clear();
    _hidden.clear();
    _withParents = 0;
    if (_frameReports.isEmpty) return;
    final shown = <_Report>[];
    for (final report in _frameReports) {
      final repeat = _repeats[report.key] ??= _Repeat();
      if (repeat.shown < _maxShown) {
        repeat.shown++;
        shown.add(report);
      } else {
        repeat
          ..hidden += 1
          ..below += report.below
          ..last = report
          ..causes.addAll(report.causes);
      }
    }
    _frameReports.clear();
    _print(shown);
    _scheduleRepeats();
  }

  static final _frameReports = <_Report>[];

  /// The [_Report.key] of [_withParents].
  static final _parents = Object();

  static final _repeats = Map<Object, _Repeat>.identity();

  /// An observer that rebuilds more often than this within a second is counted
  /// from there on, until a second passes without.
  static const _maxShown = 3;
  static Timer? _repeatTimer;

  static void _scheduleRepeats() {
    // In the root zone: a widget test does not wait for it, or fail over it.
    _repeatTimer ??= Zone.root.run(
      () => Timer(const Duration(seconds: 1), () {
        _repeatTimer = null;
        flushRepeats();
        if (_repeats.isNotEmpty) _scheduleRepeats();
      }),
    );
  }

  /// Prints what was only counted in the last second, and forgets what did not
  /// repeat.
  @visibleForTesting
  static void flushRepeats() {
    final reports = <_Report>[];
    _repeats.removeWhere((key, repeat) {
      if (repeat.hidden == 0) return true;
      final last = repeat.last;
      final body = StringBuffer(
        ' ${repeat.hidden} more '
        '${repeat.hidden == 1 ? 'time' : 'times'} in the last second',
      );
      if (repeat.causes.isEmpty) {
        body.write(last.body);
      } else {
        Notifier.instance.untrack(() {
          for (final cause in repeat.causes) {
            final text = _text(cause);
            body.write(
              '\n    ${_label(cause)}: '
              '${text == null ? 'changed' : 'now ${_cut(text)}'}',
            );
            _writer(body, cause, '      ', null);
          }
        });
      }
      reports.add(
        _Report(key, last.head, '$body', const [])..below = repeat.below,
      );
      repeat
        ..hidden = 0
        ..below = 0
        ..causes.clear();
      return false;
    });
    _print(reports);
  }

  /// Equal ones (the tiles of a list) as one.
  static void _print(List<_Report> reports) {
    final counts = <String, int>{};
    final below = <String, int>{};
    for (final report in reports) {
      final text = '${report.head} rebuilt${report.body}';
      counts[text] = (counts[text] ?? 0) + 1;
      below[text] = (below[text] ?? 0) + report.below;
    }
    counts.forEach((text, count) {
      final under = below[text]!;
      debugPrint(
        '↻ ${count > 1 ? '$count × ' : ''}$text'
        '${under == 0 ? '' : '\n    + $under Obx below ${count > 1 ? 'them' : 'it'}'}',
      );
    });
  }

  static bool _changed(_Seen seen, _Build last) {
    final notifier = seen.notifier;
    if (notifier is! DerivedValue) return _writtenSince(notifier, last);
    final before = seen.version;
    if (before != null && _version(notifier) != before) return true;
    if (before != null && last.writtenInside.isEmpty) return false;
    final roots = <ListNotifierSingleMixin>{};
    _changedRoots(notifier, last, roots, Set.identity());
    return roots.isNotEmpty;
  }

  static bool _writtenSince(ListNotifierSingleMixin notifier, _Build last) {
    if (last.writtenInside.contains(notifier)) return true;
    final write = _writes[notifier];
    return write != null && write.version > last.endedAt;
  }

  /// The plain values written since [last] that [derived] follows from,
  /// through any `Computed`s in between. The one that made it recompute is
  /// always among what it reads now: up to there it read the same values.
  static void _changedRoots(
    ListNotifierSingleMixin derived,
    _Build last,
    Set<ListNotifierSingleMixin> roots,
    Set<Object> visited,
  ) {
    if (!visited.add(derived)) return;
    for (final source in (derived as DerivedValue).debugSources) {
      if (source is DerivedValue) {
        _changedRoots(source, last, roots, visited);
      } else if (_writtenSince(source, last) && visited.add(source)) {
        roots.add(source);
      }
    }
  }

  static void _writer(
    StringBuffer out,
    ListNotifierSingleMixin notifier,
    String indent,
    int? versionBefore,
  ) {
    final write = _writes[notifier];
    if (write == null) return;
    final frame = _appFrame(write.stack);
    if (frame != null) {
      out.write('\n${indent}written by ${_frameText(frame)}');
    }
    final writes = versionBefore == null
        ? 1
        : notifier.reactiveVersion - versionBefore;
    if (writes > 1) out.write(', the last of $writes writes');
  }

  static String _change(_Seen seen) {
    final now = _text(seen.notifier);
    final before = seen.text;
    if (now == null) return 'changed';
    // Edited so that it reads the same: an object without its own toString,
    // or a list with one row replaced.
    if (before == now) return 'changed, still shown as ${_cut(now)}';
    if (before == null) return 'now ${_cut(now)}';
    if (before.length <= _maxLength && now.length <= _maxLength) {
      return '$before → $now';
    }
    // Long: from a little before the first difference.
    var at = 0;
    while (at < before.length && at < now.length && before[at] == now[at]) {
      at++;
    }
    final from = at <= _maxLength ~/ 2 ? 0 : at - _maxLength ~/ 4;
    return '${_cut(before, from)} → ${_cut(now, from)}';
  }

  static int _version(ListNotifierSingleMixin notifier) {
    try {
      return notifier.reactiveVersion;
    } catch (_) {
      return -1; // a Computed that reads itself
    }
  }

  static String _label(ListNotifierSingleMixin notifier) {
    final name = _names[notifier];
    if (name != null) return name;
    final stack = _created[notifier];
    final frame = stack == null ? null : _appFrame(stack);
    final type = '${notifier.runtimeType}';
    if (frame == null) return type;
    // The web gives no name for a constructor.
    final owner = _frameName(frame).isEmpty ? _owners[notifier] : null;
    final from = _frameText(frame);
    return owner == null ? '$type from $from' : '$type from $owner ($from)';
  }

  /// The value on one line (see [_cut]); null when it has none to show.
  static String? _text(ListNotifierSingleMixin notifier) {
    if (notifier.isDisposed) return null;
    try {
      return switch (notifier) {
        Computed() => _short(notifier.peek),
        BrookListenable() => _short(notifier.peek),
        Value() => _short(notifier.peek),
        _ => null,
      };
    } catch (e) {
      return 'an error (${e.runtimeType})';
    }
  }

  static const _maxItems = 5;
  static const _maxLength = 80;
  static const _maxKept = 2000;

  static String _short(Object? value) {
    // A long collection is not turned into text to show the start of it.
    final text = switch (value) {
      List(:final length) when length > _maxItems => 'a List of $length',
      Set(:final length) when length > _maxItems => 'a Set of $length',
      Map(:final length) when length > _maxItems => 'a Map of $length',
      List() || Set() || Map() => '$value',
      Iterable() => '${value.runtimeType}', // lazy: not run for this
      String() => "'$value'",
      _ => '$value',
    };
    final line = text.replaceAll(RegExp(r'\s*\n\s*'), ' ');
    return line.length <= _maxKept ? line : line.substring(0, _maxKept);
  }

  /// [_maxLength] characters of [text] from [from] on.
  static String _cut(String text, [int from = 0]) {
    if (from >= text.length) from = 0;
    final rest = text.substring(from);
    final start = from > 0 ? '…' : '';
    if (rest.length <= _maxLength) return '$start$rest';
    return '$start${rest.characters.take(_maxLength - 1)}…';
  }

  static const _ownPackages = {
    'brook',
    'brook_core',
    'brook_i18n',
    'brook_nav',
    'brook_state',
    'brook_ui',
    'brook_utils',
  };

  /// The innermost call outside Brook, Flutter and Dart. When there is none
  /// (a load finishing after its `await`), the outermost Brook one.
  static StackFrame? _appFrame(StackTrace stack) {
    StackFrame? own;
    final lines = FlutterError.demangleStackTrace(stack).toString().split('\n');
    for (final line in lines) {
      // Dart's own code in a web debug build.
      if (line.startsWith('dart-sdk/')) continue;
      final StackFrame? frame;
      try {
        frame = StackFrame.fromStackTraceLine(line.trim());
      } catch (_) {
        continue; // a format it does not know
      }
      if (frame == null || frame.line < 0) continue;
      if (frame.packageScheme == 'dart' || frame.package == 'flutter') {
        continue;
      }
      if (frame.packageScheme == 'package' &&
          _ownPackages.contains(frame.package)) {
        own = frame;
        continue;
      }
      return frame;
    }
    return own;
  }

  /// The text of [_appFrame].
  @visibleForTesting
  static String? debugAppFrame(StackTrace stack) {
    final frame = _appFrame(stack);
    return frame == null ? null : _frameText(frame);
  }

  static String _frameName(StackFrame frame) => [
    if (frame.className.isNotEmpty && frame.className != '<unknown>')
      frame.className,
    if (_methodName(frame) case final method when method.isNotEmpty) method,
  ].join('.');

  static String _frameText(StackFrame frame) {
    final name = _frameName(frame);
    final file = frame.packageScheme == 'package'
        ? 'package:${frame.package}/${frame.packagePath}'
        : _projectPath(frame.packagePath);
    final at = '$file:${frame.line}:${frame.column}';
    return name.isEmpty ? at : '$name ($at)';
  }

  /// The frame's method. Web debug builds give no class, and no useful name
  /// for a closure or a constructor (''); a private one is in brackets.
  static String _methodName(StackFrame frame) {
    final method = frame.method;
    if (frame.className != '<unknown>') return method;
    if (method == '<fn>' || method == 'new' || method.contains('.')) return '';
    return method.startsWith('[') && method.endsWith(']')
        ? method.substring(1, method.length - 1)
        : method;
  }

  /// Where [widget] is written, which Flutter records in debug builds
  /// (unless run with `--no-track-widget-creation`).
  static String? _creationLocation(Widget widget) {
    try {
      final json = widget.toDiagnosticsNode().toJsonMap(
        InspectorSerializationDelegate(
          service: WidgetInspectorService.instance,
        ),
      );
      final location = json['creationLocation'];
      if (location is! Map) return null;
      final file = Uri.parse('${location['file']}').path;
      return '${_projectPath(file)}:${location['line']}:${location['column']}';
    } catch (_) {
      return null;
    }
  }

  /// An absolute path from its project's `lib` or `test` on.
  static String _projectPath(String path) {
    for (final folder in const ['/lib/', '/test/', '/integration_test/']) {
      final at = path.lastIndexOf(folder);
      if (at >= 0) return path.substring(at + 1);
    }
    return path.split('/').last;
  }
}
