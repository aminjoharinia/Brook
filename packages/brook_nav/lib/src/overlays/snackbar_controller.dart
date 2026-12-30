import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

import '../app/brook_root.dart';

class SnackbarController {
  final key = GlobalKey<BrookSnackBarState>();

  static bool get isSnackbarBeingShown =>
      BrookRootState.controller.config.snackBarQueue.isJobInProgress;

  late Animation<double> _filterBlurAnimation;
  late Animation<Color?> _filterColorAnimation;

  final BrookSnackBar snackbar;
  final _transitionCompleter = Completer();

  late SnackbarStatusCallback? _snackbarStatus;
  late final Alignment? _initialAlignment;
  late final Alignment? _endAlignment;

  bool _wasDismissedBySwipe = false;

  bool _onTappedDismiss = false;

  Timer? _timer;

  /// The animation that drives the route's transition and the previous route's
  /// forward transition.
  late final Animation<Alignment> _animation;

  /// The animation controller that the route uses to drive the transitions.
  ///
  /// The animation itself is exposed by the [animation] property.
  late final AnimationController _controller;

  SnackbarStatus? _currentStatus;

  final _overlayEntries = <OverlayEntry>[];

  OverlayState? _overlayState;

  SnackbarController(this.snackbar);

  Future<void> get future => _transitionCompleter.future;

  /// Whether its turn came: the overlay and the animation exist.
  bool _shown = false;

  bool get _isClosed => _transitionCompleter.isCompleted;

  /// Closes the snackbar, with its animation unless [withAnimations] is
  /// false. One still waiting for its turn is never shown; one already
  /// closed stays closed.
  Future<void> close({bool withAnimations = true}) async {
    if (_isClosed) return;
    if (!_shown) {
      _drop();
    } else if (withAnimations) {
      _removeEntry();
      await future;
    } else {
      _removeOverlay();
    }
  }

  /// Closed before it was shown.
  void _drop() {
    if (_isClosed) return;
    BrookRootState.controller.config.snackBarQueue._snackbarList.remove(this);
    _transitionCompleter.complete();
  }

  /// Closed at once, shown or not, without its queue.
  void _dispose() {
    if (_isClosed) return;
    _shown ? _removeOverlay() : _transitionCompleter.complete();
  }

  bool get _isAnimating => _shown && !_isClosed && _controller.isAnimating;

  bool _paused = false;

  void _pause() {
    if (!_isAnimating) return;
    _paused = true;
    _controller.stop();
  }

  void _resume() {
    if (!_paused || _isClosed) return;
    _paused = false;
    _controller.status == AnimationStatus.reverse
        ? _controller.reverse()
        : _controller.forward();
  }

  /// Adds BrookSnackBar to a view queue.
  /// Only one BrookSnackBar will be displayed at a time, and this method returns
  /// a future to when the snackbar disappears.
  Future<void> show() {
    return BrookRootState.controller.config.snackBarQueue.addJob(this);
  }

  void _cancelTimer() {
    if (_timer != null && _timer!.isActive) {
      _timer!.cancel();
    }
  }

  // ignore: avoid_returning_this
  void _configureAlignment(SnackPosition snackPosition) {
    switch (snackbar.snackPosition) {
      case SnackPosition.top:
        {
          _initialAlignment = const Alignment(-1.0, -2.0);
          _endAlignment = const Alignment(-1.0, -1.0);
          break;
        }
      case SnackPosition.bottom:
        {
          _initialAlignment = const Alignment(-1.0, 2.0);
          _endAlignment = const Alignment(-1.0, 1.0);
          break;
        }
    }
  }

  bool _isTesting = false;

  void _configureOverlay() {
    _shown = true;
    _isTesting = Brook.overlayContext == null;
    _overlayState = _isTesting
        ? OverlayState()
        : Brook.key.currentState?.overlay;
    _overlayEntries.clear();
    _overlayEntries.addAll(_createOverlayEntries(_getBodyWidget()));
    if (!_isTesting) {
      _overlayState!.insertAll(_overlayEntries);
    }

    _configureSnackBarDisplay();
  }

  void _configureSnackBarDisplay() {
    assert(
      !_transitionCompleter.isCompleted,
      'Cannot configure a snackbar after disposing it.',
    );
    _controller = _createAnimationController();
    _configureAlignment(snackbar.snackPosition);
    _snackbarStatus = snackbar.snackbarStatus;
    _filterBlurAnimation = _createBlurFilterAnimation();
    _filterColorAnimation = _createColorOverlayColor();
    _animation = _createAnimation();
    _animation.addStatusListener(_handleStatusChanged);
    _configureTimer();
    _controller.forward();
  }

