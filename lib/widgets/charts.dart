import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../models/log_models.dart';

class ActivityHeatmap extends StatelessWidget {
  const ActivityHeatmap({
    super.key,
    required this.dailyCounts,
    required this.activeColor,
    this.weeks = 12,
  });

  final Map<String, int> dailyCounts;
  final Color activeColor;
  final int weeks;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        const cellSize = 16.0;
        const gap = 4.0;
        const leftPad = 32.0;
        const topPad = 20.0;
        final width = max(constraints.maxWidth, leftPad + (weeks + 1) * (cellSize + gap));
        const height = topPad + 7 * (cellSize + gap) + 4;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: CustomPaint(
            size: Size(width, height),
            painter: _HeatmapPainter(
              dailyCounts: dailyCounts,
              activeColor: activeColor,
              emptyColor: scheme.surfaceContainerHigh,
              labelColor: scheme.onSurfaceVariant,
              weeks: weeks,
              cellSize: cellSize,
              gap: gap,
              leftPad: leftPad,
              topPad: topPad,
            ),
          ),
        );
      },
    );
  }
}

class _HeatmapPainter extends CustomPainter {
  _HeatmapPainter({
    required this.dailyCounts,
    required this.activeColor,
    required this.emptyColor,
    required this.labelColor,
    required this.weeks,
    required this.cellSize,
    required this.gap,
    required this.leftPad,
    required this.topPad,
  });

  final Map<String, int> dailyCounts;
  final Color activeColor;
  final Color emptyColor;
  final Color labelColor;
  final int weeks;
  final double cellSize;
  final double gap;
  final double leftPad;
  final double topPad;

  @override
  void paint(Canvas canvas, Size size) {
    final maxCount = max(1, dailyCounts.values.fold(0, max));
    final now = DateTime.now();
    final endDay = DateTime(now.year, now.month, now.day);
    var startDay = endDay.subtract(Duration(days: weeks * 7 - 1));
    // Align to Sunday (DateTime.weekday: Mon=1..Sun=7)
    startDay = startDay.subtract(Duration(days: startDay.weekday % 7));

    final paint = Paint()..style = PaintingStyle.fill;
    final textStyle = TextStyle(color: labelColor, fontSize: 11);
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    void drawLabel(String text, double x, double y) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x, y));
    }

    drawLabel('Mon', 0, topPad + 1 * (cellSize + gap) + 1);
    drawLabel('Wed', 0, topPad + 3 * (cellSize + gap) + 1);
    drawLabel('Fri', 0, topPad + 5 * (cellSize + gap) + 1);

    var col = 0;
    var lastMonth = -1;
    var cursor = startDay;
    while (!cursor.isAfter(endDay)) {
      final row = cursor.weekday % 7;
      final x = leftPad + col * (cellSize + gap);
      final y = topPad + row * (cellSize + gap);
      if (row == 0 && cursor.month != lastMonth) {
        lastMonth = cursor.month;
        drawLabel(months[cursor.month - 1], x, 0);
      }

      final count = dailyCounts[dayKey(cursor)] ?? 0;
      if (count == 0) {
        paint.color = emptyColor;
      } else {
        final alpha = (0.28 + (count / maxCount) * 0.72).clamp(0.28, 1.0);
        paint.color = activeColor.withValues(alpha: alpha);
      }
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, cellSize, cellSize),
        const Radius.circular(3.5),
      );
      canvas.drawRRect(rrect, paint);

      if (row == 6) col++;
      cursor = cursor.add(const Duration(days: 1));
    }
  }

  @override
  bool shouldRepaint(covariant _HeatmapPainter old) =>
      old.dailyCounts != dailyCounts ||
      old.activeColor != activeColor ||
      old.emptyColor != emptyColor;
}

class MetricTrendChart extends StatelessWidget {
  const MetricTrendChart({
    super.key,
    required this.points,
    required this.color,
    this.unit = '',
  });

  final List<MetricPoint> points;
  final Color color;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (points.isEmpty) {
      return const SizedBox(
        height: 160,
        child: Center(child: Text('No numeric entries yet')),
      );
    }

    return SizedBox(
      height: 196,
      width: double.infinity,
      child: CustomPaint(
        painter: _TrendChartPainter(
          points: points,
          color: color,
          gridColor: scheme.outlineVariant,
          labelColor: scheme.onSurfaceVariant,
          dotFill: scheme.surface,
        ),
      ),
    );
  }
}

class _TrendChartPainter extends CustomPainter {
  _TrendChartPainter({
    required this.points,
    required this.color,
    required this.gridColor,
    required this.labelColor,
    required this.dotFill,
  });

  final List<MetricPoint> points;
  final Color color;
  final Color gridColor;
  final Color labelColor;
  final Color dotFill;

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 46.0;
    const padR = 14.0;
    const padT = 14.0;
    const padB = 26.0;
    final chartW = max(1.0, size.width - padL - padR);
    final chartH = max(1.0, size.height - padT - padB);

    final vals = points.map((p) => p.value).toList();
    final minV = vals.reduce(min);
    final maxV = vals.reduce(max);
    final yMin = minV == maxV ? max(0.0, minV - 1) : min(0.0, minV * 0.9);
    final yMax = minV == maxV ? maxV + 1 : maxV * 1.1;
    final span = (yMax - yMin) == 0 ? 1.0 : (yMax - yMin);

    double xPos(int i) =>
        points.length == 1 ? padL + chartW / 2 : padL + (i / (points.length - 1)) * chartW;
    double yPos(double v) => padT + chartH - ((v - yMin) / span) * chartH;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    final textStyle = TextStyle(color: labelColor, fontSize: 11);

    for (final t in const [0.0, 0.5, 1.0]) {
      final yVal = yMin + span * t;
      final y = yPos(yVal);
      canvas.drawLine(Offset(padL, y), Offset(size.width - padR, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: formatCompactNumber(yVal), style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padL - tp.width - 8, y - tp.height / 2));
    }

    final linePath = Path();
    for (var i = 0; i < points.length; i++) {
      final x = xPos(i);
      final y = yPos(points[i].value);
      if (i == 0) {
        linePath.moveTo(x, y);
      } else {
        linePath.lineTo(x, y);
      }
    }

    if (points.length > 1) {
      final areaPath = Path.from(linePath)
        ..lineTo(xPos(points.length - 1), padT + chartH)
        ..lineTo(xPos(0), padT + chartH)
        ..close();
      canvas.drawPath(
        areaPath,
        Paint()
          ..color = color.withValues(alpha: 0.14)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        linePath,
        Paint()
          ..color = color
          ..strokeWidth = 2.4
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    final dotStroke = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;
    final dotBg = Paint()
      ..color = dotFill
      ..style = PaintingStyle.fill;

    for (var i = 0; i < points.length; i++) {
      final c = Offset(xPos(i), yPos(points[i].value));
      canvas.drawCircle(c, 4.2, dotBg);
      canvas.drawCircle(c, 4.2, dotStroke);
    }

    // X-axis labels (up to 4 evenly spaced)
    final step = max(1, (points.length / 4).ceil());
    for (var i = 0; i < points.length; i++) {
      if (i != 0 && i != points.length - 1 && i % step != 0) continue;
      final label = formatShortDate(points[i].timestamp);
      final tp = TextPainter(
        text: TextSpan(text: label, style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = (xPos(i) - tp.width / 2).clamp(padL, size.width - padR - tp.width);
      tp.paint(canvas, Offset(x, size.height - tp.height - 2));
    }
  }

  @override
  bool shouldRepaint(covariant _TrendChartPainter old) =>
      old.points != points || old.color != color || old.gridColor != gridColor;
}
