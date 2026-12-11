import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/features/tour/tour_controller.dart';
import 'package:wavezly/localization/app_strings.dart';
import 'package:wavezly/utils/color_palette.dart';

/// Makes the running tour visible to the widgets below it.
class TourScope extends InheritedNotifier<TourController> {
  const TourScope({
    super.key,
    required TourController controller,
    required super.child,
  }) : super(notifier: controller);

  static TourController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TourScope>()?.notifier;

  /// True while a practice tour runs.
  static bool practiceOf(BuildContext context) =>
      maybeOf(context)?.isPracticeMode ?? false;
}

/// Wraps the app (MaterialApp.builder) so tours draw above every route.
class TourHost extends StatelessWidget {
  const TourHost({super.key, required this.child, this.controller});

  final Widget child;

  /// Defaults to [TourController.instance].
  final TourController? controller;

  @override
  Widget build(BuildContext context) {
    final c = controller ?? TourController.instance;
    return TourScope(
      controller: c,
      child: Stack(
        fit: StackFit.expand,
        children: [child, TourLayer(controller: c)],
      ),
    );
  }
}

/// The coach-mark layer: dims the screen (black 60%) except a rounded
/// cut-out around the current target, and shows a white callout with an
/// arrow pointing at it.
///
/// Taps outside the cut-out are swallowed. A tap on the target reaches the
/// real widget and moves the tour on. While the target is not on screen
/// (route transitions, a dialog over it, a tour dialog) the layer draws
/// nothing and lets every tap through, so the app never gets stuck.
class TourLayer extends StatefulWidget {
  const TourLayer({super.key, required this.controller});

  final TourController controller;

  static const double holePadding = 4;
  static const double holeRadius = 8;
  static const double arrowLength = 40;

  @override
  State<TourLayer> createState() => _TourLayerState();
}

class _TourLayerState extends State<TourLayer>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => _track());
  Rect? _hole;
  int _ensuredIndex = -1;
  ModalRoute<dynamic>? _poppedRoute;
  late final _ExitPopEntry _popEntry = _ExitPopEntry(widget.controller);

  // Tap tracking for pass-through targets.
  int? _pointer;
  Offset? _downAt;

  TourController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onTour);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    _onTour();
  }

  @override
  void dispose() {
    _c.removeListener(_onTour);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    _detachPopEntry();
    _ticker.dispose();
    _popEntry.dispose();
    super.dispose();
  }

  void _onTour() {
    if (_c.isActive && !_ticker.isActive) _ticker.start();
    if (!_c.isActive) {
      if (_ticker.isActive) _ticker.stop();
      _detachPopEntry();
      _ensuredIndex = -1;
    }
    _track();
    if (mounted) setState(() {});
  }

  /// Finds the current target's rect, once per frame.
  void _track() {
    Rect? hole;
    final step = _c.currentStep;
    final ctx =
        step == null ? null : _c.target(step.targetId)?.key.currentContext;
    if (ctx != null && ctx.mounted && !_c.isPaused) {
      final route = ModalRoute.of(ctx);
      _attachPopEntry(route);
      final box = ctx.findRenderObject();
      final layer = context.findRenderObject();
      if ((route?.isCurrent ?? true) &&
          box is RenderBox &&
          box.hasSize &&
          box.attached &&
          layer is RenderBox &&
          layer.hasSize) {
        final topLeft = box.localToGlobal(Offset.zero, ancestor: layer);
        final r = topLeft & box.size;
        if (r.overlaps(Offset.zero & layer.size)) {
          hole = r.inflate(TourLayer.holePadding);
        }
        if (_ensuredIndex != _c.stepIndex) {
          _ensuredIndex = _c.stepIndex;
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.5,
            duration: const Duration(milliseconds: 250),
          );
        }
      }
    }
    if (hole != _hole && mounted) setState(() => _hole = hole);
  }

  void _attachPopEntry(ModalRoute<dynamic>? route) {
    if (route == _poppedRoute) return;
    _detachPopEntry();
    route?.registerPopEntry(_popEntry);
    _poppedRoute = route;
  }

  void _detachPopEntry() {
    _poppedRoute?.unregisterPopEntry(_popEntry);
    _poppedRoute = null;
  }

  void _onPointer(PointerEvent e) {
    final step = _c.currentStep;
    final hole = _hole;
    if (step == null || hole == null || !step.passThrough) return;
    if (e is PointerDownEvent && hole.contains(e.position)) {
      _pointer = e.pointer;
      _downAt = e.position;
    } else if (e is PointerUpEvent && e.pointer == _pointer) {
      final moved = (e.position - (_downAt ?? e.position)).distance;
      _pointer = null;
      if (moved < kTouchSlop * 2 && hole.contains(e.position)) {
        // After the widget under the finger has handled its tap.
        WidgetsBinding.instance.addPostFrameCallback((_) => _c.targetTapped());
        SchedulerBinding.instance.scheduleFrame();
      }
    } else if (e is PointerCancelEvent && e.pointer == _pointer) {
      _pointer = null;
    }
  }

  void _onBarrierTap(Offset at) {
    final step = _c.currentStep;
    final hole = _hole;
    if (step == null || hole == null) return;
    if (hole.contains(at)) {
      if (!step.passThrough) _c.targetTapped();
    } else if (!step.tapTargetToContinue) {
      _c.next();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_c.isActive) return const SizedBox.shrink();
    final step = _c.currentStep;
    final hole = _hole;
    final showStep = step != null && hole != null && !_c.isPaused;
    // Above the Navigator there is no Material: give the texts one.
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (showStep) ...[
            _HoleBarrier(
              hole: hole,
              passHole: step.passThrough,
              onTapUp: _onBarrierTap,
            ),
            IgnorePointer(
              child: CustomPaint(painter: _DimPainter(hole: hole)),
            ),
            _Callout(hole: hole, text: step.text),
          ],
          if (_c.isPracticeMode)
            _PracticeBanner(
              // Keep the banner away from the highlighted widget.
              atBottom: hole != null &&
                  hole.center.dy < MediaQuery.sizeOf(context).height / 2,
            ),
        ],
      ),
    );
  }
}

