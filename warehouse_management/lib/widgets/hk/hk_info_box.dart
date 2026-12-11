import 'package:flutter/material.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/utils/color_palette.dart';

/// Hint box: 1dp dashed primary border (radius 8), light-blue fill and
/// centred primary text, e.g. the stock and purchase-price hints on the
/// add-product form.
class HkInfoBox extends StatelessWidget {
  const HkInfoBox({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const HkDashedBorderPainter(),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ColorPalette.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(HkRadius.card),
        ),
        child: Padding(
          padding: const EdgeInsets.all(HkSpace.cardPadding),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: HkText.body.copyWith(color: ColorPalette.primary),
          ),
        ),
      ),
    );
  }
}

/// Paints a 1dp dashed rounded-rectangle border (6dp dash, 4dp gap) around
/// its child, in [color] (primary by default).
class HkDashedBorderPainter extends CustomPainter {
  const HkDashedBorderPainter({this.color = ColorPalette.primary});

  final Color color;

  static const double dash = 6;
  static const double gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.5),
          const Radius.circular(HkRadius.card),
        ),
      );
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant HkDashedBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}