  void _configureTimer() {
    if (snackbar.duration != null) {
      if (_timer != null && _timer!.isActive) {
        _timer!.cancel();
      }
      _timer = Timer(snackbar.duration!, _removeEntry);
    } else {
      if (_timer != null) {
        _timer!.cancel();
      }
    }
  }

  /// Called to create the animation that exposes the current progress of
  /// the transition controlled by the animation controller created by
  /// `createAnimationController()`.
  Animation<Alignment> _createAnimation() {
    assert(
      !_transitionCompleter.isCompleted,
      'Cannot create a animation from a disposed snackbar',
    );
    return AlignmentTween(begin: _initialAlignment, end: _endAlignment).animate(
      CurvedAnimation(
        parent: _controller,
        curve: snackbar.forwardAnimationCurve,
        reverseCurve: snackbar.reverseAnimationCurve,
      ),
    );
  }

  /// Called to create the animation controller that will drive the transitions
  /// to this route from the previous one, and back to the previous route
  /// from this one.
  AnimationController _createAnimationController() {
    assert(
      !_transitionCompleter.isCompleted,
      'Cannot create a animationController from a disposed snackbar',
    );
    assert(snackbar.animationDuration >= Duration.zero);
    return AnimationController(
      duration: snackbar.animationDuration,
      debugLabel: '$runtimeType',
      vsync: _overlayState!,
    );
  }

  Animation<double> _createBlurFilterAnimation() {
    return Tween(begin: 0.0, end: snackbar.overlayBlur).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.35, curve: Curves.easeInOutCirc),
      ),
    );
  }

  Animation<Color?> _createColorOverlayColor() {
    return ColorTween(
      begin: const Color(0x00000000),
      end: snackbar.overlayColor,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.35, curve: Curves.easeInOutCirc),
      ),
    );
  }

  Iterable<OverlayEntry> _createOverlayEntries(Widget child) {
    return <OverlayEntry>[
      if (snackbar.overlayBlur > 0.0) ...[
        OverlayEntry(
          builder: (context) => GestureDetector(
            onTap: () {
              if (snackbar.isDismissible && !_onTappedDismiss) {
                _onTappedDismiss = true;
                close();
              }
            },
            child: AnimatedBuilder(
              animation: _filterBlurAnimation,
              builder: (context, child) {
                return BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: max(0.001, _filterBlurAnimation.value),
                    sigmaY: max(0.001, _filterBlurAnimation.value),
                  ),
                  child: Container(
                    constraints: const BoxConstraints.expand(),
                    color: _filterColorAnimation.value,
                  ),
                );
              },
            ),
          ),
          maintainState: false,
          opaque: false,
        ),
      ],
      OverlayEntry(
        builder: (context) => Semantics(
          focused: false,
          container: true,
          explicitChildNodes: true,
          child: AlignTransition(
            alignment: _animation,
            child: snackbar.isDismissible
                ? _getDismissibleSnack(child)
                : _getSnackbarContainer(child),
          ),
        ),
        maintainState: false,
        opaque: false,
      ),
    ];
  }

  Widget _getBodyWidget() {
    return Builder(
      builder: (_) {
        // It is as wide as the screen, also around a snackbar with a maxWidth:
        // only the snackbar itself takes taps (MouseRegion is opaque unless
        // told otherwise).
        return MouseRegion(
          hitTestBehavior:
              snackbar.hitTestBehavior ?? HitTestBehavior.deferToChild,
          onEnter: (_) =>
              snackbar.onHover?.call(snackbar, SnackHoverState.entered),
          onExit: (_) =>
              snackbar.onHover?.call(snackbar, SnackHoverState.exited),
          child: GestureDetector(
            behavior: snackbar.hitTestBehavior ?? HitTestBehavior.deferToChild,
            onTap: snackbar.onTap != null
                ? () => snackbar.onTap?.call(snackbar)
                : null,
            child: snackbar,
          ),
        );
      },
    );
  }

  DismissDirection _getDefaultDismissDirection() {
    if (snackbar.snackPosition == SnackPosition.top) {
      return DismissDirection.up;
    }
    return DismissDirection.down;
  }

  Widget _getDismissibleSnack(Widget child) {
    return Dismissible(
      behavior: snackbar.hitTestBehavior ?? HitTestBehavior.deferToChild,
      direction: snackbar.dismissDirection ?? _getDefaultDismissDirection(),
      resizeDuration: null,
      confirmDismiss: (_) {
        if (_currentStatus == SnackbarStatus.opening ||
            _currentStatus == SnackbarStatus.closing) {
          return Future.value(false);
        }
        return Future.value(true);
      },
      key: const Key('dismissible'),
      onDismissed: (_) {
        _wasDismissedBySwipe = true;
        _removeEntry();
      },
      child: _getSnackbarContainer(child),
    );
  }

  Widget _getSnackbarContainer(Widget child) {
    return Container(margin: snackbar.margin, child: child);
  }

  void _handleStatusChanged(AnimationStatus status) {
    switch (status) {
      case AnimationStatus.completed:
        _currentStatus = SnackbarStatus.open;
        _snackbarStatus?.call(_currentStatus);
        if (_overlayEntries.isNotEmpty) _overlayEntries.first.opaque = false;

        break;
      case AnimationStatus.forward:
        _currentStatus = SnackbarStatus.opening;
        _snackbarStatus?.call(_currentStatus);
        break;
      case AnimationStatus.reverse:
        _currentStatus = SnackbarStatus.closing;
        _snackbarStatus?.call(_currentStatus);
        if (_overlayEntries.isNotEmpty) _overlayEntries.first.opaque = false;
        break;
      case AnimationStatus.dismissed:
        assert(!_overlayEntries.first.opaque);
        _currentStatus = SnackbarStatus.closed;
        _snackbarStatus?.call(_currentStatus);
        _removeOverlay();
        break;
    }
  }

  void _removeEntry() {
    if (_isClosed) return;
    _cancelTimer();

    if (_wasDismissedBySwipe) {
      _timer = Timer(const Duration(milliseconds: 200), _controller.reset);
      _wasDismissedBySwipe = false;
    } else {
      _controller.reverse();
    }
  }

  void _removeOverlay() {
    if (_isClosed) return;
    _cancelTimer();
    if (!_isTesting) {
      for (var element in _overlayEntries) {
        element.remove();
      }
    }

    _controller.dispose();
    _overlayEntries.clear();
    _transitionCompleter.complete();
  }

  Future<void> _show() {
    if (_isClosed) return future; // closed while it waited
    _configureOverlay();
    return future;
  }

  static Future<void> cancelAllSnackbars() async {
    await BrookRootState.controller.config.snackBarQueue.cancelAllJobs();
  }

  static Future<void> closeCurrentSnackbar() async {
    await BrookRootState.controller.config.snackBarQueue.closeCurrentJob();
  }
}

