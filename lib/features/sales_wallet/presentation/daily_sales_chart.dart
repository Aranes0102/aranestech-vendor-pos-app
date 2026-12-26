import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_parsers.dart';
import '../domain/sales_wallet_models.dart';

class DailySalesChart extends StatefulWidget {
  const DailySalesChart({super.key, required this.points});

  final List<DailySalesPoint> points;

  @override
  State<DailySalesChart> createState() => _DailySalesChartState();
}

class _DailySalesChartState extends State<DailySalesChart> {
  int? _selectedIdx;

  void _pickAt(double localX, double totalWidth) {
    final len = widget.points.length;
    if (len == 0) return;
    const leftPad = 46.0;
    const rightPad = 10.0;
    final chartW = (totalWidth - leftPad - rightPad).clamp(1.0, double.infinity);
    final rel = ((localX - leftPad) / chartW).clamp(0.0, 1.0);
    final idx = (rel * (len - 1)).round().clamp(0, len - 1);
    if (_selectedIdx != idx) {
      setState(() => _selectedIdx = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pts = widget.points.length > 14
        ? widget.points.sublist(widget.points.length - 14)
        : widget.points;
    if (pts.isEmpty) {
      return Container(
        height: 140,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.cardBorder),
        ),
        child: const Text(
          'Wala pang daily sales data.',
          style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
        ),
      );
    }

    final idx = (_selectedIdx != null && _selectedIdx! < pts.length)
        ? _selectedIdx!
        : (pts.length - 1);
    final sel = pts[idx];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '${sel.date} • Benta ${formatPeso(sel.grossSales)} · Net ${formatPeso(sel.net)} (${sel.ordersCount} orders)',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.slateDark,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (ctx, c) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _pickAt(d.localPosition.dx, c.maxWidth),
            onHorizontalDragUpdate: (d) => _pickAt(d.localPosition.dx, c.maxWidth),
            child: SizedBox(
              height: 175,
              width: c.maxWidth,
              child: CustomPaint(
                painter: _DailySalesPainter(points: pts, selectedIndex: idx),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DailySalesPainter extends CustomPainter {
  _DailySalesPainter({required this.points, required this.selectedIndex});

  final List<DailySalesPoint> points;
  final int selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 46.0;
    const rightPad = 10.0;
    const topPad = 12.0;
    const bottomPad = 24.0;
    final chartW = math.max(1.0, size.width - leftPad - rightPad);
    final chartH = math.max(1.0, size.height - topPad - bottomPad);
    final count = points.length;
    if (count == 0) return;

    double maxVal = 1;
    for (final p in points) {
      if (p.grossSales > maxVal) maxVal = p.grossSales;
    }

    final gridPaint = Paint()
      ..color = AppTheme.cardBorder
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final frac = i / 2.0;
      final y = topPad + chartH - (frac * chartH);
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + chartW, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: '₱${(maxVal * frac).round()}',
          style: const TextStyle(fontSize: 9.5, color: Color(0xFF64748B)),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: leftPad - 4);
      tp.paint(canvas, Offset(leftPad - tp.width - 4, y - tp.height / 2));
    }

    double xFor(int i) =>
        count == 1 ? leftPad + chartW / 2 : leftPad + (i / (count - 1)) * chartW;
    double yFor(double v) => topPad + chartH - (v / maxVal) * chartH;

    final barW = (chartW / math.max(count, 1) * 0.56).clamp(6.0, 26.0);
    for (var i = 0; i < count; i++) {
      final x = xFor(i);
      final top = yFor(points[i].grossSales);
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTRB(x - barW / 2, top, x + barW / 2, topPad + chartH),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..color = i == selectedIndex
              ? AppTheme.primary
              : AppTheme.primary.withValues(alpha: 0.45),
      );
    }

    final idxs = <int>{0, count - 1, selectedIndex};
    for (final i in idxs) {
      final tp = TextPainter(
        text: TextSpan(
          text: points[i].shortLabel,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: i == selectedIndex ? FontWeight.bold : FontWeight.normal,
            color: i == selectedIndex
                ? AppTheme.slateDark
                : const Color(0xFF64748B),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 60);
      final rawX = xFor(i) - tp.width / 2;
      final clamped = rawX.clamp(leftPad - 8, size.width - tp.width);
      tp.paint(canvas, Offset(clamped, topPad + chartH + 6));
    }
  }

  @override
  bool shouldRepaint(covariant _DailySalesPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.selectedIndex != selectedIndex;
  }
}
