import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

/// Strokes a rounded-rectangle outline in dashes, or in dots when [dash] is
/// zero and the caps are round.
///
/// Flutter's [Border] only draws solid lines, so the heatmap's "not started"
/// and empty current-week cells paint theirs here.
class DashedOutlinePainter extends CustomPainter {
  const DashedOutlinePainter({
    required this.color,
    this.strokeWidth = 1.5,
    this.dash = 4,
    this.gap = 3,
    this.radius = 3,
  });

  /// Round dots, as the heatmap draws a week before the first weigh-in.
  const DashedOutlinePainter.dotted({
    required this.color,
    this.strokeWidth = 1.5,
    this.radius = 3,
  }) : dash = 0,
       gap = 3.5;

  final Color color;
  final double strokeWidth;
  final double dash;
  final double gap;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = dash == 0 ? StrokeCap.round : StrokeCap.butt;
    // Inset by half the stroke so the line sits inside the cell like a border.
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));

    for (final PathMetric metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += dash + gap) {
        // A zero-length segment with round caps draws one dot.
        final end = dash == 0 ? at + 0.01 : at + dash;
        canvas.drawPath(metric.extractPath(at, end), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedOutlinePainter oldDelegate) =>
      color != oldDelegate.color ||
      strokeWidth != oldDelegate.strokeWidth ||
      dash != oldDelegate.dash ||
      gap != oldDelegate.gap ||
      radius != oldDelegate.radius;
}
