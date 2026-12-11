import 'package:flutter/widgets.dart';
import 'package:wavezly/features/tour/practice_mode.dart';
import 'package:wavezly/features/tour/tour_step.dart';

/// A widget registered for tours: its key and optional sample-value filler.
class TourTargetEntry {
  const TourTargetEntry(this.key, this.autoFill);

  final GlobalKey key;
  final VoidCallback? autoFill;
}

/// Runs one guided tour at a time over the real screens.
///
/// Screens wrap tour targets in `TourTarget`, which registers them here by
/// id. `TourLayer` (above the Navigator) draws the dim, the cut-out and the
/// callout for [currentStep], and calls [targetTapped] when the user taps
/// the highlighted widget.
class TourController extends ChangeNotifier {
  TourController();

  /// The app's controller.
  static final TourController instance = TourController();

  final Map<String, TourTargetEntry> _targets = {};

  TourDefinition? _tour;
  int _index = 0;
  bool _paused = false;
  NavigatorState? _navigator;
  Route<dynamic>? _returnRoute;

  /// Asks the user whether to leave the tour; set by the tour launcher.
  Future<bool> Function()? confirmExit;

  /// Shown when a practice tour's last step "saves"; set by the launcher.
  Future<void> Function(String message, Widget? details)? showPracticeResult;

  TourDefinition? get tour => _tour;
  bool get isActive => _tour != null;
  bool get isPracticeMode => _tour?.practice ?? false;
  int get stepIndex => _index;

  /// True while a dialog of the tour itself is shown: the layer steps aside.
  bool get isPaused => _paused;

  /// The current step, or null when no tour runs or the last step is done
  /// and the tour is waiting for the screen's practice result.
  TourStep? get currentStep {
    final t = _tour;
    if (t == null || _index >= t.steps.length) return null;
    return t.steps[_index];
  }

  // ---- targets --------------------------------------------------------------

  void register(String id, GlobalKey key, {VoidCallback? autoFill}) {
    final changed = _targets[id]?.key != key;
    _targets[id] = TourTargetEntry(key, autoFill);
    if (changed && isActive && currentStep?.targetId == id) _notifyLater();
  }

  void unregister(String id, GlobalKey key) {
    if (_targets[id]?.key == key) _targets.remove(id);
  }

  /// The registered target of [id], or null.
  TourTargetEntry? target(String id) => _targets[id];

  // ---- running --------------------------------------------------------------

  /// Starts [tour]. When it ends, [navigator] pops back to [returnRoute].
  void start(
    TourDefinition tour, {
    NavigatorState? navigator,
    Route<dynamic>? returnRoute,
  }) {
    _tour = tour;
    _index = 0;
    _paused = false;
    _navigator = navigator;
    _returnRoute = returnRoute;
    PracticeMode.active = tour.practice;
    tour.steps.first.onEnter?.call();
    notifyListeners();
  }

  /// The user tapped the highlighted target: fill its sample value, then go
  /// to the next step.
  void targetTapped() {
    final step = currentStep;
    if (step == null) return;
    _targets[step.targetId]?.autoFill?.call();
    next();
  }

  /// Goes to the next step. After a practice tour's last step the tour stays
  /// on (with nothing highlighted) until the screen reports its result with
  /// [practiceCompleted]; a read-only tour ends there.
  void next() {
    final t = _tour;
    if (t == null) return;
    _index++;
    if (_index >= t.steps.length) {
      if (!t.practice) end();
      notifyListeners();
      return;
    }
    t.steps[_index].onEnter?.call();
    notifyListeners();
  }

  /// A screen's guarded save ran in practice mode: show the practice result,
  /// end the tour and go back to where it started.
  Future<void> practiceCompleted(String message, {Widget? details}) async {
    if (!isPracticeMode) return;
    final show = showPracticeResult;
    _paused = true;
    notifyListeners();
    if (show != null) await show(message, details);
    end();
    returnToStart();
  }

  /// Back during a tour: ask, then leave the tour and go back.
  Future<void> requestExit() async {
    if (!isActive || _paused) return;
    _paused = true;
    notifyListeners();
    final leave = await (confirmExit?.call() ?? Future.value(true));
    if (!isActive) return;
    _paused = false;
    if (leave) {
      end();
      returnToStart();
    } else {
      notifyListeners();
    }
  }

  /// Stops the tour (practice mode off). Stays on the current screen.
  void end() {
    if (_tour == null) return;
    _tour = null;
    _index = 0;
    _paused = false;
    PracticeMode.active = false;
    notifyListeners();
  }

  /// Pops back to the screen the tour was started from.
  void returnToStart() {
    final nav = _navigator;
    final route = _returnRoute;
    _navigator = null;
    _returnRoute = null;
    if (nav == null || !nav.mounted) return;
    nav.popUntil((r) => r == route || r.isFirst);
  }

  void _notifyLater() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isActive) notifyListeners();
    });
  }

  @visibleForTesting
  void reset() {
    end();
    _targets.clear();
    confirmExit = null;
    showPracticeResult = null;
    _navigator = null;
    _returnRoute = null;
  }
}