/// Back while a tour runs: ask before leaving (never trap the user).
class _ExitPopEntry extends PopEntry<Object?> {
  _ExitPopEntry(this.controller);

  final TourController controller;
  final ValueNotifier<bool> _canPop = ValueNotifier(false);

  @override
  ValueListenable<bool> get canPopNotifier => _canPop;

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    if (!didPop) controller.requestExit();
  }

  void dispose() => _canPop.dispose();
}

/// Swallows every tap except, when [passHole], those inside [hole], which
/// fall through to the app below.
class _HoleBarrier extends SingleChildRenderObjectWidget {
  _HoleBarrier({
    required this.hole,
    required this.passHole,
    required ValueChanged<Offset> onTapUp,
  }) : super(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => onTapUp(d.globalPosition),
          ),
        );

  final Rect hole;
  final bool passHole;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHoleBarrier(hole, passHole);

  @override
  void updateRenderObject(BuildContext context, _RenderHoleBarrier r) {
    r
      ..hole = hole
      ..passHole = passHole;
  }
}

class _RenderHoleBarrier extends RenderProxyBox {
  _RenderHoleBarrier(this.hole, this.passHole);

  Rect hole;
  bool passHole;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (passHole && hole.contains(localToGlobal(position))) return false;
    return super.hitTest(result, position: position);
  }
}

class _DimPainter extends CustomPainter {
  _DimPainter({required this.hole});

  final Rect hole;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(
        RRect.fromRectAndRadius(
          hole,
          const Radius.circular(TourLayer.holeRadius),
        ),
      );
    canvas.drawPath(dim, Paint()..color = Colors.black.withValues(alpha: 0.6));

    // 2dp white arrow from the callout to the target.
    final above = _Callout.isAbove(hole, size);
    final x = hole.center.dx;
    final tipY = above ? hole.top - 2 : hole.bottom + 2;
    final tailY = above
        ? hole.top - TourLayer.arrowLength
        : hole.bottom + TourLayer.arrowLength;
    final dir = above ? -1.0 : 1.0;
    final stroke = Paint()
      ..color = ColorPalette.surface
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(x, tailY), Offset(x, tipY + dir * 12), stroke);
    final head = Path()
      ..moveTo(x, tipY)
      ..lineTo(x - 8, tipY + dir * 14)
      ..lineTo(x + 8, tipY + dir * 14)
      ..close();
    canvas.drawPath(head, stroke);
  }

  @override
  bool shouldRepaint(_DimPainter old) => old.hole != hole;
}

/// White callout (radius 4, 18sp) placed above or below the target,
/// whichever side has more room.
class _Callout extends StatelessWidget {
  const _Callout({required this.hole, required this.text});

  final Rect hole;
  final String text;

  static bool isAbove(Rect hole, Size screen) =>
      hole.top > screen.height - hole.bottom;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final above = isAbove(hole, size);
    final x = (hole.center.dx / size.width).clamp(0.0, 1.0) * 2 - 1;
    final box = Align(
      alignment: Alignment(x, above ? 1 : -1),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: size.width - 48),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: ColorPalette.surface,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: HkText.body.copyWith(fontSize: 18, height: 1.35),
            ),
          ),
        ),
      ),
    );
    return Positioned(
      left: 24,
      right: 24,
      top: above ? 0 : hole.bottom + TourLayer.arrowLength,
      bottom: above ? size.height - hole.top + TourLayer.arrowLength : 0,
      child: IgnorePointer(child: box),
    );
  }
}

/// "অনুশীলন মোড — কিছু সেভ হবে না", under the app bar or near the
/// bottom, whichever is away from the target.
class _PracticeBanner extends StatelessWidget {
  const _PracticeBanner({required this.atBottom});

  /// Drawn above the bottom edge instead of under the app bar.
  final bool atBottom;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return Positioned(
      top: atBottom ? null : padding.top + HkSize.appBar + 6,
      bottom: atBottom ? padding.bottom + 12 : null,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: ColorPalette.amber100,
              borderRadius: BorderRadius.circular(HkRadius.pill),
              border: Border.all(color: ColorPalette.amber600),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Text(
                AppStrings.maybeOf(context).tourPracticeBanner,
                style: HkText.body.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ColorPalette.gray900,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