class SnackBarQueue {
  final _queue = BrookQueue();
  final _snackbarList = <SnackbarController>[];

  SnackbarController? get _currentSnackbar {
    if (_snackbarList.isEmpty) return null;
    return _snackbarList.first;
  }

  bool get isJobInProgress => _snackbarList.isNotEmpty;

  Future<void> addJob(SnackbarController job) async {
    _snackbarList.add(job);
    try {
      await _queue.add(job._show);
    } on BrookQueueCancelledException {
      // Removed by cancelAllJobs before it was shown.
    } finally {
      _snackbarList.remove(job);
    }
  }

  Future<void> cancelAllJobs() async {
    // Drop the waiting ones first: closing the current snackbar lets the
    // queue start the next job, which used to show one more snackbar.
    _queue.cancelAllJobs();
    // Only the ones here now: one shown while the current one closes stays.
    final closing = List.of(_snackbarList);
    for (final snackbar in closing) {
      if (!snackbar._shown) snackbar._drop();
    }
    for (final snackbar in closing) {
      await snackbar.close();
      _snackbarList.remove(snackbar);
    }
  }

  void disposeControllers() {
    // The waiting ones first: closing the current one starts the next.
    _queue.cancelAllJobs();
    final closing = List.of(_snackbarList);
    _snackbarList.clear();
    for (final snackbar in closing) {
      snackbar._dispose();
    }
  }

  /// Stops the animation while the app is out of the tree: the overlay that
  /// ticks it is disposed before [disposeControllers] is called.
  void pause() {
    for (final snackbar in _snackbarList) {
      snackbar._pause();
    }
  }

  /// Goes on after [pause]: the app was moved in the tree, not removed.
  void resume() {
    for (final snackbar in _snackbarList) {
      snackbar._resume();
    }
  }

  Future<void> closeCurrentJob() async {
    if (_currentSnackbar == null) return;
    await _currentSnackbar!.close();
  }
}
