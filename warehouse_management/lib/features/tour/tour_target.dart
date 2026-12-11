import 'package:flutter/widgets.dart';
import 'package:wavezly/features/tour/tour_controller.dart';

/// Marks [child] as the tour target [id]. Without a running tour it only
/// adds a keyed wrapper; the screen behaves exactly as before.
class TourTarget extends StatefulWidget {
  const TourTarget({
    super.key,
    required this.id,
    required this.child,
    this.autoFill,
    this.controller,
  });

  final String id;
  final Widget child;

  /// Fills a sample value when the user taps this target during a tour.
  final VoidCallback? autoFill;

  /// Defaults to [TourController.instance].
  final TourController? controller;

  @override
  State<TourTarget> createState() => _TourTargetState();
}

class _TourTargetState extends State<TourTarget> {
  final GlobalKey _key = GlobalKey(debugLabel: 'tour');

  TourController get _controller =>
      widget.controller ?? TourController.instance;

  @override
  void initState() {
    super.initState();
    _controller.register(widget.id, _key, autoFill: widget.autoFill);
  }

  @override
  void didUpdateWidget(TourTarget old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id || old.autoFill != widget.autoFill) {
      (old.controller ?? TourController.instance).unregister(old.id, _key);
      _controller.register(widget.id, _key, autoFill: widget.autoFill);
    }
  }

  @override
  void dispose() {
    _controller.unregister(widget.id, _key);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      KeyedSubtree(key: _key, child: widget.child);
}
